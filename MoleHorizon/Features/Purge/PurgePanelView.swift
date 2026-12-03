import SwiftUI

/// Kronos dry-run preview panel for `mo purge --dry-run`.
public struct PurgePanelView: View {
    let moURL: URL
    @Bindable var viewModel: PurgeViewModel
    let onOpenScanPaths: () -> Void

    public init(moURL: URL, viewModel: PurgeViewModel, onOpenScanPaths: @escaping () -> Void) {
        self.moURL = moURL
        self.viewModel = viewModel
        self.onOpenScanPaths = onOpenScanPaths
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "Project Artifact Purge Preview"))
                        .font(HorizonTheme.displayTitle(22, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)

                    let pathSummary = viewModel.configuredPaths.isEmpty
                        ? String(localized: "Default workspace paths")
                        : viewModel.configuredPaths.joined(separator: ", ")
                    Text(pathSummary)
                        .font(HorizonTheme.monoLabel(11))
                        .foregroundStyle(HorizonTheme.monoMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                HorizonActionButton(String(localized: "Scan Paths"), systemImage: "folder.badge.gearshape", tone: .secondary, action: onOpenScanPaths)

                HorizonActionButton(
                    viewModel.isScanning ? String(localized: "Scanning...") : String(localized: "Run Purge Dry-Run"),
                    systemImage: "hourglass",
                    tone: .primary,
                    isDisabled: viewModel.isScanning
                ) {
                    Task {
                        await viewModel.runDryRun(moURL: moURL)
                    }
                }
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            ScrollView {
                if viewModel.isScanning && !viewModel.hasCompletedScan {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(String(localized: "Scanning project build artifacts..."))
                            .font(HorizonTheme.monoLabel(12))
                            .foregroundStyle(HorizonTheme.textSecondary)
                    }
                    .padding(.vertical, 24)
                } else if viewModel.items.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(viewModel.statusMessage ?? String(localized: "No old project artifacts to clean."))
                            .font(HorizonTheme.monoData(13, weight: .semibold))
                            .foregroundStyle(HorizonTheme.okGreen)
                        Text(String(localized: "Configure additional project directories under HOROLOGIUM · Scan Paths if needed."))
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(HorizonTheme.deepNight.opacity(0.55))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                    )
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 10) {
                                Button {
                                    viewModel.toggleSelection(id: item.id)
                                } label: {
                                    Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(item.isSelected ? HorizonTheme.goldAccent : HorizonTheme.monoMuted)
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(HorizonTheme.monoData(12, weight: .semibold))
                                        .foregroundStyle(HorizonTheme.textPrimary)
                                    if !item.detail.isEmpty {
                                        Text(item.detail)
                                            .font(HorizonTheme.monoLabel(11))
                                            .foregroundStyle(HorizonTheme.monoMuted)
                                    }
                                }
                                Spacer()
                                Text(item.sizeText ?? "DRY")
                                    .font(HorizonTheme.monoData(12, weight: .semibold))
                                    .foregroundStyle(HorizonTheme.goldAccent)
                            }
                            .padding(.vertical, 7)

                            if idx < viewModel.items.count - 1 {
                                Rectangle().fill(HorizonTheme.hairline).frame(height: 1)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(HorizonTheme.deepNight.opacity(0.55))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                    )
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task {
            viewModel.reloadConfiguredPaths()
            if !viewModel.hasCompletedScan {
                await viewModel.runDryRun(moURL: moURL)
            }
        }
    }
}
