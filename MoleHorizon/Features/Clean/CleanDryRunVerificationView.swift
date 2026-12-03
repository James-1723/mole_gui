import SwiftUI

/// Hercules Phase 1 verification view for `mo clean --dry-run` streaming and selection.
public struct CleanDryRunVerificationView: View {
    let moURL: URL
    @Bindable var viewModel: CleanDryRunViewModel

    @State private var showRawOutput = false

    public init(moURL: URL, viewModel: CleanDryRunViewModel) {
        self.moURL = moURL
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerBanner

            if let error = viewModel.errorMessage {
                errorBanner(error)
            }

            // Everything below the header scrolls together: the drawer has a fixed height,
            // so a pinned summary card would squeeze the item list out of view.
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    summaryCard

                    if viewModel.items.isEmpty && !viewModel.isScanning {
                        emptyStateCard
                    } else {
                        sectionList
                    }

                    if showRawOutput && !viewModel.rawLogLines.isEmpty {
                        rawOutputCard
                    }

                    safetyNoticeFooter
                }
                .padding(.bottom, 8)
            }
            .defaultScrollAnchor(.top)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
    }

    private var headerBanner: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(String(localized: "Hercules · Clean Dry-Run").uppercased())
                    .font(HorizonTheme.monoLabel(11, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(HorizonTheme.goldAccent)

                Text(String(localized: "Clean Preview (Dry-Run)"))
                    .font(HorizonTheme.displayTitle(30, weight: .light))
                    .foregroundStyle(HorizonTheme.textPrimary)

                if viewModel.isScanning && !viewModel.progressMessage.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(viewModel.progressMessage)
                            .font(HorizonTheme.monoLabel(12))
                            .foregroundStyle(HorizonTheme.skyBlue)
                    }
                }
            }

            Spacer()

            HStack(spacing: 10) {
                if !viewModel.rawLogLines.isEmpty {
                    Button {
                        showRawOutput.toggle()
                    } label: {
                        Text(
                            showRawOutput
                                ? String(localized: "Hide Raw Output")
                                : String(localized: "Show Raw Output")
                        )
                        .font(HorizonTheme.monoLabel(11, weight: .semibold))
                        .foregroundStyle(HorizonTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7)
                                .fill(HorizonTheme.cardElevatedBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .stroke(HorizonTheme.cardBorder, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }

                if viewModel.isScanning {
                    Button(String(localized: "Cancel")) {
                        viewModel.cancel()
                    }
                    .buttonStyle(.bordered)
                    .tint(HorizonTheme.alertCoral)
                } else {
                    Button {
                        viewModel.runDryRun(moURL: moURL)
                    } label: {
                        Label(String(localized: "Run Dry-Run Scan"), systemImage: "sparkles")
                            .font(HorizonTheme.monoLabel(12, weight: .semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(HorizonTheme.skyBlue)
                }
            }
        }
    }

    private var summaryCard: some View {
        FolderCardView(tabTitle: String(localized: "Potential Space"), accentColor: HorizonTheme.goldAccent) {
            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.summary.potentialSpaceText ?? viewModel.selectedBytesFormatted)
                        .font(HorizonTheme.displayTitle(30, weight: .regular))
                        .monospacedDigit()
                        .foregroundStyle(HorizonTheme.goldAccent)

                    Text("\(String(localized: "Selected")): \(viewModel.selectedCount)/\(viewModel.reclaimableItemsCount) · \(viewModel.selectedBytesFormatted)")
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.textSecondary)
                }

                Spacer()

                if viewModel.reclaimableItemsCount > 0 {
                    HStack(spacing: 8) {
                        Button {
                            viewModel.selectAllReclaimable(true)
                        } label: {
                            Text(String(localized: "Select All"))
                                .font(HorizonTheme.monoLabel(11, weight: .semibold))
                                .foregroundStyle(HorizonTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(HorizonTheme.cardElevatedBackground)
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                                )
                        }
                        .buttonStyle(.plain)

                        Button {
                            viewModel.selectAllReclaimable(false)
                        } label: {
                            Text(String(localized: "Deselect All"))
                                .font(HorizonTheme.monoLabel(11, weight: .semibold))
                                .foregroundStyle(HorizonTheme.textSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(HorizonTheme.cardBackground)
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let whitelist = viewModel.summary.whitelistSummary {
                TelemetryRowView(
                    value: "WHITELIST",
                    detail: whitelist,
                    trailing: viewModel.summary.freeSpaceText ?? "--",
                    trailingColor: HorizonTheme.textSecondary,
                    showDivider: viewModel.summary.sudoNotice != nil
                )
            }

            if let sudoNotice = viewModel.summary.sudoNotice {
                TelemetryRowView(
                    value: "SUDO HINT",
                    detail: sudoNotice,
                    trailing: "SKIPPED",
                    trailingColor: HorizonTheme.warnAmber,
                    showDivider: false
                )
            }
        }
    }

    private var sectionList: some View {
        VStack(spacing: 14) {
            ForEach(viewModel.sectionGroups) { group in
                FolderCardView(tabTitle: group.name, accentColor: HorizonTheme.skyBlue) {
                    VStack(spacing: 0) {
                        ForEach(Array(group.items.enumerated()), id: \.element.id) { idx, item in
                            CleanItemRowView(
                                item: item,
                                showDivider: idx < group.items.count - 1,
                                onToggle: { viewModel.toggleSelection(for: item.id) }
                            )
                        }
                    }
                }
            }
        }
    }

    private var emptyStateCard: some View {
        FolderCardView(tabTitle: String(localized: "Clean Preview (Dry-Run)"), accentColor: HorizonTheme.skyBlue) {
            Text(String(localized: "No scan run yet. Click \"Run Dry-Run Scan\" to preview reclaimable files safely."))
                .font(HorizonTheme.monoLabel(13))
                .foregroundStyle(HorizonTheme.textSecondary)
                .padding(.vertical, 20)
        }
    }

    private var rawOutputCard: some View {
        FolderCardView(tabTitle: "RAW CLI STREAM", accentColor: HorizonTheme.monoMuted) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(viewModel.rawLogLines.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.textSecondary)
                            .textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 200)
        }
    }

    private var safetyNoticeFooter: some View {
        HStack(spacing: 10) {
            Image(systemName: "shield.lefthalf.filled")
                .foregroundStyle(HorizonTheme.okGreen)
            Text(String(localized: "Preview only — nothing is deleted here. To clean, open CORONA BOREALIS · Execute Cleanup."))
                .font(HorizonTheme.monoLabel(11))
                .foregroundStyle(HorizonTheme.textSecondary)
        }
        .padding(.vertical, 8)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(HorizonTheme.alertCoral)
            Text(message)
                .font(HorizonTheme.monoLabel(12))
                .foregroundStyle(HorizonTheme.textPrimary)
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(HorizonTheme.alertCoral.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(HorizonTheme.alertCoral.opacity(0.45), lineWidth: 1)
                )
        )
    }
}

private struct CleanItemRowView: View {
    let item: CleanDryRunItem
    let showDivider: Bool
    let onToggle: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if item.kind == .reclaimable {
                    Button(action: onToggle) {
                        Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                            .font(.system(size: 15))
                            .foregroundStyle(item.isSelected ? HorizonTheme.skyBlue : HorizonTheme.monoMuted)
                    }
                    .buttonStyle(.plain)
                } else {
                    Image(systemName: item.kind == .skipped ? "lock.circle" : "info.circle")
                        .font(.system(size: 14))
                        .foregroundStyle(HorizonTheme.warnAmber)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(HorizonTheme.monoData(12, weight: .semibold))
                        .foregroundStyle(
                            item.kind == .reclaimable ? HorizonTheme.textPrimary : HorizonTheme.textSecondary
                        )

                    if !item.detail.isEmpty {
                        Text(item.detail)
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }

                Spacer()

                Text(item.sizeText ?? (item.kind == .reclaimable ? "DRY" : "INFO"))
                    .font(HorizonTheme.monoData(12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(
                        item.kind == .reclaimable ? HorizonTheme.goldAccent : HorizonTheme.monoMuted
                    )
            }
            .padding(.vertical, 8)

            if showDivider {
                Rectangle()
                    .fill(HorizonTheme.hairline)
                    .frame(height: 1)
            }
        }
    }
}
