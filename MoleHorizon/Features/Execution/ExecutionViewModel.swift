import AppKit
import Foundation
import Observation

/// Coordinates the final confirmation dialog, administrator authorization, live execution
/// output and the local execution history for every destructive `mo` command.
@MainActor
@Observable
public final class ExecutionViewModel {
    public struct PasswordRequest: Identifiable, Equatable {
        public let id = UUID()
        public let attempt: Int
        public let operation: DestructiveExecutionPlan.Operation
    }

    public struct ActiveRun: Equatable {
        public let plan: DestructiveExecutionPlan
        public let startedAt: Date
        public let usesAdministrator: Bool
        public let logURL: URL
    }

    /// Plan awaiting the user's decision in the final confirmation dialog.
    public var pendingConfirmation: DestructiveExecutionPlan?
    public private(set) var passwordRequest: PasswordRequest?
    public private(set) var activeRun: ActiveRun?
    public private(set) var outputLines: [String] = []
    public private(set) var records: [HorizonExecutionRecord] = []
    public private(set) var lastErrorMessage: String?

    /// Called after a run finishes so previews and history can refresh.
    @ObservationIgnored public var onRunFinished: ((DestructiveExecutionPlan.Operation) -> Void)?

    private let historyStore: HistoryStore
    private var runTask: Task<Void, Never>?
    private var passwordContinuation: CheckedContinuation<String?, Never>?
    private static let maxOutputLines = 400

    public init(historyStore: HistoryStore = HistoryStore()) {
        self.historyStore = historyStore
    }

    public var isRunning: Bool { activeRun != nil }

    public func isRunning(_ operation: DestructiveExecutionPlan.Operation) -> Bool {
        activeRun?.plan.operation == operation
    }

    public func latestRecord(for operation: DestructiveExecutionPlan.Operation) -> HorizonExecutionRecord? {
        records.first { $0.command == operation.rawValue }
    }

    public func loadRecords() async {
        records = await historyStore.loadRecords()
    }

    // MARK: - Confirmation

    public func requestConfirmation(_ plan: DestructiveExecutionPlan) {
        guard !isRunning else { return }
        lastErrorMessage = nil
        pendingConfirmation = plan
    }

    public func dismissConfirmation() {
        pendingConfirmation = nil
    }

    /// Called only from the confirmation dialog after the user explicitly acknowledged the plan.
    public func confirm(_ plan: DestructiveExecutionPlan, useAdministrator: Bool, moURL: URL) {
        pendingConfirmation = nil
        guard !isRunning else { return }
        switch plan.mode {
        case .inApp:
            startInAppRun(plan, useAdministrator: useAdministrator && plan.supportsAdministrator, moURL: moURL)
        case .terminalHandoff:
            Task { await handOffToTerminal(plan, moURL: moURL) }
        }
    }

    public func cancelRun() {
        resolvePassword(nil)
        runTask?.cancel()
    }

    // MARK: - Administrator password

    public func submitPassword(_ password: String) {
        resolvePassword(password)
    }

    public func cancelPasswordRequest() {
        resolvePassword(nil)
    }

    private func resolvePassword(_ password: String?) {
        passwordRequest = nil
        let continuation = passwordContinuation
        passwordContinuation = nil
        continuation?.resume(returning: password)
    }

    private func awaitPassword(attempt: Int, operation: DestructiveExecutionPlan.Operation) async -> String? {
        resolvePassword(nil)
        return await withCheckedContinuation { continuation in
            passwordContinuation = continuation
            passwordRequest = PasswordRequest(attempt: attempt, operation: operation)
        }
    }

    // MARK: - In-app execution

    private func startInAppRun(_ plan: DestructiveExecutionPlan, useAdministrator: Bool, moURL: URL) {
        let id = UUID()
        let startedAt = Date()
        outputLines = []
        lastErrorMessage = nil

        runTask = Task { [weak self] in
            guard let self else { return }
            let logURL: URL
            do {
                logURL = try await historyStore.makeLogFile(command: plan.operation.rawValue, id: id, startedAt: startedAt)
            } catch {
                lastErrorMessage = error.localizedDescription
                return
            }

            ExecutionLog.appendNote("Mole Horizon run \(id.uuidString)", to: logURL)
            ExecutionLog.appendNote("command: \(plan.commandLine)", to: logURL)
            ExecutionLog.appendNote(
                "confirmed: \(plan.itemCount) items, estimated \(plan.estimatedSpaceText), administrator: \(useAdministrator)",
                to: logURL
            )

            activeRun = ActiveRun(plan: plan, startedAt: startedAt, usesAdministrator: useAdministrator, logURL: logURL)
            let operation = plan.operation

            var outcome: HorizonExecutionRecord.Outcome = .failed
            var exitCode: Int32?
            var errorMessage: String?
            do {
                let result = try await MoleExecutionRunner.run(
                    moURL: moURL,
                    arguments: plan.arguments,
                    logURL: logURL,
                    administrator: useAdministrator,
                    passwordProvider: { [weak self] attempt in
                        guard let self else { return nil }
                        return await self.awaitPassword(attempt: attempt, operation: operation)
                    },
                    onLine: { [weak self] line in
                        Task { @MainActor in self?.appendOutput(line) }
                    }
                )
                exitCode = result.exitCode
                if result.wasCancelled {
                    outcome = .cancelled
                } else if result.authorizationFailed {
                    outcome = .failed
                    errorMessage = String(localized: "Administrator authorization was cancelled or failed. Nothing was changed.")
                } else if result.exitCode == 0 {
                    outcome = .succeeded
                } else {
                    outcome = .failed
                    errorMessage = String(localized: "mo exited with status \(Int(result.exitCode)). See the log for details.")
                }
            } catch {
                errorMessage = error.localizedDescription
            }

            resolvePassword(nil)
            let summary = ExecutionSummaryParser.summarize(Self.transcriptLines(at: logURL))

            ExecutionLog.appendNote("finished: \(outcome.rawValue), exit \(exitCode.map(String.init) ?? "--")", to: logURL)

            let record = HorizonExecutionRecord(
                id: id,
                command: operation.rawValue,
                arguments: plan.arguments,
                startedAt: startedAt,
                endedAt: Date(),
                confirmedItemCount: plan.itemCount,
                estimatedBytes: plan.estimatedBytes ?? 0,
                outcome: outcome,
                exitCode: exitCode,
                usedAdministratorPrivileges: useAdministrator,
                summaryLine: summary,
                errorMessage: errorMessage,
                logFilePath: logURL.path
            )
            await persist(record)

            lastErrorMessage = errorMessage
            activeRun = nil
            runTask = nil
            onRunFinished?(operation)
        }
    }

