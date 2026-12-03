import Foundation
import os

/// Runs a real (non-dry-run) `mo` command, writing its full output to a transcript file
/// and streaming cleaned lines back to the caller as they appear.
public enum MoleExecutionRunner {
    /// Supplies the administrator password when `sudo` prompts. `attempt` starts at 1 and
    /// increases after a rejected password. Returning `nil` cancels authorization.
    public typealias PasswordProvider = @Sendable (_ attempt: Int) async -> String?

    public struct Result: Equatable, Sendable {
        public let exitCode: Int32
        public let wasCancelled: Bool
        public let authorizationFailed: Bool
    }

    public static func run(
        moURL: URL,
        arguments: [String],
        logURL: URL,
        administrator: Bool,
        passwordProvider: @escaping PasswordProvider,
        onLine: @escaping @Sendable (String) -> Void
    ) async throws -> Result {
        let process: Process
        var ptyInput: Pipe?
        var ptyOutput: Pipe?
        var logWriteHandle: FileHandle?

        if administrator {
            process = Process()
            process.executableURL = PrivilegeRunner.scriptURL
            process.arguments = PrivilegeRunner.makeInvocation(moURL: moURL, arguments: arguments, logURL: logURL)
            process.environment = MoleService.makeEnvironment()
            let input = Pipe()
            let output = Pipe()
            process.standardInput = input
            process.standardOutput = output
            process.standardError = output
            ptyInput = input
            ptyOutput = output
        } else {
            process = MoleService.makeProcess(executableURL: moURL, arguments: arguments)
            let handle = try FileHandle(forWritingTo: logURL)
            _ = try handle.seekToEnd()
            process.standardOutput = handle
            process.standardError = handle
            logWriteHandle = handle
        }

        let startOffset = (try? FileManager.default.attributesOfItem(atPath: logURL.path)[.size] as? UInt64) ?? 0
        let finished = OSAllocatedUnfairLock(initialState: false)
        let box = ManagedProcessBox(process: process)

        let tailer = Task.detached {
            await tailLog(url: logURL, from: startOffset, finished: finished, onLine: onLine)
        }

        let authFailure = OSAllocatedUnfairLock(initialState: false)
        var responder: Task<Void, Never>?
        if let ptyInput, let ptyOutput {
            responder = makePromptResponder(
                input: UncheckedSendableBox(ptyInput),
                output: UncheckedSendableBox(ptyOutput),
                passwordProvider: passwordProvider,
                authFailure: authFailure
            )
        }

        let exitCode: Int32
        do {
            exitCode = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int32, Error>) in
                    process.terminationHandler = { finishedProcess in
                        continuation.resume(returning: finishedProcess.terminationStatus)
                    }
                    do {
                        try process.run()
                    } catch {
                        process.terminationHandler = nil
                        continuation.resume(throwing: MoleService.ServiceError.processLaunchFailed(error.localizedDescription))
                    }
                }
            } onCancel: {
                box.terminateIfNeeded()
            }
        } catch {
            finished.withLock { $0 = true }
            responder?.cancel()
            await tailer.value
            try? logWriteHandle?.close()
            throw error
        }

        try? logWriteHandle?.close()
        finished.withLock { $0 = true }
        responder?.cancel()
        await tailer.value

        let authorizationFailed = administrator
            && (exitCode == PrivilegeRunner.authorizationFailedExitCode || authFailure.withLock { $0 })
        return Result(
            exitCode: exitCode,
            wasCancelled: Task.isCancelled,
            authorizationFailed: authorizationFailed
        )
    }

    // MARK: - Privileged session prompt handling

    private static func makePromptResponder(
        input: UncheckedSendableBox<Pipe>,
        output: UncheckedSendableBox<Pipe>,
        passwordProvider: @escaping PasswordProvider,
        authFailure: OSAllocatedUnfairLock<Bool>
    ) -> Task<Void, Never> {
        let chunks = AsyncStream<Data> { continuation in
            output.value.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    continuation.finish()
                } else {
                    continuation.yield(data)
                }
            }
            continuation.onTermination = { _ in
                output.value.fileHandleForReading.readabilityHandler = nil
            }
        }

        return Task.detached {
            var scanner = SudoPromptScanner()
            var authorizationAttempts = 0
            var acceptedPassword: String?
            let writer = input.value.fileHandleForWriting

            func send(_ text: String) {
                try? writer.write(contentsOf: Data(text.utf8))
            }

            for await chunk in chunks {
                if Task.isCancelled { break }
                for prompt in scanner.feed(String(decoding: chunk, as: UTF8.self)) {
                    switch prompt {
                    case .authorization:
                        authorizationAttempts += 1
                        if let password = await passwordProvider(authorizationAttempts) {
                            acceptedPassword = password
                            send(password + "\n")
                        } else {
                            authFailure.withLock { $0 = true }
                            send("\u{03}") // Ctrl-C: abort sudo, wrapper exits with the auth-failed status.
                        }
                    case .revalidation:
                        // Mole re-validated an expired ticket mid-run: reuse this run's password once.
                        if let password = acceptedPassword {
                            acceptedPassword = nil
                            send(password + "\n")
                        } else {
                            send("\u{03}")
                        }
                    }
                }
            }
            acceptedPassword = nil
        }
    }

    // MARK: - Transcript tailing

    private static func tailLog(
        url: URL,
        from offset: UInt64,
        finished: OSAllocatedUnfairLock<Bool>,
        onLine: @Sendable (String) -> Void
    ) async {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? handle.close() }
        try? handle.seek(toOffset: offset)

        var splitter = OutputLineSplitter()
        while true {
            let isDone = finished.withLock { $0 }
            if let data = try? handle.readToEnd(), !data.isEmpty {
                for line in splitter.append(data) {
                    onLine(line)
                }
            }
            if isDone { break }
            try? await Task.sleep(for: .milliseconds(150))
        }
        for line in splitter.flush() {
            onLine(line)
        }
    }
}

