import SwiftUI

/// Hermes `CYGNUS` panel for `mo installer --dry-run` (.dmg / .pkg / .iso / .xip / .zip).
public struct InstallerPanelView: View {
    let moURL: URL
    @Bindable var viewModel: InstallerViewModel

    public init(moURL: URL, viewModel: InstallerViewModel) {
        self.moURL = moURL
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "Installer Files Preview"))
                        .font(HorizonTheme.displayTitle(22, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)

                    Text("\(String(localized: "Selected")): \(viewModel.selectedCount)/\(viewModel.installerItems.count) · \(viewModel.selectedBytesFormatted)")
                        .font(HorizonTheme.monoLabel(11, weight: .semibold))
                        .foregroundStyle(HorizonTheme.goldAccent)
                }

                Spacer()

                if !viewModel.installerItems.isEmpty {
                    HorizonActionButton(String(localized: "Select All"), tone: .secondary) {
                        viewModel.selectAllInstallers(true)
                    }
                    HorizonActionButton(String(localized: "Deselect All"), tone: .secondary) {
                        viewModel.selectAllInstallers(false)
                    }
                }

                HorizonActionButton(
                    viewModel.isScanningInstallers ? String(localized: "Scanning...") : String(localized: "Scan Installers"),
                    systemImage: "shippingbox",
                    tone: .primary,
                    isDisabled: viewModel.isScanningInstallers
                ) {
                    Task {
                        await viewModel.runInstallerDryRun(moURL: moURL)
                    }
                }
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            ScrollView {
                if viewModel.isScanningInstallers && !viewModel.hasCompletedInstallerScan {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(String(localized: "Scanning Downloads & common folders for installers..."))
                            .font(HorizonTheme.monoLabel(12))
                            .foregroundStyle(HorizonTheme.textSecondary)
                    }
                    .padding(.vertical, 24)
                } else if viewModel.installerItems.isEmpty {
                    Text(String(localized: "No leftover installer packages found."))
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.okGreen)
                        .padding(.vertical, 24)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.installerItems.enumerated()), id: \.element.id) { idx, item in
                            Button {
                                viewModel.toggleInstallerSelection(id: item.id)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(item.isSelected ? HorizonTheme.skyBlue : HorizonTheme.monoMuted)
                                    Text(item.filename)
                                        .font(HorizonTheme.monoData(12, weight: .semibold))
                                        .foregroundStyle(HorizonTheme.textPrimary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Text(item.sourceFolder)
                                        .font(HorizonTheme.monoLabel(11))
                                        .foregroundStyle(HorizonTheme.monoMuted)
                                    Text(item.sizeText)
                                        .font(HorizonTheme.monoData(12, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(HorizonTheme.goldAccent)
                                        .frame(width: 78, alignment: .trailing)
                                }
                                .padding(.vertical, 7)
                            }
                            .buttonStyle(.plain)

                            if idx < viewModel.installerItems.count - 1 {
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
            if !viewModel.hasCompletedInstallerScan {
                await viewModel.runInstallerDryRun(moURL: moURL)
            }
        }
    }
}

/// Hermes `DELPHINUS` panel for `mo slim --dry-run`.
public struct SlimPreviewPanelView: View {
    let moURL: URL
    @Bindable var viewModel: InstallerViewModel

    public init(moURL: URL, viewModel: InstallerViewModel) {
        self.moURL = moURL
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "Slim Universal Apps"))
                        .font(HorizonTheme.displayTitle(22, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)
                    if let summary = viewModel.slimReport?.summaryMessage {
                        Text(summary)
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.goldAccent)
                    }
                }
                Spacer()
                HorizonActionButton(
                    viewModel.isScanningSlim ? String(localized: "Scanning...") : String(localized: "Scan Universal Apps"),
                    systemImage: "cpu",
                    tone: .primary,
                    isDisabled: viewModel.isScanningSlim
                ) {
                    Task {
                        await viewModel.runSlimDryRun(moURL: moURL)
                    }
                }
            }

            ScrollView {
                if viewModel.isScanningSlim && viewModel.slimReport == nil {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(String(localized: "Checking applications for Intel x86_64 slices..."))
                            .font(HorizonTheme.monoLabel(12))
                            .foregroundStyle(HorizonTheme.textSecondary)
                    }
                    .padding(.vertical, 24)
                } else if let report = viewModel.slimReport, !report.candidates.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(report.candidates.enumerated()), id: \.element.id) { idx, item in
                            TelemetryRowView(
                                value: item.appName,
                                detail: "UNIVERSAL x86_64 SLICE",
                                trailing: item.sizeText,
                                trailingColor: HorizonTheme.goldAccent,
                                showDivider: idx < report.candidates.count - 1
                            )
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(HorizonTheme.deepNight.opacity(0.55))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                    )
                } else {
                    Text(viewModel.slimReport?.summaryMessage ?? String(localized: "No apps with Intel code to remove."))
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.okGreen)
                        .padding(.vertical, 24)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task {
            if viewModel.slimReport == nil {
                await viewModel.runSlimDryRun(moURL: moURL)
            }
        }
    }
}