    /// `mo` output lines from a transcript, excluding Mole Horizon's own `#` notes.
    private static func transcriptLines(at url: URL) -> [String] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        var splitter = OutputLineSplitter()
        let lines = splitter.append(data) + splitter.flush()
        return lines.filter { !$0.hasPrefix("# ") }
    }

    private func appendOutput(_ line: String) {
        outputLines.append(line)
        if outputLines.count > Self.maxOutputLines {
            outputLines.removeFirst(outputLines.count - Self.maxOutputLines)
        }
    }

    // MARK: - Terminal hand-off

    /// Opens the exact confirmed command in Terminal, where `mo` asks for its own final confirmation.
    /// Mole deliberately refuses uninstall/installer confirmation from non-terminal callers.
    private func handOffToTerminal(_ plan: DestructiveExecutionPlan, moURL: URL) async {
        let id = UUID()
        let startedAt = Date()
        do {
            let logURL = try await historyStore.makeLogFile(command: plan.operation.rawValue, id: id, startedAt: startedAt)
            ExecutionLog.appendNote("Mole Horizon terminal hand-off \(id.uuidString)", to: logURL)
            ExecutionLog.appendNote("command: \(plan.commandLine)", to: logURL)
            ExecutionLog.appendNote("previewed: \(plan.itemCount) items, estimated \(plan.estimatedSpaceText)", to: logURL)

            let scriptURL = try Self.writeHandoffScript(plan: plan, moURL: moURL, id: id)
            try await Self.openInTerminal(scriptURL)

            await persist(
                HorizonExecutionRecord(
                    id: id,
                    command: plan.operation.rawValue,
                    arguments: plan.arguments,
                    startedAt: startedAt,
                    endedAt: Date(),
                    confirmedItemCount: plan.itemCount,
                    estimatedBytes: plan.estimatedBytes ?? 0,
                    outcome: .handedOffToTerminal,
                    exitCode: nil,
                    usedAdministratorPrivileges: false,
                    summaryLine: String(localized: "Opened in Terminal; see Mole history for the result."),
                    errorMessage: nil,
                    logFilePath: logURL.path
                )
            )
        } catch {
            lastErrorMessage = String(localized: "Could not open Terminal: \(error.localizedDescription)")
        }
    }

    static func handoffScriptContents(plan: DestructiveExecutionPlan, moURL: URL) -> String {
        let command = ([moURL.path] + plan.arguments).map(ShellQuoting.quote).joined(separator: " ")
        return """
        #!/bin/zsh
        # Generated by Mole Horizon. Runs one confirmed Mole command; mo asks for final confirmation.
        clear
        print -r -- \(ShellQuoting.quote("Mole Horizon → " + plan.commandLine))
        print
        \(command)
        rc=$?
        print
        print -r -- "mo exited with status $rc. You can close this window."
        rm -f -- "$0"
        exit $rc

        """
    }

    private static func writeHandoffScript(plan: DestructiveExecutionPlan, moURL: URL, id: UUID) throws -> URL {
        let directory = HistoryStore.defaultDirectory.appendingPathComponent("handoff", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(plan.operation.rawValue)-\(id.uuidString.prefix(8)).command")
        try handoffScriptContents(plan: plan, moURL: moURL).write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url
    }

    private static func openInTerminal(_ scriptURL: URL) async throws {
        guard let terminalURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        _ = try await NSWorkspace.shared.open([scriptURL], withApplicationAt: terminalURL, configuration: configuration)
    }

    // MARK: - History

    private func persist(_ record: HorizonExecutionRecord) async {
        do {
            try await historyStore.save(record)
        } catch {
            lastErrorMessage = String(localized: "Could not save execution history: \(error.localizedDescription)")
        }
        records = await historyStore.loadRecords()
    }

    public func clearHistory() async {
        try? await historyStore.removeAll()
        records = []
    }
}
