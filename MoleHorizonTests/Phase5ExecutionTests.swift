import XCTest
import os
@testable import MoleHorizon

final class Phase5ExecutionTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MoleHorizonPhase5-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    // MARK: - Planner

    private func cleanItem(_ id: String, bytes: UInt64, selected: Bool = true, kind: CleanDryRunItem.Kind = .reclaimable) -> CleanDryRunItem {
        CleanDryRunItem(
            id: id, section: "User", title: id, detail: "", sizeText: "\(bytes)B",
            estimatedBytes: bytes, itemCount: nil, kind: kind, isSelected: selected
        )
    }

    func testCleanPlanRequiresCompletedPreview() {
        let readiness = DestructiveExecutionPlanner.clean(items: [cleanItem("a", bytes: 10)], sudoNotice: nil, hasCompletedScan: false)
        XCTAssertNil(readiness.plan)
        XCTAssertNotNil(readiness.blockingReason)
    }

    func testCleanPlanBlocksPartialSelectionBecauseMoleCannotSkipItems() {
        let items = [cleanItem("a", bytes: 10), cleanItem("b", bytes: 20, selected: false)]
        let readiness = DestructiveExecutionPlanner.clean(items: items, sudoNotice: nil, hasCompletedScan: true)
        XCTAssertNil(readiness.plan)
    }

    func testCleanPlanTotalsReclaimableItemsOnly() throws {
        let items = [
            cleanItem("a", bytes: 1_000),
            cleanItem("b", bytes: 2_000),
            cleanItem("skipped", bytes: 9_999, selected: false, kind: .skipped),
        ]
        let plan = try XCTUnwrap(
            DestructiveExecutionPlanner.clean(items: items, sudoNotice: "needs sudo", hasCompletedScan: true).plan
        )
        XCTAssertEqual(plan.arguments, ["clean"])
        XCTAssertEqual(plan.itemCount, 2)
        XCTAssertEqual(plan.estimatedBytes, 3_000)
        XCTAssertEqual(plan.mode, .inApp)
        XCTAssertTrue(plan.supportsAdministrator)
        XCTAssertEqual(plan.warnings.count, 3, "sudo notice adds the system-level warning")
        XCTAssertFalse(plan.arguments.contains("--dry-run"))
    }

    func testOptimizePlanHasNoByteEstimate() throws {
        let report = OptimizeDryRunReport(items: [
            OptimizeDryRunItem(id: "1", section: "Caches", title: "Refresh caches", status: .actionable, isSelected: true),
        ])
        let plan = try XCTUnwrap(DestructiveExecutionPlanner.optimize(report: report).plan)
        XCTAssertNil(plan.estimatedBytes)
        XCTAssertEqual(plan.estimatedSpaceText, "—")
        XCTAssertEqual(plan.itemCount, 1)
    }

    func testPurgePlanUsesUnattendedFlag() throws {
        let items = [PurgeDryRunItem(id: "p", title: "node_modules", detail: "~/Code/app", sizeText: "1GB", estimatedBytes: 1_000_000)]
        let plan = try XCTUnwrap(DestructiveExecutionPlanner.purge(items: items, hasCompletedScan: true).plan)
        XCTAssertEqual(plan.arguments, ["purge", "--yes"])
        XCTAssertFalse(plan.supportsAdministrator)
    }

    func testUninstallPlanHandsOffToTerminalAndAddsWithDataOnlyWhenSelected() throws {
        let appFile = UninstallFileEntry(id: "a", path: "/Applications/Foo.app", sizeText: "10MB", estimatedBytes: 10, isPersonalData: false, isSelected: true)
        let data = UninstallFileEntry(id: "d", path: "~/Library/Application Support/Foo", sizeText: "5MB", estimatedBytes: 5, isPersonalData: true, isSelected: false)
        var dryRun = UninstallDryRunPlan(appNames: ["Foo"], filesToRemove: [appFile], personalDataKept: [data])

        let withoutData = try XCTUnwrap(DestructiveExecutionPlanner.uninstall(plan: dryRun).plan)
        XCTAssertEqual(withoutData.arguments, ["uninstall", "Foo"])
        XCTAssertEqual(withoutData.mode, .terminalHandoff)
        XCTAssertEqual(withoutData.itemCount, 1)

        dryRun.personalDataKept[0].isSelected = true
        let withData = try XCTUnwrap(DestructiveExecutionPlanner.uninstall(plan: dryRun).plan)
        XCTAssertEqual(withData.arguments, ["uninstall", "--with-data", "Foo"])
        XCTAssertEqual(withData.estimatedBytes, 15)

        dryRun.filesToRemove[0].isSelected = false
        XCTAssertNil(DestructiveExecutionPlanner.uninstall(plan: dryRun).plan)
    }

    func testInstallerPlanCountsSelectedFiles() throws {
        let items = [
            InstallerDryRunItem(id: "1", filename: "a.dmg", sizeText: "1MB", estimatedBytes: 100, sourceFolder: "Downloads"),
            InstallerDryRunItem(id: "2", filename: "b.pkg", sizeText: "2MB", estimatedBytes: 200, sourceFolder: "Downloads", isSelected: false),
        ]
        let plan = try XCTUnwrap(DestructiveExecutionPlanner.installer(items: items, hasCompletedScan: true).plan)
        XCTAssertEqual(plan.itemCount, 1)
        XCTAssertEqual(plan.estimatedBytes, 100)
        XCTAssertEqual(plan.mode, .terminalHandoff)
    }

    func testShellQuoting() {
        XCTAssertEqual(ShellQuoting.quote("clean"), "clean")
        XCTAssertEqual(ShellQuoting.quote("--with-data"), "--with-data")
        XCTAssertEqual(ShellQuoting.quote("Visual Studio Code"), "'Visual Studio Code'")
        XCTAssertEqual(ShellQuoting.quote("it's"), "'it'\\''s'")
        XCTAssertEqual(ShellQuoting.quote("$(rm -rf ~)"), "'$(rm -rf ~)'")
        XCTAssertEqual(ShellQuoting.quote(""), "''")
    }

    @MainActor
    func testHandoffScriptQuotesAppNames() throws {
        let plan = DestructiveExecutionPlan(
            operation: .uninstall,
            arguments: ["uninstall", "Bob's $(App)"],
            items: [], estimatedBytes: nil, itemCount: 0, warnings: [],
            mode: .terminalHandoff, supportsAdministrator: false
        )
        let script = ExecutionViewModel.handoffScriptContents(plan: plan, moURL: URL(fileURLWithPath: "/opt/homebrew/bin/mo"))
        XCTAssertTrue(script.contains("/opt/homebrew/bin/mo uninstall 'Bob'\\''s $(App)'"))
        XCTAssertTrue(script.hasPrefix("#!/bin/zsh"))
        XCTAssertFalse(script.contains("status="), "zsh's $status is read-only")
    }

    // MARK: - Output parsing

    func testSudoPromptScannerDetectsPromptsAcrossChunks() {
        var scanner = SudoPromptScanner()
        XCTAssertEqual(scanner.feed("We trust you have received the usual lecture\r\nMOLEHORIZON_SUDO"), [])
        XCTAssertEqual(scanner.feed("_PROMPT:"), [.authorization])
        XCTAssertEqual(scanner.feed("\r\nSorry, try again.\r\nMOLEHORIZON_SUDO_PROMPT:"), [.authorization])
        XCTAssertEqual(scanner.feed("Enter your credentials:\r\nPassword:"), [.revalidation])
        XCTAssertEqual(scanner.feed("nothing here"), [])
    }

    func testOutputLineSplitterHandlesCarriageReturnsAndANSI() {
        var splitter = OutputLineSplitter()
        var lines = splitter.append(Data("\u{1B}[32mCleanup complete\u{1B}[0m\nScanning\r⠋ spinner\rRemo".utf8))
        lines += splitter.append(Data("ved: 1.2GB\n\n".utf8))
        lines += splitter.flush()
        XCTAssertEqual(lines, ["Cleanup complete", "Scanning", "Removed: 1.2GB"])
    }

    func testExecutionSummaryParser() {
        let lines = [
            "Running in non-interactive mode",
            "==================",
            "Cleanup complete",
            "Removed: 1.21GB · 342 items",
            "Free space: 120.4GB (+1.2GB)",
            "==================",
        ]
        XCTAssertEqual(
            ExecutionSummaryParser.summarize(lines),
            "Cleanup complete · Removed: 1.21GB · 342 items · Free space: 120.4GB (+1.2GB)"
        )
        XCTAssertNil(ExecutionSummaryParser.summarize(["nothing to see"]))
    }

    // MARK: - HistoryStore

    func testHistoryStoreRoundTripUpdateAndLogFile() async throws {
        let store = HistoryStore(
            directory: tempDirectory.appendingPathComponent("support"),
            logsDirectory: tempDirectory.appendingPathComponent("logs")
        )
        let emptyRecords = await store.loadRecords()
        XCTAssertTrue(emptyRecords.isEmpty)

        let id = UUID()
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let logURL = try await store.makeLogFile(command: "clean", id: id, startedAt: start)
        XCTAssertTrue(FileManager.default.fileExists(atPath: logURL.path))
        let perms = try FileManager.default.attributesOfItem(atPath: logURL.path)[.posixPermissions] as? Int
        XCTAssertEqual(perms, 0o600)

        var record = HorizonExecutionRecord(
            id: id, command: "clean", arguments: ["clean"], startedAt: start, endedAt: start,
            confirmedItemCount: 3, estimatedBytes: 4_096, outcome: .failed, exitCode: 1,
            usedAdministratorPrivileges: false, summaryLine: nil, errorMessage: "boom", logFilePath: logURL.path
        )
        try await store.save(record)
        record.outcome = .succeeded
        record.summaryLine = "Cleanup complete"
        try await store.save(record)

        let older = HorizonExecutionRecord(
            command: "purge", arguments: ["purge", "--yes"], startedAt: start.addingTimeInterval(-60),
            endedAt: start, confirmedItemCount: 1, estimatedBytes: 1, outcome: .cancelled, exitCode: nil,
            usedAdministratorPrivileges: false, summaryLine: nil, errorMessage: nil, logFilePath: logURL.path
        )
        try await store.save(older)

        let records = await store.loadRecords()
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(records.first?.id, id, "newest first")
        XCTAssertEqual(records.first?.outcome, .succeeded, "saving the same id replaces the record")
        XCTAssertEqual(records.first?.summaryLine, "Cleanup complete")

        try await store.removeAll()
        let cleared = await store.loadRecords()
        XCTAssertTrue(cleared.isEmpty)
    }

    // MARK: - Runner (fake mo)

    private func makeFakeMo(_ body: String) throws -> URL {
        let url = tempDirectory.appendingPathComponent("mo")
        try ("#!/bin/sh\n" + body + "\n").write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url
    }

    private func makeLog() -> URL {
        let url = tempDirectory.appendingPathComponent("run.log")
        FileManager.default.createFile(atPath: url.path, contents: Data("# header\n".utf8))
        return url
    }

    func testRunnerStreamsOutputToLogAndScrubsMoleEnvironment() async throws {
        let mo = try makeFakeMo("""
        echo "Running in non-interactive mode"
        printf 'progress 1\\rprogress 2\\r'
        echo "args: $*"
        [ -n "$MOLE_DRY_RUN" ] && echo "LEAKED_DRY_RUN"
        [ -t 0 ] && echo "STDIN_IS_TTY"
        echo "Cleanup complete" >&2
        echo "Removed: 1.5GB · 12 items"
        exit 3
        """)
        let log = makeLog()
        let collected = OSAllocatedUnfairLock<[String]>(initialState: [])

        setenv("MOLE_DRY_RUN", "1", 1)
        defer { unsetenv("MOLE_DRY_RUN") }

        let result = try await MoleExecutionRunner.run(
            moURL: mo,
            arguments: ["clean"],
            logURL: log,
            administrator: false,
            passwordProvider: { _ in XCTFail("no password needed"); return nil },
            onLine: { line in collected.withLock { $0.append(line) } }
        )

        XCTAssertEqual(result.exitCode, 3)
        XCTAssertFalse(result.wasCancelled)
        XCTAssertFalse(result.authorizationFailed)

        let lines = collected.withLock { $0 }
        XCTAssertTrue(lines.contains("args: clean"))
        XCTAssertTrue(lines.contains("progress 2"))
        XCTAssertTrue(lines.contains("Cleanup complete"), "stderr is captured too")
        XCTAssertFalse(lines.contains("# header"), "lines written before the run are not replayed")
        XCTAssertFalse(lines.contains("LEAKED_DRY_RUN"))
        XCTAssertFalse(lines.contains("STDIN_IS_TTY"))

        let transcript = try String(contentsOf: log, encoding: .utf8)
        XCTAssertTrue(transcript.hasPrefix("# header\n"))
        XCTAssertTrue(transcript.contains("Removed: 1.5GB · 12 items"))
    }

    func testRunnerCancellationTerminatesProcess() async throws {
        let mo = try makeFakeMo("echo started\nexec sleep 30")
        let log = makeLog()
        let started = Date()

        let task = Task {
            try await MoleExecutionRunner.run(
                moURL: mo, arguments: ["clean"], logURL: log, administrator: false,
                passwordProvider: { _ in nil }, onLine: { _ in }
            )
        }
        try await Task.sleep(for: .milliseconds(400))
        task.cancel()
        let result = try await task.value

        XCTAssertTrue(result.wasCancelled)
        XCTAssertLessThan(Date().timeIntervalSince(started), 10)
    }

    /// Drives the real pseudo-terminal + sudo path, declining the password prompt.
    /// Verifies that `mo` never starts when authorization is refused.
    func testPrivilegedRunAbortsWithoutStartingMoWhenPasswordDeclined() async throws {
        let marker = tempDirectory.appendingPathComponent("mo-started")
        let mo = try makeFakeMo("touch '\(marker.path)'\necho should-not-run")
        let log = makeLog()
        let prompted = OSAllocatedUnfairLock(initialState: 0)

        let result = try await MoleExecutionRunner.run(
            moURL: mo, arguments: ["clean"], logURL: log, administrator: true,
            passwordProvider: { attempt in
                prompted.withLock { $0 = attempt }
                return nil
            },
            onLine: { _ in }
        )

        guard prompted.withLock({ $0 }) > 0 else {
            throw XCTSkip("sudo did not prompt (passwordless sudo or Touch ID); cannot test the decline path here.")
        }
        XCTAssertTrue(result.authorizationFailed)
        XCTAssertEqual(result.exitCode, PrivilegeRunner.authorizationFailedExitCode)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path), "mo must not run without authorization")
    }

    func testPrivilegeInvocationPassesArgumentsPositionally() {
        let args = PrivilegeRunner.makeInvocation(
            moURL: URL(fileURLWithPath: "/opt/homebrew/bin/mo"),
            arguments: ["clean", "$(evil)"],
            logURL: URL(fileURLWithPath: "/tmp/x y.log")
        )
        XCTAssertEqual(Array(args.prefix(4)), ["-q", "/dev/null", "/bin/sh", "-c"])
        XCTAssertEqual(Array(args.suffix(4)), ["/tmp/x y.log", "/opt/homebrew/bin/mo", "clean", "$(evil)"])
        XCTAssertFalse(args[4].contains("evil"), "arguments are never interpolated into the wrapper script")
        XCTAssertTrue(args[4].contains(PrivilegeRunner.promptMarker))
        XCTAssertTrue(args[4].contains("sudo -k"), "ticket is revoked after mo exits")
    }
}
