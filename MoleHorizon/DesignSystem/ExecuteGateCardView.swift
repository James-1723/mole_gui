import AppKit
import SwiftUI

/// Execution gate for destructive "Execute" constellations: shows readiness from the latest
/// dry-run preview, opens the final confirmation dialog, streams live output while `mo` runs,
/// and summarises the most recent result with a link to its log.
public struct ExecuteGateCardView: View {
    let title: String
    let operation: DestructiveExecutionPlan.Operation
    let selectedItemsCount: Int
    let estimatedSpaceText: String
    let readiness: ExecutionReadiness
    @Bindable var executionViewModel: ExecutionViewModel
    let onJumpToPreview: () -> Void

    public init(
        title: String,
        operation: DestructiveExecutionPlan.Operation,
        selectedItemsCount: Int,
        estimatedSpaceText: String,
        readiness: ExecutionReadiness,
        executionViewModel: ExecutionViewModel,
        onJumpToPreview: @escaping () -> Void
    ) {
        self.title = title
        self.operation = operation
        self.selectedItemsCount = selectedItemsCount
        self.estimatedSpaceText = estimatedSpaceText
        self.readiness = readiness
        self.executionViewModel = executionViewModel
        self.onJumpToPreview = onJumpToPreview
    }

    private var isRunningHere: Bool { executionViewModel.isRunning(operation) }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header

                FolderCardView(tabTitle: String(localized: "Execution Readiness"), accentColor: HorizonTheme.goldAccent) {
                    VStack(spacing: 0) {
                        TelemetryRowView(
                            value: String(localized: "\(selectedItemsCount) ITEMS"),
                            detail: readiness.plan?.commandLine ?? (readiness.blockingReason ?? ""),
                            trailing: estimatedSpaceText,
                            trailingColor: HorizonTheme.goldAccent
                        )
                        safetyRow
                    }
                }

                if isRunningHere {
                    liveOutput
                } else if let record = executionViewModel.latestRecord(for: operation) {
                    lastResult(record)
                }

                if let error = executionViewModel.lastErrorMessage, !executionViewModel.isRunning {
                    Text(error)
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.alertCoral)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(HorizonTheme.displayTitle(24, weight: .light))
                    .foregroundStyle(HorizonTheme.textPrimary)
                Text(readiness.plan?.commandLine ?? "mo \(operation.rawValue)")
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.goldAccent)
            }

            Spacer()

            HorizonActionButton(
                String(localized: "Open Dry-Run Preview"),
                systemImage: "sparkles",
                tone: .secondary,
                isDisabled: executionViewModel.isRunning,
                action: onJumpToPreview
            )

            if isRunningHere {
                HorizonActionButton(
                    String(localized: "Cancel"),
                    systemImage: "stop.circle",
                    tone: .secondary
                ) {
                    executionViewModel.cancelRun()
                }
            } else {
                HorizonActionButton(
                    readiness.plan?.mode == .terminalHandoff
                        ? String(localized: "Review & Continue…")
                        : String(localized: "Review & Execute…"),
                    systemImage: "exclamationmark.shield",
                    tone: .danger,
                    isDisabled: readiness.plan == nil || executionViewModel.isRunning
                ) {
                    if let plan = readiness.plan {
                        executionViewModel.requestConfirmation(plan)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var safetyRow: some View {
        switch readiness {
        case .ready(let plan):
            TelemetryRowView(
                value: String(localized: "SAFETY GATE"),
                detail: plan.mode == .terminalHandoff
                    ? String(localized: "Final confirmation here, then mo confirms again in Terminal.")
                    : String(localized: "Final confirmation dialog required before mo runs."),
                trailing: String(localized: "READY"),
                trailingColor: HorizonTheme.okGreen,
                showDivider: false
            )
        case .blocked(let reason):
            VStack(alignment: .leading, spacing: 6) {
                TelemetryRowView(
                    value: String(localized: "SAFETY GATE"),
                    detail: String(localized: "Execution is blocked until the preview is ready."),
                    trailing: String(localized: "BLOCKED"),
                    trailingColor: HorizonTheme.warnAmber,
                    showDivider: false
                )
                Text(reason)
                    .font(HorizonTheme.monoLabel(11, weight: .regular))
                    .foregroundStyle(HorizonTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)
            }
        }
    }

    private var liveOutput: some View {
        FolderCardView(tabTitle: String(localized: "Live Output"), accentColor: HorizonTheme.skyBlue) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(executionViewModel.activeRun?.usesAdministrator == true
                         ? String(localized: "Running with administrator access…")
                         : String(localized: "Running…"))
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.textSecondary)
                }
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(executionViewModel.outputLines.enumerated()), id: \.offset) { index, line in
                                Text(line)
                                    .font(HorizonTheme.monoLabel(11, weight: .regular))
                                    .foregroundStyle(HorizonTheme.monoMuted)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id(index)
                            }
                        }
                    }
                    .frame(height: 140)
                    .onChange(of: executionViewModel.outputLines.count) { _, count in
                        proxy.scrollTo(count - 1, anchor: .bottom)
                    }
                }
            }
            .padding(.vertical, 8)
        }
    }

    private func lastResult(_ record: HorizonExecutionRecord) -> some View {
        FolderCardView(tabTitle: String(localized: "Last Run"), accentColor: record.outcome.tint) {
            VStack(spacing: 0) {
                TelemetryRowView(
                    value: record.outcome.localizedLabel,
                    detail: record.summaryLine ?? record.errorMessage ?? "",
                    trailing: record.endedAt.formatted(date: .abbreviated, time: .shortened),
                    trailingColor: record.outcome.tint,
                    showDivider: false
                )
                HStack(spacing: 8) {
                    Spacer()
                    HorizonActionButton(String(localized: "Open Log"), systemImage: "doc.text", tone: .secondary) {
                        NSWorkspace.shared.open(URL(fileURLWithPath: record.logFilePath))
                    }
                    HorizonActionButton(String(localized: "Show in Finder"), systemImage: "folder", tone: .secondary) {
                        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: record.logFilePath)])
                    }
                }
                .padding(.bottom, 8)
            }
        }
    }
}

extension HorizonExecutionRecord.Outcome {
    var localizedLabel: String {
        switch self {
        case .succeeded: return String(localized: "SUCCEEDED")
        case .failed: return String(localized: "FAILED")
        case .cancelled: return String(localized: "CANCELLED")
        case .handedOffToTerminal: return String(localized: "IN TERMINAL")
        }
    }

    var tint: Color {
        switch self {
        case .succeeded: return HorizonTheme.okGreen
        case .failed: return HorizonTheme.alertCoral
        case .cancelled: return HorizonTheme.warnAmber
        case .handedOffToTerminal: return HorizonTheme.skyBlue
        }
    }
}
