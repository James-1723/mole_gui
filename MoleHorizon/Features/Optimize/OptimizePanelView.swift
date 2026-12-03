import SwiftUI

/// Hephaestus dry-run preview panel for `mo optimize --dry-run`.
public struct OptimizePanelView: View {
    let moURL: URL
    @Bindable var viewModel: OptimizeViewModel

    public init(moURL: URL, viewModel: OptimizeViewModel) {
        self.moURL = moURL
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "System Optimization Preview"))
                        .font(HorizonTheme.displayTitle(22, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)

                    if let sys = viewModel.report?.systemInfo {
                        Text(sys)
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                    }
                }

                Spacer()

                HorizonActionButton(
                    viewModel.isScanning ? String(localized: "Scanning...") : String(localized: "Run Optimize Dry-Run"),
                    systemImage: "hammer",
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

            if let report = viewModel.report {
                HStack(spacing: 12) {
                    if let diag = report.diagnosisNote {
                        Label(diag, systemImage: "checkmark.seal.fill")
                            .font(HorizonTheme.monoLabel(11, weight: .semibold))
                            .foregroundStyle(HorizonTheme.okGreen)
                    }
                    Spacer()
                    if let summary = report.wouldApplySummary {
                        Text(summary)
                            .font(HorizonTheme.monoLabel(11, weight: .semibold))
                            .foregroundStyle(HorizonTheme.goldAccent)
                    }
                    if let counts = report.countsSummary {
                        Text(counts)
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                    }
                }

                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(viewModel.sectionGroups) { group in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(group.name.uppercased())
                                    .font(HorizonTheme.monoLabel(10, weight: .semibold))
                                    .tracking(1.2)
                                    .foregroundStyle(HorizonTheme.skyBlue)

                                ForEach(group.items) { item in
                                    Button {
                                        viewModel.toggleSelection(id: item.id)
                                    } label: {
                                        HStack(spacing: 8) {
                                            if item.status == .actionable {
                                                Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                                    .foregroundStyle(item.isSelected ? HorizonTheme.goldAccent : HorizonTheme.monoMuted)
                                            } else {
                                                Image(systemName: "minus.circle")
                                                    .foregroundStyle(HorizonTheme.monoMuted)
                                            }
                                            Text(item.title)
                                                .font(HorizonTheme.monoLabel(12))
                                                .foregroundStyle(
                                                    item.status == .actionable ? HorizonTheme.textPrimary : HorizonTheme.textSecondary
                                                )
                                            Spacer()
                                            Text(item.status == .actionable ? "READY" : "OK / SKIP")
                                                .font(HorizonTheme.monoLabel(10, weight: .semibold))
                                                .foregroundStyle(
                                                    item.status == .actionable ? HorizonTheme.goldAccent : HorizonTheme.monoMuted
                                                )
                                        }
                                        .padding(.vertical, 3)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(HorizonTheme.deepNight.opacity(0.55))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                            )
                        }
                    }
                }
            } else {
                Spacer()
                Text(String(localized: "Click \"Run Optimize Dry-Run\" to inspect macOS caches, network stack, and maintenance status."))
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.textSecondary)
                Spacer()
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task {
            if viewModel.report == nil {
                await viewModel.runDryRun(moURL: moURL)
            }
        }
    }
}
