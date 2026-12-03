import SwiftUI

@main
struct MoleHorizonApp: App {
    @State private var appState = AppState()
    @State private var statusViewModel = StatusViewModel()
    @State private var cleanViewModel = CleanDryRunViewModel()
    @State private var uninstallViewModel = UninstallViewModel()
    @State private var optimizeViewModel = OptimizeViewModel()
    @State private var analyzeViewModel = AnalyzeViewModel()
    @State private var purgeViewModel = PurgeViewModel()
    @State private var installerViewModel = InstallerViewModel()
    @State private var historyViewModel = HistoryViewModel()
    @State private var executionViewModel = ExecutionViewModel()

    private let snapshotDirectory: URL? = Self.argumentURL(flag: "--snapshot-dir")
    private let snapshotPhase2Directory: URL? = Self.argumentURL(flag: "--snapshot-phase2-dir")
    private let snapshotPhase3Directory: URL? = Self.argumentURL(flag: "--snapshot-phase3-dir")
    private let snapshotPhase4Directory: URL? = Self.argumentURL(flag: "--snapshot-phase4-dir")

    var body: some Scene {
        WindowGroup {
            RootView(
                appState: appState,
                statusViewModel: statusViewModel,
                cleanViewModel: cleanViewModel,
                uninstallViewModel: uninstallViewModel,
                optimizeViewModel: optimizeViewModel,
                analyzeViewModel: analyzeViewModel,
                purgeViewModel: purgeViewModel,
                installerViewModel: installerViewModel,
                historyViewModel: historyViewModel,
                executionViewModel: executionViewModel,
                snapshotDirectory: snapshotDirectory,
                snapshotPhase2Directory: snapshotPhase2Directory,
                snapshotPhase3Directory: snapshotPhase3Directory,
                snapshotPhase4Directory: snapshotPhase4Directory
            )
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 760)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)

        Settings {
            SettingsView(
                cliPath: appState.executableURL?.path ?? "Not found",
                cliVersion: appState.cliVersion
            )
        }
    }

    private static func argumentURL(flag: String) -> URL? {
        let args = ProcessInfo.processInfo.arguments
        guard let flagIndex = args.firstIndex(of: flag),
              args.indices.contains(flagIndex + 1) else {
            return nil
        }
        return URL(fileURLWithPath: args[flagIndex + 1])
    }
}
