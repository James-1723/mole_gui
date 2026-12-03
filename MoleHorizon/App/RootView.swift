import AppKit
import SwiftUI

/// Top-level Mole Horizon root view orchestrating Ground <-> Starfield navigation and all 28 constellation panels.
public struct RootView: View {
    @Bindable var appState: AppState
    @Bindable var statusViewModel: StatusViewModel
    @Bindable var cleanViewModel: CleanDryRunViewModel
    @Bindable var uninstallViewModel: UninstallViewModel
    @Bindable var optimizeViewModel: OptimizeViewModel
    @Bindable var analyzeViewModel: AnalyzeViewModel
    @Bindable var purgeViewModel: PurgeViewModel
    @Bindable var installerViewModel: InstallerViewModel
    @Bindable var historyViewModel: HistoryViewModel
    @Bindable var executionViewModel: ExecutionViewModel
    @State private var cameraController = HorizonCameraController()

    let snapshotDirectory: URL?
    let snapshotPhase2Directory: URL?
    let snapshotPhase3Directory: URL?
    let snapshotPhase4Directory: URL?

    @AppStorage("statusRefreshInterval") private var refreshInterval: Int = 1
    @AppStorage("preferReducedMotion") private var preferReducedMotion: Bool = false
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    public init(
        appState: AppState,
        statusViewModel: StatusViewModel,
        cleanViewModel: CleanDryRunViewModel,
        uninstallViewModel: UninstallViewModel,
        optimizeViewModel: OptimizeViewModel,
        analyzeViewModel: AnalyzeViewModel,
        purgeViewModel: PurgeViewModel,
        installerViewModel: InstallerViewModel,
        historyViewModel: HistoryViewModel,
        executionViewModel: ExecutionViewModel,
        snapshotDirectory: URL? = nil,
        snapshotPhase2Directory: URL? = nil,
        snapshotPhase3Directory: URL? = nil,
        snapshotPhase4Directory: URL? = nil
    ) {
        self.appState = appState
        self.statusViewModel = statusViewModel
        self.cleanViewModel = cleanViewModel
        self.uninstallViewModel = uninstallViewModel
        self.optimizeViewModel = optimizeViewModel
        self.analyzeViewModel = analyzeViewModel
        self.purgeViewModel = purgeViewModel
        self.installerViewModel = installerViewModel
        self.historyViewModel = historyViewModel
        self.executionViewModel = executionViewModel
        self.snapshotDirectory = snapshotDirectory
        self.snapshotPhase2Directory = snapshotPhase2Directory
        self.snapshotPhase3Directory = snapshotPhase3Directory
        self.snapshotPhase4Directory = snapshotPhase4Directory
    }

    private var passwordRequestBinding: Binding<ExecutionViewModel.PasswordRequest?> {
        Binding(
            get: { executionViewModel.passwordRequest },
            set: { newValue in
                if newValue == nil, executionViewModel.passwordRequest != nil {
                    executionViewModel.cancelPasswordRequest()
                }
            }
        )
    }

    private var effectiveReduceMotion: Bool {
        systemReduceMotion || preferReducedMotion
    }

    private var isOperationRunning: Bool {
        cleanViewModel.isScanning ||
        uninstallViewModel.isBusy ||
        optimizeViewModel.isScanning ||
        analyzeViewModel.isScanning ||
        purgeViewModel.isScanning ||
        installerViewModel.isBusy ||
        historyViewModel.isLoading ||
        executionViewModel.isRunning
    }

