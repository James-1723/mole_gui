import AppKit
import SwiftUI

/// Operation history from two sources: Mole Horizon's own execution records (HistoryStore)
/// and Mole's `mo history --json` sessions, optionally filtered by the active god's command.
public struct HistoryView: View {
    enum Source: String, CaseIterable, Identifiable {
        case horizon
        case mole

        var id: String { rawValue }
    }

    let moURL: URL
    let defaultCommandFilter: String?
    @Bindable var viewModel: HistoryViewModel
    @Bindable var executionViewModel: ExecutionViewModel

    @State private var showAllCommands = false
    @State private var source: Source = .horizon

    public init(
        moURL: URL,
        defaultCommandFilter: String?,
        viewModel: HistoryViewModel,
        executionViewModel: ExecutionViewModel
    ) {
        self.moURL = moURL
        self.defaultCommandFilter = defaultCommandFilter
        self.viewModel = viewModel
        self.executionViewModel = executionViewModel
    }

    private var activeFilter: String? {
        showAllCommands ? nil : defaultCommandFilter
    }

    private var horizonRecords: [HorizonExecutionRecord] {
        guard let activeFilter else { return executionViewModel.records }
        return executionViewModel.records.filter { $0.command == activeFilter }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Operation History"))
                        .font(HorizonTheme.displayTitle(24, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)

                    if let logPath = subtitlePath, !logPath.isEmpty {
                        Text(logPath)
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }

                Spacer()

                Picker("", selection: $source) {
                    Text(String(localized: "Mole Horizon")).tag(Source.horizon)
                    Text(String(localized: "mo history")).tag(Source.mole)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)

                if defaultCommandFilter != nil {
                    HorizonActionButton(
                        showAllCommands
                            ? String(localized: "Filter: Current")
                            : String(localized: "Show All"),
                        systemImage: "line.3.horizontal.decrease.circle",
                        tone: .secondary
                    ) {
                        showAllCommands.toggle()
                        viewModel.filterCommand = activeFilter
                    }
                }

                HorizonActionButton(
                    String(localized: "Refresh"),
                    systemImage: "arrow.clockwise",
                    tone: .primary,
                    isDisabled: viewModel.isLoading
                ) {
                    Task {
                        await executionViewModel.loadRecords()
                        await viewModel.loadHistory(moURL: moURL)
                    }
                }
            }

            if source == .mole, let error = viewModel.errorMessage {
                Text(error)
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            ScrollView {
                switch source {
                case .horizon:
                    horizonList
                case .mole:
                    moleList
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task(id: defaultCommandFilter ?? "all") {
            viewModel.filterCommand = activeFilter
            await executionViewModel.loadRecords()
            if viewModel.report == nil {
                await viewModel.loadHistory(moURL: moURL)
            }
        }
    }

    private var subtitlePath: String? {
        switch source {
        case .horizon: return HistoryStore.defaultLogsDirectory.path
        case .mole: return viewModel.report?.logs.operations
        }
    }

    @ViewBuilder
    private var horizonList: some View {
        let list = horizonRecords
        if list.isEmpty {
            emptyText(String(localized: "Mole Horizon has not executed any operations yet."))
        } else {
            listContainer {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, record in
                    HStack(spacing: 8) {
                        TelemetryRowView(
                            value: record.command.uppercased(),
                            detail: horizonDetail(record),
                            trailing: record.outcome.localizedLabel,
                            trailingColor: record.outcome.tint,
                            showDivider: idx < list.count - 1
                        )
                        Button {
                            NSWorkspace.shared.open(URL(fileURLWithPath: record.logFilePath))
                        } label: {
                            Image(systemName: "doc.text")
                                .foregroundStyle(HorizonTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .help(String(localized: "Open Log"))
                    }
                }
            }
        }
    }

    private func horizonDetail(_ record: HorizonExecutionRecord) -> String {
        let date = record.startedAt.formatted(date: .abbreviated, time: .shortened)
        let estimate = record.estimatedBytes > 0 ? HorizonByteFormatter.format(record.estimatedBytes) : "—"
        var parts = [date, String(localized: "\(record.confirmedItemCount) items · est. \(estimate)")]
        if record.usedAdministratorPrivileges {
            parts.append(String(localized: "admin"))
        }
        if let summary = record.summaryLine ?? record.errorMessage {
            parts.append(summary)
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var moleList: some View {
        if viewModel.isLoading && viewModel.report == nil {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(String(localized: "Loading history..."))
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.textSecondary)
            }
            .padding(.vertical, 24)
        } else if viewModel.filteredSessions.isEmpty {
            emptyText(String(localized: "No matching Mole history entries found."))
        } else {
            let list = viewModel.filteredSessions
            listContainer {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, session in
                    TelemetryRowView(
                        value: session.command.uppercased(),
                        detail: "\(session.startedAt) · \(session.items) items · rm \(session.actions.removed) / skip \(session.actions.skipped)",
                        trailing: session.size,
                        trailingColor: session.actions.removed > 0 ? HorizonTheme.okGreen : HorizonTheme.goldAccent,
                        showDivider: idx < list.count - 1
                    )
                }
            }
        }
    }

    private func emptyText(_ text: String) -> some View {
        Text(text)
            .font(HorizonTheme.monoLabel(12))
            .foregroundStyle(HorizonTheme.textSecondary)
            .padding(.vertical, 24)
    }

    private func listContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0, content: content)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(HorizonTheme.deepNight.opacity(0.55))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
            )
    }
}
