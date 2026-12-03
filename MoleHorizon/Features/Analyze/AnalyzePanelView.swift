import AppKit
import SwiftUI

/// Athena disk space analyzer panel powered by `mo analyze --json`.
public struct AnalyzePanelView: View {
    let moURL: URL
    let initialPath: String?
    let allowFolderPicker: Bool
    @Bindable var viewModel: AnalyzeViewModel

    public init(
        moURL: URL,
        initialPath: String?,
        allowFolderPicker: Bool,
        viewModel: AnalyzeViewModel
    ) {
        self.moURL = moURL
        self.initialPath = initialPath
        self.allowFolderPicker = allowFolderPicker
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.report?.path ?? (initialPath ?? String(localized: "Machine Overview")))
                        .font(HorizonTheme.displayTitle(20, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.head)

                    if let report = viewModel.report {
                        Text("\(HorizonByteFormatter.format(report.totalSize)) · \(report.totalFiles) files · \(report.entries.count) entries")
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.goldAccent)
                    }
                }

                Spacer()

                if viewModel.canNavigateUp {
                    HorizonActionButton(String(localized: "Up"), systemImage: "arrow.up", tone: .secondary) {
                        Task {
                            await viewModel.navigateUp(moURL: moURL)
                        }
                    }
                }

                if allowFolderPicker {
                    HorizonActionButton(String(localized: "Choose Folder"), systemImage: "folder", tone: .secondary) {
                        pickFolderAndScan()
                    }
                }

                HorizonActionButton(
                    viewModel.isScanning ? String(localized: "Scanning...") : String(localized: "Analyze"),
                    systemImage: "magnifyingglass",
                    tone: .primary,
                    isDisabled: viewModel.isScanning
                ) {
                    Task {
                        await viewModel.scan(moURL: moURL, path: viewModel.currentPath ?? initialPath)
                    }
                }
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            ScrollView {
                if viewModel.isScanning && viewModel.report == nil {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(String(localized: "Scanning disk usage with `mo analyze --json`..."))
                            .font(HorizonTheme.monoLabel(12))
                            .foregroundStyle(HorizonTheme.textSecondary)
                    }
                    .padding(.vertical, 24)
                } else if let report = viewModel.report {
                    let total = max(UInt64(1), report.totalSize)
                    VStack(spacing: 0) {
                        ForEach(Array(report.entries.enumerated()), id: \.element.id) { idx, entry in
                            let share = Double(entry.size) / Double(total)
                            AnalyzeEntryRow(
                                entry: entry,
                                share: share,
                                showDivider: idx < report.entries.count - 1,
                                onDrillDown: {
                                    guard entry.isDir else { return }
                                    Task {
                                        await viewModel.scan(moURL: moURL, path: entry.path, pushHistory: true)
                                    }
                                },
                                onRevealInFinder: {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
                                }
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
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task(id: initialPath ?? "overview") {
            if viewModel.report == nil || (initialPath != nil && viewModel.currentPath != initialPath) {
                await viewModel.scan(moURL: moURL, path: initialPath)
            }
        }
    }

    private func pickFolderAndScan() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            Task {
                await viewModel.scan(moURL: moURL, path: url.path, pushHistory: true)
            }
        }
    }
}

private struct AnalyzeEntryRow: View {
    let entry: AnalyzeEntry
    let share: Double
    let showDivider: Bool
    let onDrillDown: () -> Void
    let onRevealInFinder: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button(action: onDrillDown) {
                    HStack(spacing: 8) {
                        Image(systemName: entry.isDir ? "folder.fill" : "doc")
                            .font(.system(size: 12))
                            .foregroundStyle(entry.isDir ? HorizonTheme.skyBlue : HorizonTheme.monoMuted)

                        Text(entry.name)
                            .font(HorizonTheme.monoData(12, weight: .semibold))
                            .foregroundStyle(HorizonTheme.textPrimary)
                            .lineLimit(1)
                            .frame(minWidth: 150, alignment: .leading)

                        if entry.cleanable {
                            Text("CLEANABLE")
                                .font(HorizonTheme.monoLabel(9, weight: .bold))
                                .foregroundStyle(HorizonTheme.deepNight)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(HorizonTheme.goldAccent))
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.white.opacity(0.07))
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(entry.cleanable ? HorizonTheme.goldAccent : HorizonTheme.skyBlue)
                                    .frame(width: max(3, geo.size.width * min(1, max(0, share))))
                            }
                        }
                        .frame(height: 6)

                        Text(HorizonByteFormatter.format(entry.size))
                            .font(HorizonTheme.monoData(12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(HorizonTheme.textPrimary)
                            .frame(width: 82, alignment: .trailing)

                        Text(String(format: "%.1f%%", share * 100.0))
                            .font(HorizonTheme.monoLabel(11))
                            .monospacedDigit()
                            .foregroundStyle(HorizonTheme.monoMuted)
                            .frame(width: 48, alignment: .trailing)
                    }
                }
                .buttonStyle(.plain)

                Button(action: onRevealInFinder) {
                    Image(systemName: "arrow.up.forward.square")
                        .font(.system(size: 12))
                        .foregroundStyle(HorizonTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 7)

            if showDivider {
                Rectangle().fill(HorizonTheme.hairline).frame(height: 1)
            }
        }
    }
}