    public var body: some View {
        ZStack {
            contentRoot
                .sheet(item: passwordRequestBinding) { request in
                    AdministratorPasswordSheet(
                        request: request,
                        onSubmit: { executionViewModel.submitPassword($0) },
                        onCancel: { executionViewModel.cancelPasswordRequest() }
                    )
                    .interactiveDismissDisabled()
                }
        }
        .preferredColorScheme(.dark)
        .frame(minWidth: 1000, minHeight: 680)
        .sheet(item: $executionViewModel.pendingConfirmation) { plan in
            DestructiveConfirmationSheet(
                plan: plan,
                onCancel: { executionViewModel.dismissConfirmation() },
                onConfirm: { useAdministrator in
                    guard let moURL = appState.executableURL else {
                        executionViewModel.dismissConfirmation()
                        return
                    }
                    executionViewModel.confirm(plan, useAdministrator: useAdministrator, moURL: moURL)
                }
            )
        }
        .onChange(of: isOperationRunning) { _, running in
            cameraController.scene?.setOperationRunning(running)
        }
        .task {
            executionViewModel.onRunFinished = { [cleanViewModel, optimizeViewModel, purgeViewModel, historyViewModel, appState] operation in
                // The preview no longer reflects the disk after a real run: require a fresh one.
                switch operation {
                case .clean: cleanViewModel.invalidatePreview()
                case .optimize: optimizeViewModel.invalidatePreview()
                case .purge: purgeViewModel.invalidatePreview()
                case .uninstall, .installer: break
                }
                if let moURL = appState.executableURL {
                    Task { await historyViewModel.loadHistory(moURL: moURL) }
                }
            }
            await executionViewModel.loadRecords()
            if appState.detectionResult == nil {
                await appState.detectCLI()
            }
            if let fpsProbeOutput = Self.fpsProbeOutputURL {
                await runFrameRateProbe(to: fpsProbeOutput)
                return
            }
            #if DEBUG
            if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "--snapshot-clean-preview"),
               ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
                await runCleanPreviewSnapshot(to: URL(fileURLWithPath: ProcessInfo.processInfo.arguments[index + 1]))
            } else if let snapshotPhase4Directory {
                await runPhase4SnapshotCapture(to: snapshotPhase4Directory)
            } else if let snapshotPhase3Directory {
                await runPhase3SnapshotCapture(to: snapshotPhase3Directory)
            } else if let snapshotPhase2Directory {
                await runPhase2SnapshotCapture(to: snapshotPhase2Directory)
            } else if let snapshotDirectory {
                await runPhase1SnapshotCapture(to: snapshotDirectory)
            }
            #endif
        }
    }

    @ViewBuilder
    private var contentRoot: some View {
        switch appState.detectionResult {
        case .none:
            ZStack {
                HorizonBackdropView()
                VStack(spacing: 12) {
                    ProgressView()
                    Text(String(localized: "Locating Mole CLI..."))
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.textSecondary)
                }
            }

        case .notFound(let searchedPaths):
            ZStack {
                HorizonBackdropView()
                VStack {
                    HUDHeaderView(
                        leftLabel: "MOLE · 7 GODS · CLI MISSING",
                        rightLabel: "SETUP"
                    )
                    Spacer()
                    MoleMissingView(
                        searchedPaths: searchedPaths,
                        isRechecking: appState.isCheckingCLI,
                        onRecheck: {
                            Task {
                                await appState.detectCLI()
                            }
                        }
                    )
                    Spacer()
                }
            }

        case .found(let moURL, _):
            ZStack {
                HorizonSpriteCanvasView(
                    cameraController: cameraController,
                    reduceMotion: effectiveReduceMotion
                )
                .ignoresSafeArea()

                horizonOverlay(moURL: moURL)
                    .opacity(cameraController.reduceMotionFadeOpacity)
            }
        }
    }

    @ViewBuilder
    private func horizonOverlay(moURL: URL) -> some View {
        VStack(spacing: 0) {
            topHUD

            switch cameraController.stage {
            case .ground:
                groundOverlay
            case .ascending, .descending:
                transitionOverlay
            case .starfield:
                starfieldOverlay(moURL: moURL)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    private var topHUD: some View {
        HStack(alignment: .center) {
            Text("MOLE · 7 GODS · v\(appState.cliVersion)")
                .font(HorizonTheme.monoLabel(11, weight: .semibold))
                .tracking(1.6)
                .foregroundStyle(HorizonTheme.textSecondary)

            Spacer()

            HStack(spacing: 10) {
                Text(cameraController.hudPageIndicator)
                    .font(HorizonTheme.monoLabel(11, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(HorizonTheme.goldAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(HorizonTheme.cardBackground)
                            .overlay(Capsule().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                    )

                SettingsLink {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(HorizonTheme.textSecondary)
                        .padding(6)
                        .background(
                            Circle()
                                .fill(HorizonTheme.cardBackground)
                                .overlay(Circle().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    private var groundOverlay: some View {
        let featuredGod = cameraController.hoveredGod

        return ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        featuredGod.map { "\($0.pageIndicator) · \($0.cliCommand.uppercased())" }
                        ?? String(localized: "GROUND HORIZON · SELECT A GUARDIAN").uppercased()
                    )
                    .font(HorizonTheme.monoLabel(11, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(HorizonTheme.goldAccent)

                    Text(featuredGod?.localizedName ?? "Mole Horizon")
                        .font(HorizonTheme.displayTitle(38, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)

                    Text(
                        featuredGod?.localizedSubtitle
                        ?? String(localized: "Select a mythological figure to ascend into its constellations.")
                    )
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(HorizonTheme.textSecondary)

                    if let featuredGod {
                        HStack(spacing: 8) {
                            Text(featuredGod.localizedPropDescription)
                                .font(HorizonTheme.monoLabel(11, weight: .semibold))
                                .foregroundStyle(HorizonTheme.deepNight)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(HorizonTheme.goldAccent))

                            Text(featuredGod.cliCommand)
                                .font(HorizonTheme.monoLabel(11))
                                .foregroundStyle(HorizonTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(HorizonTheme.cardElevatedBackground)
                                        .overlay(Capsule().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                                )
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(HorizonTheme.deepNight.opacity(0.68))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(HorizonTheme.cardBorder, lineWidth: 1)
                        )
                )

                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 14)

            groundHitTargets
        }
    }

    private var groundHitTargets: some View {
        GeometryReader { geo in
            let height = geo.size.height
            let spriteAreaHeight = GodGroundLayout.spriteMaxDisplayHeight
            let nameplateCenterY = height - (GodGroundLayout.pedestalOffsetFromBottom - 36)
            let buttonCenterY = nameplateCenterY - (spriteAreaHeight * 0.5)

            ZStack {
                ForEach(MythGod.allCases) { god in
                    let isHovered = cameraController.hoveredGod == god
                    let centerX = GodGroundLayout.centerX(for: god, inWidth: geo.size.width)

                    Button {
                        cameraController.ascend(to: god, reduceMotion: effectiveReduceMotion)
                    } label: {
                        VStack(spacing: 10) {
                            Color.clear
                                .frame(
                                    width: GodGroundLayout.spriteMaxDisplayWidth * 0.85,
                                    height: spriteAreaHeight
                                )

                            VStack(spacing: 2) {
                                Text(god.localizedName)
                                    .font(HorizonTheme.monoData(12, weight: .semibold))
                                    .foregroundStyle(
                                        isHovered ? HorizonTheme.goldAccent : HorizonTheme.textPrimary
                                    )
                                Text(god.cliCommand)
                                    .font(HorizonTheme.monoLabel(10))
                                    .foregroundStyle(HorizonTheme.monoMuted)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(
                                        isHovered
                                        ? HorizonTheme.cardElevatedBackground
                                        : HorizonTheme.cardBackground.opacity(0.84)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(
                                                isHovered ? HorizonTheme.goldAccent.opacity(0.75) : HorizonTheme.cardBorder,
                                                lineWidth: 1
                                            )
                                    )
                            )
                        }
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        if hovering {
                            cameraController.hoveredGod = god
                        } else if cameraController.hoveredGod == god {
                            cameraController.hoveredGod = nil
                        }
                    }
                    .accessibilityLabel("\(god.localizedName) (\(god.cliCommand))")
                    .position(x: centerX, y: buttonCenterY)
                }
            }
        }
    }

    private var transitionOverlay: some View {
        VStack {
            Spacer()
            HStack(spacing: 10) {
                Rectangle()
                    .fill(HorizonTheme.goldAccent)
                    .frame(width: 6, height: 6)
                Text(
                    cameraController.stage == .ascending
                    ? String(localized: "Ascending to Starfield...")
                    : String(localized: "Descending to Ground...")
                )
                .font(HorizonTheme.monoLabel(12, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(HorizonTheme.textPrimary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(HorizonTheme.cardBackground)
                    .overlay(Capsule().stroke(HorizonTheme.cardBorder, lineWidth: 1))
            )
            .padding(.bottom, 28)
        }
    }

    @ViewBuilder
    private func starfieldOverlay(moURL: URL) -> some View {
        if let activeGod = cameraController.activeGod {
            let constellations = ConstellationCatalog.constellations(for: activeGod)

            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    Button {
                        cameraController.descendToGround(reduceMotion: effectiveReduceMotion)
                    } label: {
                        Label(String(localized: "Return to Ground"), systemImage: "arrow.down")
                            .font(HorizonTheme.monoLabel(12, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(HorizonTheme.cardElevatedBackground)
                                    .overlay(Capsule().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                            )
                            .foregroundStyle(HorizonTheme.sandHorizon)
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(activeGod.localizedName) · \(activeGod.cliCommand)")
                            .font(HorizonTheme.displayTitle(24, weight: .light))
                            .foregroundStyle(HorizonTheme.textPrimary)
                        Text(activeGod.localizedSubtitle)
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                    }

                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 10)

                ConstellationCanvasView(
                    constellations: constellations,
                    litCount: cameraController.constellationsLitCount,
                    selectedConstellation: cameraController.selectedConstellation,
                    isOperationRunning: isOperationRunning,
                    reduceMotion: effectiveReduceMotion,
                    onSelect: { spec in
                        withAnimation(effectiveReduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                            if cameraController.selectedConstellation?.id == spec.id {
                                cameraController.selectedConstellation = nil
                            } else {
                                cameraController.selectedConstellation = spec
                            }
                        }
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: cameraController.selectedConstellation == nil ? .infinity : 225)
                .padding(.top, 8)

                if let selected = cameraController.selectedConstellation {
                    selectedConstellationDrawer(spec: selected, god: activeGod, moURL: moURL)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 16)
                        .transition(effectiveReduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    @ViewBuilder
    private func selectedConstellationDrawer(
        spec: ConstellationSpec,
        god: MythGod,
        moURL: URL
    ) -> some View {
        FolderCardView(
            tabTitle: "\(spec.constellationName) · \(spec.localizedOperationTitle)",
            accentColor: god.accentColor,
            headerAccessory: { closeDrawerButton }
        ) {
            // At least 385pt; grows with taller windows so long previews show more rows.
            constellationPanelContent(spec: spec, god: god, moURL: moURL)
                .frame(minHeight: 385, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func constellationPanelContent(
        spec: ConstellationSpec,
        god: MythGod,
        moURL: URL
    ) -> some View {
        switch spec.id {
        // MARK: - Hercules (mo clean)
        case "hercules-dry-run":
            CleanDryRunVerificationView(moURL: moURL, viewModel: cleanViewModel)
        case "hercules-execute":
            ExecuteGateCardView(
                title: String(localized: "Execute Cleanup"),
                operation: .clean,
                selectedItemsCount: cleanViewModel.selectedCount,
                estimatedSpaceText: cleanViewModel.selectedBytesFormatted,
                readiness: DestructiveExecutionPlanner.clean(
                    items: cleanViewModel.items,
                    sudoNotice: cleanViewModel.summary.sudoNotice,
                    hasCompletedScan: cleanViewModel.hasCompletedScan
                ),
                executionViewModel: executionViewModel,
                onJumpToPreview: { selectConstellation(id: "hercules-dry-run", god: .hercules) }
            )
        case "hercules-whitelist":
            ConfigListEditorView(
                kind: .cleanWhitelist,
                title: String(localized: "Clean Whitelist"),
                subtitle: String(localized: "Protected cache patterns skipped during `mo clean`."),
                placeholder: "~/Library/Caches/com.example.keep"
            )
        case "hercules-history":
            HistoryView(moURL: moURL, defaultCommandFilter: "clean", viewModel: historyViewModel, executionViewModel: executionViewModel)

        // MARK: - Hades (mo uninstall)
        case "hades-dry-run":
            UninstallPanelView(moURL: moURL, mode: .dryRunPreview, viewModel: uninstallViewModel)
        case "hades-apps":
            UninstallPanelView(moURL: moURL, mode: .installedAppsList, viewModel: uninstallViewModel)
        case "hades-execute":
            ExecuteGateCardView(
                title: String(localized: "Send to Trash"),
                operation: .uninstall,
                selectedItemsCount: uninstallViewModel.selectedPreviewCount,
                estimatedSpaceText: uninstallViewModel.selectedPreviewBytesFormatted,
                readiness: DestructiveExecutionPlanner.uninstall(plan: uninstallViewModel.plan),
                executionViewModel: executionViewModel,
                onJumpToPreview: { selectConstellation(id: "hades-dry-run", god: .hades) }
            )
        case "hades-history":
            HistoryView(moURL: moURL, defaultCommandFilter: "uninstall", viewModel: historyViewModel, executionViewModel: executionViewModel)

        // MARK: - Hephaestus (mo optimize)
        case "hephaestus-dry-run":
            OptimizePanelView(moURL: moURL, viewModel: optimizeViewModel)
        case "hephaestus-execute":
            ExecuteGateCardView(
                title: String(localized: "Execute Optimize"),
                operation: .optimize,
                selectedItemsCount: optimizeViewModel.actionableSelectedCount,
                estimatedSpaceText: String(localized: "\(optimizeViewModel.actionableSelectedCount) TASKS"),
                readiness: DestructiveExecutionPlanner.optimize(report: optimizeViewModel.report),
                executionViewModel: executionViewModel,
                onJumpToPreview: { selectConstellation(id: "hephaestus-dry-run", god: .hephaestus) }
            )
        case "hephaestus-whitelist":
            ConfigListEditorView(
                kind: .optimizeWhitelist,
                title: String(localized: "Optimize Whitelist"),
                subtitle: String(localized: "Protected maintenance checks skipped during `mo optimize`."),
                placeholder: "dns_cache"
            )
        case "hephaestus-history":
            HistoryView(moURL: moURL, defaultCommandFilter: "optimize", viewModel: historyViewModel, executionViewModel: executionViewModel)

        // MARK: - Athena (mo analyze)
        case "athena-overview":
            AnalyzePanelView(moURL: moURL, initialPath: nil, allowFolderPicker: false, viewModel: analyzeViewModel)
        case "athena-folder":
            AnalyzePanelView(moURL: moURL, initialPath: nil, allowFolderPicker: true, viewModel: analyzeViewModel)
        case "athena-volumes":
            AnalyzePanelView(moURL: moURL, initialPath: "/Volumes", allowFolderPicker: false, viewModel: analyzeViewModel)
        case "athena-history":
            HistoryView(moURL: moURL, defaultCommandFilter: nil, viewModel: historyViewModel, executionViewModel: executionViewModel)

        // MARK: - Asclepius (mo status)
        case "asclepius-live":
            StatusVerificationView(moURL: moURL, refreshInterval: refreshInterval, viewModel: statusViewModel)
        case "asclepius-snapshot":
            StatusSnapshotPanelView(moURL: moURL)
        case "asclepius-alerts":
            ProcessWatchPanelView(moURL: moURL, refreshInterval: refreshInterval, viewModel: statusViewModel)
        case "asclepius-history":
            HistoryView(moURL: moURL, defaultCommandFilter: nil, viewModel: historyViewModel, executionViewModel: executionViewModel)

        // MARK: - Kronos (mo purge)
        case "kronos-dry-run":
            PurgePanelView(
                moURL: moURL,
                viewModel: purgeViewModel,
                onOpenScanPaths: { selectConstellation(id: "kronos-paths", god: .kronos) }
            )
        case "kronos-paths":
            ConfigListEditorView(
                kind: .purgePaths,
                title: String(localized: "Purge Scan Paths"),
                subtitle: String(localized: "Workspace directories scanned by `mo purge`."),
                placeholder: "~/Projects"
            )
        case "kronos-execute":
            ExecuteGateCardView(
                title: String(localized: "Execute Purge"),
                operation: .purge,
                selectedItemsCount: purgeViewModel.selectedCount,
                estimatedSpaceText: purgeViewModel.selectedBytesFormatted,
                readiness: DestructiveExecutionPlanner.purge(
                    items: purgeViewModel.items,
                    hasCompletedScan: purgeViewModel.hasCompletedScan
                ),
                executionViewModel: executionViewModel,
                onJumpToPreview: { selectConstellation(id: "kronos-dry-run", god: .kronos) }
            )
        case "kronos-history":
            HistoryView(moURL: moURL, defaultCommandFilter: "purge", viewModel: historyViewModel, executionViewModel: executionViewModel)

        // MARK: - Hermes (mo installer & mo slim)
        case "hermes-dry-run":
            InstallerPanelView(moURL: moURL, viewModel: installerViewModel)
        case "hermes-execute":
            ExecuteGateCardView(
                title: String(localized: "Clean Installers"),
                operation: .installer,
                selectedItemsCount: installerViewModel.selectedCount,
                estimatedSpaceText: installerViewModel.selectedBytesFormatted,
                readiness: DestructiveExecutionPlanner.installer(
                    items: installerViewModel.installerItems,
                    hasCompletedScan: installerViewModel.hasCompletedInstallerScan
                ),
                executionViewModel: executionViewModel,
                onJumpToPreview: { selectConstellation(id: "hermes-dry-run", god: .hermes) }
            )
        case "hermes-slim":
            SlimPreviewPanelView(moURL: moURL, viewModel: installerViewModel)
        case "hermes-history":
            HistoryView(moURL: moURL, defaultCommandFilter: "installer", viewModel: historyViewModel, executionViewModel: executionViewModel)

        default:
            HistoryView(moURL: moURL, defaultCommandFilter: nil, viewModel: historyViewModel, executionViewModel: executionViewModel)
        }
    }

    private func selectConstellation(id: String, god: MythGod) {
        if let target = ConstellationCatalog.constellations(for: god).first(where: { $0.id == id }) {
            cameraController.selectedConstellation = target
        }
    }

    private var closeDrawerButton: some View {
        Button {
            withAnimation(effectiveReduceMotion ? nil : .easeOut(duration: 0.2)) {
                cameraController.selectedConstellation = nil
            }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(HorizonTheme.textSecondary)
                .padding(6)
                .background(
                    Circle()
                        .fill(HorizonTheme.cardBackground)
                        .overlay(Circle().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 60 fps Verification

    /// `--fps-probe <output.json>`: measures real SpriteKit frame intervals across the main
    /// scene states, writes per-phase statistics as JSON and quits. Never runs `mo` commands.
    private static var fpsProbeOutputURL: URL? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--fps-probe"), args.indices.contains(index + 1) else {
            return nil
        }
        return URL(fileURLWithPath: args[index + 1])
    }

    private func runFrameRateProbe(to outputURL: URL) async {
        // Wait for the SpriteKit scene to attach.
        for _ in 0..<100 where cameraController.scene == nil {
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard let scene = cameraController.scene else {
            NSApplication.shared.terminate(nil)
            return
        }

        let probe = FrameRateProbe()
        scene.frameProbe = probe
        try? await Task.sleep(for: .seconds(2)) // warm-up: textures, first layout

        func measure(_ phase: String, seconds: Double, action: () -> Void = {}) async {
            probe.begin(phase)
            action()
            try? await Task.sleep(for: .seconds(seconds))
            probe.end()
        }

        await measure("ground-idle", seconds: 4)
        await measure("ground-hover", seconds: 3) { cameraController.hoveredGod = .hercules }
        cameraController.hoveredGod = nil
        await measure("ascend-transition", seconds: 2.5) {
            cameraController.ascend(to: .hercules, reduceMotion: false)
        }
        await measure("starfield-idle", seconds: 3)
        await measure("operation-running-effects", seconds: 3) { scene.setOperationRunning(true) }
        scene.setOperationRunning(false)
        await measure("descend-transition", seconds: 2.5) {
            cameraController.descendToGround(reduceMotion: false)
        }

        scene.frameProbe = nil
        let stats = probe.stats()
        let screen = NSScreen.main
        let report: [String: Any] = [
            "screenMaximumFPS": screen?.maximumFramesPerSecond ?? 0,
            "backingScaleFactor": screen?.backingScaleFactor ?? 0,
            "windowSize": NSApplication.shared.windows.first.map { "\(Int($0.frame.width))x\(Int($0.frame.height))" } ?? "",
            "phases": stats.map { stat in
                [
                    "phase": stat.phase,
                    "frames": stat.frames,
                    "durationSeconds": (stat.durationSeconds * 100).rounded() / 100,
                    "averageFPS": (stat.averageFPS * 10).rounded() / 10,
                    "p95FrameMs": (stat.p95FrameMilliseconds * 100).rounded() / 100,
                    "p99FrameMs": (stat.p99FrameMilliseconds * 100).rounded() / 100,
                    "maxFrameMs": (stat.maxFrameMilliseconds * 100).rounded() / 100,
                    "slowFramesOver25ms": stat.slowFrames,
                ] as [String: Any]
            },
        ]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: outputURL)
        }
        NSApplication.shared.terminate(nil)
    }

    // MARK: - Debug Screenshot Helpers

    #if DEBUG
    private func runPhase1SnapshotCapture(to directory: URL) async {
        guard let moURL = appState.executableURL else { return }
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .asclepius,
            cameraProgress: 1.0,
            litCount: 4,
            selectedConstellation: ConstellationCatalog.constellations(for: .asclepius).first
        )
        statusViewModel.startWatching(moURL: moURL, intervalSeconds: 1)
        for _ in 0..<40 {
            if let snap = statusViewModel.snapshot, !snap.topProcesses.isEmpty { break }
            try? await Task.sleep(for: .milliseconds(250))
        }
        try? await Task.sleep(for: .milliseconds(350))
        await captureCompositeScene(to: directory.appendingPathComponent("phase1_status.png"), moURL: moURL)
        statusViewModel.stopWatching()
        NSApplication.shared.terminate(nil)
    }

    private func runPhase2SnapshotCapture(to directory: URL) async {
        guard let moURL = appState.executableURL else { return }
        try? await Task.sleep(for: .milliseconds(700))

        cameraController.jumpToDebugState(
            stage: .ground,
            god: nil,
            hovered: .hercules,
            cameraProgress: 0.0,
            litCount: 0,
            selectedConstellation: nil
        )
        try? await Task.sleep(for: .milliseconds(450))
        await captureCompositeScene(to: directory.appendingPathComponent("phase2_ground.png"), moURL: moURL)

        cameraController.jumpToDebugState(
            stage: .ascending,
            god: .hercules,
            hovered: nil,
            cameraProgress: 0.52,
            litCount: 0,
            selectedConstellation: nil
        )
        try? await Task.sleep(for: .milliseconds(450))
        await captureCompositeScene(to: directory.appendingPathComponent("phase2_midflight.png"), moURL: moURL)

        let herculesConstellations = ConstellationCatalog.constellations(for: .hercules)
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .hercules,
            hovered: nil,
            cameraProgress: 1.0,
            litCount: herculesConstellations.count,
            selectedConstellation: herculesConstellations.first
        )
        cleanViewModel.runDryRun(moURL: moURL)
        for _ in 0..<160 {
            if cleanViewModel.hasCompletedScan || cleanViewModel.errorMessage != nil { break }
            try? await Task.sleep(for: .milliseconds(450))
        }
        try? await Task.sleep(for: .milliseconds(450))
        await captureCompositeScene(to: directory.appendingPathComponent("phase2_starfield.png"), moURL: moURL)

        NSApplication.shared.terminate(nil)
    }

    private func runPhase3SnapshotCapture(to directory: URL) async {
        guard let moURL = appState.executableURL else { return }
        try? await Task.sleep(for: .milliseconds(700))

        // 1. Athena Analyze (scan the mole_gui workspace path directly so it completes rapidly).
        let athenaSpecs = ConstellationCatalog.constellations(for: .athena)
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .athena,
            cameraProgress: 1.0,
            litCount: athenaSpecs.count,
            selectedConstellation: athenaSpecs.first
        )
        let workspacePath = "/Users/alioth1225/Documents/College/Programming/Seld_Developed Programme/mole_gui"
        await analyzeViewModel.scan(moURL: moURL, path: workspacePath)
        try? await Task.sleep(for: .milliseconds(400))
        await captureCompositeScene(to: directory.appendingPathComponent("phase3_analyze_athena.png"), moURL: moURL)

        // 2. Hermes Installer Dry-Run.
        let hermesSpecs = ConstellationCatalog.constellations(for: .hermes)
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .hermes,
            cameraProgress: 1.0,
            litCount: hermesSpecs.count,
            selectedConstellation: hermesSpecs.first
        )
        await installerViewModel.runInstallerDryRun(moURL: moURL)
        try? await Task.sleep(for: .milliseconds(400))
        await captureCompositeScene(to: directory.appendingPathComponent("phase3_installer_hermes.png"), moURL: moURL)

        // 3. Hephaestus Optimize Dry-Run.
        let hephaestusSpecs = ConstellationCatalog.constellations(for: .hephaestus)
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .hephaestus,
            cameraProgress: 1.0,
            litCount: hephaestusSpecs.count,
            selectedConstellation: hephaestusSpecs.first
        )
        await optimizeViewModel.runDryRun(moURL: moURL)
        try? await Task.sleep(for: .milliseconds(400))
        await captureCompositeScene(to: directory.appendingPathComponent("phase3_optimize_hephaestus.png"), moURL: moURL)

        // 4. Asclepius History (all Mole history sessions).
        let asclepiusSpecs = ConstellationCatalog.constellations(for: .asclepius)
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .asclepius,
            cameraProgress: 1.0,
            litCount: asclepiusSpecs.count,
            selectedConstellation: asclepiusSpecs.last
        )
        historyViewModel.filterCommand = nil
        await historyViewModel.loadHistory(moURL: moURL)
        try? await Task.sleep(for: .milliseconds(400))
        await captureCompositeScene(to: directory.appendingPathComponent("phase3_history.png"), moURL: moURL)

        NSApplication.shared.terminate(nil)
    }

    /// Captures the Hercules dry-run drawer after a real (read-only) `mo clean --dry-run` scan.
    private func runCleanPreviewSnapshot(to fileURL: URL) async {
        guard let moURL = appState.executableURL else { return }
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .hercules,
            cameraProgress: 1.0,
            litCount: 4,
            selectedConstellation: ConstellationCatalog.constellations(for: .hercules).first { $0.id == "hercules-dry-run" }
        )
        cleanViewModel.runDryRun(moURL: moURL)
        for _ in 0..<480 where !cleanViewModel.hasCompletedScan && cleanViewModel.errorMessage == nil {
            try? await Task.sleep(for: .milliseconds(250))
        }
        try? await Task.sleep(for: .milliseconds(500))
        // Note: the capture helper resizes the window to 1120×760, which can shift the
        // scroll position in the image; the live app keeps the list anchored at the top.
        await captureCompositeScene(to: fileURL, moURL: moURL)
        NSApplication.shared.terminate(nil)
    }

    private func runPhase4SnapshotCapture(to directory: URL) async {
        guard let moURL = appState.executableURL else { return }
        try? await Task.sleep(for: .milliseconds(700))

        // 1. Ground with Athena hovered + ambient sparks/wisps/bubbles/wind streaks.
        cameraController.jumpToDebugState(
            stage: .ground,
            god: nil,
            hovered: .athena,
            cameraProgress: 0.0,
            litCount: 0,
            selectedConstellation: nil
        )
        cameraController.scene?.triggerAmbientEffectsForSnapshot()
        try? await Task.sleep(for: .milliseconds(250))
        await captureCompositeScene(to: directory.appendingPathComponent("phase4_ground.png"), moURL: moURL)

        // 1b. Stacked 3-frame animation time-lapse strip of the Ground god row.
        await captureGroundAnimationStrip(to: directory.appendingPathComponent("phase4_animation_frames.png"))

        // 2. Smooth blue-sky midflight layer.
        cameraController.jumpToDebugState(
            stage: .ascending,
            god: .athena,
            hovered: nil,
            cameraProgress: 0.52,
            litCount: 0,
            selectedConstellation: nil
        )
        try? await Task.sleep(for: .milliseconds(450))
        await captureCompositeScene(to: directory.appendingPathComponent("phase4_midflight.png"), moURL: moURL)

        // 3. Smooth deep night starfield with Athena constellations + FolderCard swatch bar.
        let athenaSpecs = ConstellationCatalog.constellations(for: .athena)
        cameraController.jumpToDebugState(
            stage: .starfield,
            god: .athena,
            hovered: nil,
            cameraProgress: 1.0,
            litCount: athenaSpecs.count,
            selectedConstellation: athenaSpecs.first
        )
        let workspacePath = "/Users/alioth1225/Documents/College/Programming/Seld_Developed Programme/mole_gui"
        await analyzeViewModel.scan(moURL: moURL, path: workspacePath)
        try? await Task.sleep(for: .milliseconds(450))
        await captureCompositeScene(to: directory.appendingPathComponent("phase4_starfield.png"), moURL: moURL)

        NSApplication.shared.terminate(nil)
    }

    private func captureCompositeScene(to outputURL: URL, moURL: URL) async {
        guard let window = NSApplication.shared.windows.first(where: { $0.isVisible })
            ?? NSApplication.shared.windows.first,
              let contentView = window.contentView,
              let skView = cameraController.debugSKView,
              let scene = cameraController.scene else {
            return
        }

        let targetSize = CGSize(width: 1120, height: 760)
        window.setContentSize(targetSize)
        window.layoutIfNeeded()
        scene.updateViewportSize(contentView.bounds.size)
        try? await Task.sleep(for: .milliseconds(160))

        guard let bgImage = scene.renderVisibleViewportCGImage(in: skView) else {
            return
        }

        // Capture the real AppKit view hierarchy (including NSScrollView rows) over transparent backing.
        let prevOpaque = window.isOpaque
        let prevBg = window.backgroundColor
        let prevHidden = skView.isHidden

        skView.isHidden = true
        window.isOpaque = false
        window.backgroundColor = .clear
        contentView.layoutSubtreeIfNeeded()
        window.displayIfNeeded()

        let bounds = contentView.bounds
        let overlayRep = contentView.bitmapImageRepForCachingDisplay(in: bounds)
        if let overlayRep {
            contentView.cacheDisplay(in: bounds, to: overlayRep)
        }

        skView.isHidden = prevHidden
        window.isOpaque = prevOpaque
        window.backgroundColor = prevBg
        window.displayIfNeeded()

        guard let overlayCG = overlayRep?.cgImage else { return }

        let pixelW = overlayCG.width
        let pixelH = overlayCG.height
        guard let ctx = CGContext(
            data: nil,
            width: pixelW,
            height: pixelH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return
        }

        let rect = CGRect(x: 0, y: 0, width: pixelW, height: pixelH)
        ctx.interpolationQuality = .none
        ctx.draw(bgImage, in: rect)
        ctx.interpolationQuality = .high
        ctx.draw(overlayCG, in: rect)

        guard let finalImage = ctx.makeImage() else { return }
        let rep = NSBitmapImageRep(cgImage: finalImage)
        guard let pngData = rep.representation(using: .png, properties: [:]) else { return }
        try? FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? pngData.write(to: outputURL)
    }

    private func captureGroundAnimationStrip(to outputURL: URL) async {
        let targetSize = CGSize(width: 1120, height: 760)
        cameraController.scene?.updateViewportSize(targetSize)
        guard let skView = cameraController.debugSKView,
              let scene = cameraController.scene else {
            return
        }

        var stripSlices: [CGImage] = []
        for idx in 0..<3 {
            if idx > 0 {
                scene.triggerAmbientEffectsForSnapshot()
                try? await Task.sleep(for: .milliseconds(360))
            }
            if let full = scene.renderVisibleViewportCGImage(in: skView) {
                // Crop bottom band containing the 7 gods on the sand horizon (bottom ~220pt in 2x pixels = bottom 440px).
                let cropH = min(full.height, 440)
                let cropY = max(0, full.height - cropH)
                if let slice = full.cropping(to: CGRect(x: 0, y: cropY, width: full.width, height: cropH)) {
                    stripSlices.append(slice)
                }
            }
        }

        guard !stripSlices.isEmpty else { return }
        let sliceW = stripSlices[0].width
        let sliceH = stripSlices[0].height
        let totalH = sliceH * stripSlices.count

        guard let ctx = CGContext(
            data: nil,
            width: sliceW,
            height: totalH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return
        }

        for (index, slice) in stripSlices.enumerated() {
            // Draw frame 0 at top, frame 2 at bottom.
            let y = totalH - (index + 1) * sliceH
            ctx.draw(slice, in: CGRect(x: 0, y: y, width: sliceW, height: sliceH))
        }

        guard let composite = ctx.makeImage() else { return }
        let rep = NSBitmapImageRep(cgImage: composite)
        guard let pngData = rep.representation(using: .png, properties: [:]) else { return }
        try? pngData.write(to: outputURL)
    }
    #endif
}
