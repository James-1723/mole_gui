import XCTest
@testable import MoleHorizon

final class Phase3ParsersAndConfigTests: XCTestCase {
    func testHistoryJSONDecoding() throws {
        let json = """
        {
          "logs": {
            "operations": "/Users/test/Library/Logs/mole/operations.log",
            "deletions": "/Users/test/Library/Logs/mole/deletions.log"
          },
          "limit": 5,
          "sessions": [
            {
              "command": "clean-dry-run",
              "run_id": "20261203155424-19663",
              "attribution": "run",
              "started_at": "2026-12-03 15:54:24",
              "ended_at": "2026-12-03 15:55:04",
              "items": 886,
              "size": "6.70GB",
              "operation_count": 117,
              "failed_tasks": 0,
              "actions": {"removed": 0, "trashed": 0, "skipped": 117, "failed": 0, "rebuilt": 0, "other": 0}
            }
          ],
          "deletions": []
        }
        """

        let report = try JSONDecoder().decode(MoleHistoryReport.self, from: Data(json.utf8))
        XCTAssertEqual(report.sessions.count, 1)
        XCTAssertEqual(report.sessions.first?.command, "clean-dry-run")
        XCTAssertEqual(report.sessions.first?.size, "6.70GB")
        XCTAssertEqual(report.sessions.first?.actions.skipped, 117)
    }

    func testAnalyzeJSONDecoding() throws {
        let json = """
        {
          "scan_status": "complete",
          "path": "/Users/test/mole_gui",
          "overview": false,
          "entries": [
            {
              "scan_status": "complete",
              "name": "build",
              "path": "/Users/test/mole_gui/build",
              "size": 263450624,
              "is_dir": true,
              "cleanable": true
            },
            {
              "scan_status": "complete",
              "name": "README.md",
              "path": "/Users/test/mole_gui/README.md",
              "size": 1340,
              "is_dir": false
            }
          ],
          "total_size": 263451964,
          "total_files": 39
        }
        """

        let report = try JSONDecoder().decode(MoleAnalyzeReport.self, from: Data(json.utf8))
        XCTAssertEqual(report.entries.count, 2)
        XCTAssertTrue(report.entries[0].cleanable)
        XCTAssertFalse(report.entries[1].cleanable)
        XCTAssertEqual(report.totalFiles, 39)
    }

    func testUninstallListAndDryRunParsing() throws {
        let listJSON = """
        [
          {
            "name": "RunCat",
            "bundle_id": "com.kyome.RunCat",
            "source": "App",
            "uninstall_name": "RunCat",
            "path": "/Applications/RunCat.app",
            "size": "--"
          }
        ]
        """
        let apps = try JSONDecoder().decode([InstalledAppInfo].self, from: Data(listJSON.utf8))
        XCTAssertEqual(apps.count, 1)
        XCTAssertEqual(apps[0].uninstallName, "RunCat")

        let dryRunOutput = """
        ○ DRY RUN MODE, No app files or settings will be modified
        ◎ Matched 1 app(s):
        1. RunCat  2.6MB  |  Last: 2w ago

        Files to be removed:
        ◎ RunCat · 2.6MB
          ✓ /Applications/RunCat.app · 2.6MB

        Personal data kept:
          ⊙ ~/Library/Containers/com.kyome.RunCat
          ⊙ ~/Library/Application Scripts/com.kyome.RunCat
        """

        let plan = UninstallDryRunParser.parse(output: dryRunOutput, appNames: ["RunCat"])
        XCTAssertEqual(plan.filesToRemove.count, 1)
        XCTAssertEqual(plan.filesToRemove[0].path, "/Applications/RunCat.app")
        XCTAssertEqual(plan.filesToRemove[0].estimatedBytes, 2_600_000)
        XCTAssertTrue(plan.filesToRemove[0].isSelected)
        XCTAssertEqual(plan.personalDataKept.count, 2)
        XCTAssertFalse(plan.personalDataKept[0].isSelected)
    }

    func testOptimizeDryRunParser() {
        let output = """
        ⚙ System  17/24 GB RAM | 702/926 GB Disk | Uptime 2d
          ✓ No sustained high-CPU bottleneck detected
        ➤ Finder Cache Refresh
          ○ QuickLook thumbnails refreshed
          ○ Icon services cache rebuilt
        ➤ Shared File Lists
          - Shared file lists not readable
        ➤ Broken Config Repair
          ○ All preference files valid
        ➤ Database Optimization
          ○ No databases found to optimize
        Would apply 2 optimizations
        1 unchanged | 0 skipped | 1 unavailable
        """

        let report = OptimizeDryRunParser.parse(output: output)
        XCTAssertEqual(report.systemInfo, "System  17/24 GB RAM | 702/926 GB Disk | Uptime 2d")
        XCTAssertEqual(report.items.count, 5)
        XCTAssertEqual(report.items[0].status, .actionable)
        XCTAssertEqual(report.items[2].status, .skippedOrUnavailable)
        XCTAssertEqual(report.items[3].status, .skippedOrUnavailable)
        XCTAssertEqual(report.items[4].status, .skippedOrUnavailable)
        XCTAssertEqual(report.wouldApplySummary, "Would apply 2 optimizations")
    }

    func testInstallerDryRunParser() {
        let output = """
        ○ DRY RUN MODE, No installer files will be removed
        Select Installers to Remove · 0B, 0 selected
        ➤ ○ FX-Steam-Launcher-1.9.9.dmg                94.3MB | Downloads
          ○ Meta Quest Virtual Display.dmg             53.9MB | Downloads
        """

        let (items, _) = InstallerDryRunParser.parse(output: output)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].filename, "FX-Steam-Launcher-1.9.9.dmg")
        XCTAssertEqual(items[0].sizeText, "94.3MB")
        XCTAssertEqual(items[0].estimatedBytes, 94_300_000)
        XCTAssertEqual(items[0].sourceFolder, "Downloads")
        XCTAssertEqual(items[1].filename, "Meta Quest Virtual Display.dmg")
    }

    func testMoleConfigStoreRoundTripInTempDirectory() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MoleConfigStoreTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = MoleConfigStore(baseDirectory: tempDir)
        XCTAssertEqual(try store.loadEntries(kind: .cleanWhitelist), [])

        try store.saveEntries(["  ~/Library/Caches/Keep  ", "~/Library/Caches/Keep", "# comment", "/tmp/x"], kind: .cleanWhitelist)
        let loaded = try store.loadEntries(kind: .cleanWhitelist)
        XCTAssertEqual(loaded, ["~/Library/Caches/Keep", "/tmp/x"])
    }
}