/// Splits raw CLI output into display lines on `\n` or `\r`, stripping ANSI sequences,
/// spinner frames and blank lines.
public struct OutputLineSplitter: Sendable {
    private var pending = Data()

    public init() {}

    public mutating func append(_ data: Data) -> [String] {
        pending.append(data)
        var lines: [String] = []
        while let index = pending.firstIndex(where: { $0 == 0x0A || $0 == 0x0D }) {
            let lineData = pending.subdata(in: pending.startIndex..<index)
            pending.removeSubrange(pending.startIndex...index)
            if let line = Self.clean(lineData) {
                lines.append(line)
            }
        }
        return lines
    }

    public mutating func flush() -> [String] {
        defer { pending.removeAll() }
        return Self.clean(pending).map { [$0] } ?? []
    }

    private static func clean(_ data: Data) -> String? {
        let text = CleanDryRunParser.stripANSI(String(decoding: data, as: UTF8.self))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let first = text.first, "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏".contains(first) { return nil }
        return text
    }
}

/// Extracts the closing summary that `mo` prints at the end of a real run.
public enum ExecutionSummaryParser {
    private static let prefixes = [
        "Cleanup complete", "Cleanup incomplete", "Cleanup cancelled", "Cleanup interrupted",
        "Removed:", "Free space:", "System was already clean",
        "Optimization Complete", "Applied ",
        "Purge complete", "Purge incomplete", "Estimated space freed:", "No artifacts were removed",
        "Uninstall complete", "Uninstall incomplete", "Removed ",
        "Installers cleaned",
    ]

    /// Returns the summary lines joined with " · ", or `nil` when none were printed.
    public static func summarize(_ lines: [String]) -> String? {
        var found: [String] = []
        for line in lines {
            let trimmed = line.trimmingCharacters(in: CharacterSet(charactersIn: " ✓✔➤•|=").union(.whitespaces))
            if prefixes.contains(where: { trimmed.hasPrefix($0) }), !found.contains(trimmed) {
                found.append(trimmed)
            }
        }
        return found.isEmpty ? nil : found.suffix(4).joined(separator: " · ")
    }
}

/// Wraps a non-Sendable Foundation object that is only touched from one task at a time.
final class UncheckedSendableBox<Value>: @unchecked Sendable {
    let value: Value
    init(_ value: Value) { self.value = value }
}
