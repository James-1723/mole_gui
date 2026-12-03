import Foundation
import os

/// Thread-safe Process wrapper so Swift 6 strict concurrency cancellation handlers can terminate cleanly.
final class ManagedProcessBox: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock<Bool>(initialState: false)
    let process: Process

    init(process: Process) {
        self.process = process
    }

    func terminateIfNeeded() {
        let shouldTerminate = lock.withLock { terminated -> Bool in
            if terminated { return false }
            terminated = true
            return true
        }
        guard shouldTerminate, process.isRunning else { return }
        process.terminate()
    }
}

/// Actor wrapping `mo` CLI invocations with async stdout/stderr streaming and strict non-interactive defaults.
public actor MoleService {
    public enum ServiceError: LocalizedError, Equatable, Sendable {
        case processLaunchFailed(String)
        case nonZeroExit(code: Int32, stderr: String)
        case decodingFailed(String)
        case cancelled

        public var errorDescription: String? {
            switch self {
            case .processLaunchFailed(let message):
                return "Failed to launch mo CLI: \(message)"
            case .nonZeroExit(let code, let stderr):
                let detail = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                return detail.isEmpty
                    ? "mo exited with status code \(code)."
                    : "mo exited with status \(code): \(detail)"
            case .decodingFailed(let message):
                return "Failed to parse mo output: \(message)"
            case .cancelled:
                return "Operation cancelled."
            }
        }
    }

    public init() {}

    /// Fetches a single JSON telemetry snapshot via `mo status --json`.
    public func fetchStatusSnapshot(moURL: URL) async throws -> MoleStatusSnapshot {
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: ["status", "--json"]
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        do {
            return try JSONDecoder().decode(MoleStatusSnapshot.self, from: stdoutData)
        } catch {
            throw ServiceError.decodingFailed(error.localizedDescription)
        }
    }

    /// Fetches Mole execution history via `mo history --json --limit N`.
    public func fetchHistory(moURL: URL, limit: Int = 50) async throws -> MoleHistoryReport {
        let clampedLimit = min(max(1, limit), 200)
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: ["history", "--json", "--limit", "\(clampedLimit)"]
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        do {
            return try JSONDecoder().decode(MoleHistoryReport.self, from: stdoutData)
        } catch {
            throw ServiceError.decodingFailed(error.localizedDescription)
        }
    }

    /// Runs disk analysis via `mo analyze --json [PATH]`.
    public func analyzePath(moURL: URL, path: String?) async throws -> MoleAnalyzeReport {
        var args = ["analyze", "--json"]
        if let path, !path.isEmpty {
            args.append(path)
        }
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: args
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        do {
            return try JSONDecoder().decode(MoleAnalyzeReport.self, from: stdoutData)
        } catch {
            throw ServiceError.decodingFailed(error.localizedDescription)
        }
    }

    /// Lists installed apps recognized by `mo uninstall --list`.
    public func listInstalledApps(moURL: URL) async throws -> [InstalledAppInfo] {
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: ["uninstall", "--list"]
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        do {
            return try JSONDecoder().decode([InstalledAppInfo].self, from: stdoutData)
        } catch {
            throw ServiceError.decodingFailed(error.localizedDescription)
        }
    }

    /// Previews application uninstallation via `mo uninstall --dry-run [--with-data] <apps...>`.
    public func previewUninstall(
        moURL: URL,
        appNames: [String],
        includePersonalData: Bool
    ) async throws -> UninstallDryRunPlan {
        guard !appNames.isEmpty else {
            return UninstallDryRunPlan()
        }
        var args = ["uninstall", "--dry-run"]
        if includePersonalData {
            args.append("--with-data")
        }
        args.append(contentsOf: appNames)
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: args
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        let text = String(data: stdoutData, encoding: .utf8) ?? ""
        return UninstallDryRunParser.parse(output: text, appNames: appNames)
    }

    /// Previews system optimizations via `mo optimize --dry-run`.
    public func previewOptimize(moURL: URL) async throws -> OptimizeDryRunReport {
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: ["optimize", "--dry-run"]
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        let text = String(data: stdoutData, encoding: .utf8) ?? ""
        return OptimizeDryRunParser.parse(output: text)
    }

    /// Previews stale project artifact cleanup via `mo purge --dry-run`.
    public func previewPurge(moURL: URL) async throws -> (items: [PurgeDryRunItem], statusMessage: String?, rawLines: [String]) {
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: ["purge", "--dry-run"]
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        let text = String(data: stdoutData, encoding: .utf8) ?? ""
        return PurgeDryRunParser.parse(output: text)
    }

    /// Previews downloaded installer files via `mo installer --dry-run`.
    public func previewInstallers(moURL: URL) async throws -> (items: [InstallerDryRunItem], rawLines: [String]) {
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: ["installer", "--dry-run"]
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        let text = String(data: stdoutData, encoding: .utf8) ?? ""
        return InstallerDryRunParser.parse(output: text)
    }

    /// Previews universal binary Intel-slice removal via `mo slim --dry-run`.
    public func previewSlim(moURL: URL) async throws -> SlimDryRunReport {
        let (stdoutData, stderrData, status) = try await runBufferedCommand(
            executableURL: moURL,
            arguments: ["slim", "--dry-run"]
        )
        guard status == 0 else {
            let errText = String(data: stderrData, encoding: .utf8) ?? ""
            throw ServiceError.nonZeroExit(code: status, stderr: errText)
        }
        let text = String(data: stdoutData, encoding: .utf8) ?? ""
        return SlimDryRunParser.parse(output: text)
    }

    /// Streams live NDJSON system telemetry via `mo status --watch --interval <intervalSeconds>s`.
    public func streamStatus(
        moURL: URL,
        intervalSeconds: Int = 1
    ) -> AsyncThrowingStream<MoleStatusSnapshot, Error> {
        let clampedInterval = max(1, intervalSeconds)
        return AsyncThrowingStream { continuation in
            let process = Self.makeProcess(
                executableURL: moURL,
                arguments: ["status", "--watch", "--interval", "\(clampedInterval)s"]
            )
            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            let box = ManagedProcessBox(process: process)
            let chunkStream = AsyncStream<Data> { dataContinuation in
                outPipe.fileHandleForReading.readabilityHandler = { handle in
                    let data = handle.availableData
                    if data.isEmpty {
                        handle.readabilityHandler = nil
                        dataContinuation.finish()
                    } else {
                        dataContinuation.yield(data)
                    }
                }
                process.terminationHandler = { _ in
                    outPipe.fileHandleForReading.readabilityHandler = nil
                    let remaining = outPipe.fileHandleForReading.readDataToEndOfFile()
                    if !remaining.isEmpty {
                        dataContinuation.yield(remaining)
                    }
                    dataContinuation.finish()
                }
            }

            let workerTask = Task {
                do {
                    try process.run()
                } catch {
                    continuation.finish(throwing: ServiceError.processLaunchFailed(error.localizedDescription))
                    return
                }

                var buffer = Data()
                let decoder = JSONDecoder()

                for await chunk in chunkStream {
                    if Task.isCancelled { break }
                    buffer.append(chunk)

                    while let newlineIndex = buffer.firstIndex(of: 0x0A) {
                        let lineData = buffer.subdata(in: buffer.startIndex..<newlineIndex)
                        buffer.removeSubrange(buffer.startIndex...newlineIndex)

                        guard !lineData.isEmpty else { continue }
                        if let snapshot = try? decoder.decode(MoleStatusSnapshot.self, from: lineData) {
                            continuation.yield(snapshot)
                        }
                    }
                }

                if !buffer.isEmpty,
                   let snapshot = try? decoder.decode(MoleStatusSnapshot.self, from: buffer) {
                    continuation.yield(snapshot)
                }

                if Task.isCancelled {
                    continuation.finish()
                    return
                }

                let exitStatus = process.terminationStatus
                if exitStatus != 0 && exitStatus != SIGTERM {
                    let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                    let errText = String(data: errData, encoding: .utf8) ?? ""
                    continuation.finish(throwing: ServiceError.nonZeroExit(code: exitStatus, stderr: errText))
                } else {
                    continuation.finish()
                }
            }

            continuation.onTermination = { _ in
                outPipe.fileHandleForReading.readabilityHandler = nil
                workerTask.cancel()
                box.terminateIfNeeded()
            }
        }
    }

    /// Streams `mo clean --dry-run` output incrementally into structured events.
    /// Safety: `--dry-run` is hardcoded; this method never mutates or deletes files.
    public func runCleanDryRun(moURL: URL) -> AsyncThrowingStream<CleanDryRunEvent, Error> {
        AsyncThrowingStream { continuation in
            let process = Self.makeProcess(
                executableURL: moURL,
                arguments: ["clean", "--dry-run"]
            )
            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            let box = ManagedProcessBox(process: process)
            let chunkStream = AsyncStream<Data> { dataContinuation in
                outPipe.fileHandleForReading.readabilityHandler = { handle in
                    let data = handle.availableData
                    if data.isEmpty {
                        handle.readabilityHandler = nil
                        dataContinuation.finish()
                    } else {
                        dataContinuation.yield(data)
                    }
                }
                process.terminationHandler = { _ in
                    outPipe.fileHandleForReading.readabilityHandler = nil
                    let remaining = outPipe.fileHandleForReading.readDataToEndOfFile()
                    if !remaining.isEmpty {
                        dataContinuation.yield(remaining)
                    }
                    dataContinuation.finish()
                }
            }

            let workerTask = Task {
                do {
                    try process.run()
                } catch {
                    continuation.finish(throwing: ServiceError.processLaunchFailed(error.localizedDescription))
                    return
                }

                var pendingText = ""
                var parser = CleanDryRunParser()

                for await chunk in chunkStream {
                    if Task.isCancelled { break }
                    guard let text = String(data: chunk, encoding: .utf8) else { continue }
                    pendingText.append(text)

                    // Flush complete lines (\n) or live spinner updates (\r) immediately.
                    while let splitIndex = pendingText.firstIndex(where: { $0 == "\n" || $0 == "\r" }) {
                        let line = String(pendingText[..<splitIndex])
                        pendingText.removeSubrange(...splitIndex)

                        for event in parser.parseLine(line) {
                            continuation.yield(event)
                        }
                    }
                }

                if !pendingText.isEmpty {
                    for event in parser.parseLine(pendingText) {
                        continuation.yield(event)
                    }
                }

                if Task.isCancelled {
                    continuation.finish()
                    return
                }

                let exitStatus = process.terminationStatus
                if exitStatus == 0 {
                    continuation.yield(.summary(parser.summary))
                    continuation.finish()
                } else {
                    let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                    let errText = String(data: errData, encoding: .utf8) ?? ""
                    continuation.finish(throwing: ServiceError.nonZeroExit(code: exitStatus, stderr: errText))
                }
            }

            continuation.onTermination = { _ in
                outPipe.fileHandleForReading.readabilityHandler = nil
                workerTask.cancel()
                box.terminateIfNeeded()
            }
        }
    }

    private func runBufferedCommand(
        executableURL: URL,
        arguments: [String]
    ) async throws -> (Data, Data, Int32) {
        try await withCheckedThrowingContinuation { continuation in
            let process = Self.makeProcess(executableURL: executableURL, arguments: arguments)
            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            process.terminationHandler = { finished in
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(returning: (outData, errData, finished.terminationStatus))
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: ServiceError.processLaunchFailed(error.localizedDescription))
            }
        }
    }

    static func makeProcess(executableURL: URL, arguments: [String]) -> Process {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments
        process.environment = makeEnvironment()

        // Prevent CLI subcommands from blocking on interactive TTY prompts.
        process.standardInput = FileHandle.nullDevice
        return process
    }

    /// Environment for every `mo` child process. Variables that silently change Mole's
    /// behaviour (forced dry-run, test modes that skip auth, disabled operation log) are removed.
    static func makeEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        for key in ["MOLE_DRY_RUN", "MOLE_TEST_MODE", "MOLE_TEST_NO_AUTH", "MO_NO_OPLOG", "MOLE_DELETE_MODE", "MOLE_PURGE_YES"] {
            env.removeValue(forKey: key)
        }
        let standardPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        if let currentPath = env["PATH"], !currentPath.isEmpty {
            env["PATH"] = "\(standardPath):\(currentPath)"
        } else {
            env["PATH"] = standardPath
        }
        env["NO_COLOR"] = "1"
        env["CLICOLOR"] = "0"
        env["TERM"] = "dumb"
        return env
    }
}
