import SwiftUI

/// Interactive Hades panel supporting app discovery (`--list`) and dry-run leftover inspection (`--dry-run`).
public struct UninstallPanelView: View {
    public enum Mode: Equatable {
        case dryRunPreview
        case installedAppsList
    }

    let moURL: URL
    let mode: Mode
    @Bindable var viewModel: UninstallViewModel

    public init(moURL: URL, mode: Mode, viewModel: UninstallViewModel) {
        self.moURL = moURL
        self.mode = mode
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerBar

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            HStack(spacing: 14) {
                appSelectorColumn
                    .frame(maxWidth: mode == .installedAppsList ? .infinity : 340)

                if mode == .dryRunPreview {
                    dryRunPlanColumn
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task {
            if viewModel.installedApps.isEmpty {
                await viewModel.loadInstalledApps(moURL: moURL)
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(
                    mode == .installedAppsList
                    ? String(localized: "Installed Applications")
                    : String(localized: "Uninstall Preview (Dry-Run)")
                )
                .font(HorizonTheme.displayTitle(22, weight: .light))
                .foregroundStyle(HorizonTheme.textPrimary)

                Text("\(viewModel.selectedAppNames.count) selected · \(viewModel.installedApps.count) apps indexed")
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.monoMuted)
            }

            Spacer()

            if mode == .dryRunPreview {
                Button {
                    viewModel.includePersonalData.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.includePersonalData ? "checkmark.square.fill" : "square")
                            .foregroundStyle(viewModel.includePersonalData ? HorizonTheme.goldAccent : HorizonTheme.monoMuted)
                        Text("--with-data")
                            .font(HorizonTheme.monoLabel(11, weight: .semibold))
                            .foregroundStyle(HorizonTheme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(HorizonTheme.cardElevatedBackground)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)

                HorizonActionButton(
                    viewModel.isPreviewing ? String(localized: "Scanning...") : String(localized: "Preview Selected"),
                    systemImage: "sparkles",
                    tone: .primary,
                    isDisabled: viewModel.selectedAppNames.isEmpty || viewModel.isPreviewing
                ) {
                    Task {
                        await viewModel.runDryRunPreview(moURL: moURL)
                    }
                }
            } else {
                HorizonActionButton(
                    String(localized: "Refresh"),
                    systemImage: "arrow.clockwise",
                    tone: .primary,
                    isDisabled: viewModel.isLoadingApps
                ) {
                    Task {
                        await viewModel.loadInstalledApps(moURL: moURL)
                    }
                }
            }
        }
    }

    private var appSelectorColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(String(localized: "Filter apps by name or bundle ID..."), text: $viewModel.searchQuery)
                .textFieldStyle(.plain)
                .font(HorizonTheme.monoLabel(12))
                .foregroundStyle(HorizonTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(HorizonTheme.deepNight.opacity(0.75))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                )

            ScrollView {
                if viewModel.isLoadingApps && viewModel.installedApps.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(String(localized: "Loading installed applications..."))
                            .font(HorizonTheme.monoLabel(12))
                            .foregroundStyle(HorizonTheme.textSecondary)
                    }
                    .padding(.vertical, 20)
                } else {
                    LazyVStack(spacing: 0) {
                        let list = viewModel.filteredApps
                        ForEach(Array(list.enumerated()), id: \.element.id) { idx, app in
                            let isChosen = viewModel.selectedAppNames.contains(app.uninstallName)
                            Button {
                                viewModel.toggleAppSelection(app.uninstallName)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: isChosen ? "checkmark.square.fill" : "square")
                                        .font(.system(size: 13))
                                        .foregroundStyle(isChosen ? HorizonTheme.skyBlue : HorizonTheme.monoMuted)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(app.name)
                                            .font(HorizonTheme.monoData(12, weight: .semibold))
                                            .foregroundStyle(HorizonTheme.textPrimary)
                                        Text(mode == .installedAppsList ? app.path : app.bundleID)
                                            .font(HorizonTheme.monoLabel(10))
                                            .foregroundStyle(HorizonTheme.monoMuted)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 8)
                            }
                            .buttonStyle(.plain)

                            if idx < list.count - 1 {
                                Rectangle().fill(HorizonTheme.hairline).frame(height: 1)
                            }
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(HorizonTheme.deepNight.opacity(0.55))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
            )
        }
    }

    private var dryRunPlanColumn: some View {
        ScrollView {
            if let plan = viewModel.plan {
                VStack(alignment: .leading, spacing: 10) {
                    if let matched = plan.matchedSummary {
                        Text(matched)
                            .font(HorizonTheme.monoLabel(11, weight: .semibold))
                            .foregroundStyle(HorizonTheme.goldAccent)
                    }

                    if !plan.filesToRemove.isEmpty {
                        Text(String(localized: "Files to be removed").uppercased())
                            .font(HorizonTheme.monoLabel(10, weight: .semibold))
                            .foregroundStyle(HorizonTheme.skyBlue)
                        ForEach(plan.filesToRemove) { entry in
                            entryRow(entry)
                        }
                    }

                    if !plan.personalDataKept.isEmpty {
                        Text(String(localized: "Personal data").uppercased())
                            .font(HorizonTheme.monoLabel(10, weight: .semibold))
                            .foregroundStyle(HorizonTheme.warnAmber)
                            .padding(.top, 4)
                        ForEach(plan.personalDataKept) { entry in
                            entryRow(entry)
                        }
                    }
                }
                .padding(10)
            } else {
                Text(String(localized: "Select one or more apps on the left and click \"Preview Selected\" to inspect leftover paths safely."))
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.textSecondary)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(HorizonTheme.deepNight.opacity(0.55))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
        )
    }

    private func entryRow(_ entry: UninstallFileEntry) -> some View {
        Button {
            viewModel.togglePlanFileSelection(id: entry.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: entry.isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 12))
                    .foregroundStyle(entry.isSelected ? HorizonTheme.goldAccent : HorizonTheme.monoMuted)
                Text(entry.path)
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Text(entry.sizeText ?? (entry.isPersonalData ? "DATA" : "APP"))
                    .font(HorizonTheme.monoLabel(11, weight: .semibold))
                    .foregroundStyle(HorizonTheme.goldAccent)
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }
}
