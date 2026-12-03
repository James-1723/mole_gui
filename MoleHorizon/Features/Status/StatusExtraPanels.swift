import AppKit
import SwiftUI

/// Single on-demand snapshot panel for Asclepius `SERPENS` (`mo status --json`).
public struct StatusSnapshotPanelView: View {
    let moURL: URL
    private let service = MoleService()

    @State private var snapshot: MoleStatusSnapshot?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var copied = false

    public init(moURL: URL) {
        self.moURL = moURL
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "Single Snapshot"))
                        .font(HorizonTheme.displayTitle(22, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)
                    if let snapshot {
                        Text("\(snapshot.host) · \(snapshot.collectedAt)")
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                    }
                }
                Spacer()

                if let snapshot {
                    HorizonActionButton(
                        copied ? String(localized: "Copied!") : String(localized: "Copy Summary"),
                        systemImage: "doc.on.doc",
                        tone: .secondary
                    ) {
                        let summary = "\(snapshot.host) | Health \(snapshot.healthScore) | CPU \(String(format: "%.1f%%", snapshot.cpu.usage)) | Mem \(String(format: "%.1f%%", snapshot.memory.usedPercent))"
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(summary, forType: .string)
                        copied = true
                    }
                }

                HorizonActionButton(
                    isLoading ? String(localized: "Capturing...") : String(localized: "Capture Snapshot"),
                    systemImage: "camera.aperture",
                    tone: .primary,
                    isDisabled: isLoading
                ) {
                    Task { await capture() }
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            if let snapshot {
                VStack(spacing: 0) {
                    TelemetryRowView(
                        value: "\(snapshot.healthScore)/100",
                        detail: "HEALTH SCORE · \(snapshot.healthScoreMsg)",
                        trailing: "UP \(snapshot.uptime)",
                        trailingColor: HorizonTheme.okGreen
                    )
                    TelemetryRowView(
                        value: String(format: "%.1f%% CPU", snapshot.cpu.usage),
                        detail: "\(snapshot.hardware.cpuModel) · LOAD \(String(format: "%.2f", snapshot.cpu.load1))",
                        trailing: "\(snapshot.procs) PROCS",
                        trailingColor: HorizonTheme.skyBlue
                    )
                    TelemetryRowView(
                        value: HorizonByteFormatter.format(snapshot.memory.used),
                        detail: "MEMORY USED / \(HorizonByteFormatter.format(snapshot.memory.total))",
                        trailing: String(format: "%.1f%%", snapshot.memory.usedPercent),
                        trailingColor: HorizonTheme.goldAccent,
                        showDivider: false
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(HorizonTheme.deepNight.opacity(0.55))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
                )
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task {
            if snapshot == nil {
                await capture()
            }
        }
    }

    private func capture() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        copied = false
        defer { isLoading = false }
        do {
            snapshot = try await service.fetchStatusSnapshot(moURL: moURL)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Focused process monitor panel for Asclepius `AQUILA` (`mo status --proc-cpu-alerts`).
public struct ProcessWatchPanelView: View {
    let moURL: URL
    let refreshInterval: Int
    @Bindable var viewModel: StatusViewModel

    public init(moURL: URL, refreshInterval: Int, viewModel: StatusViewModel) {
        self.moURL = moURL
        self.refreshInterval = refreshInterval
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "Process Watch"))
                        .font(HorizonTheme.displayTitle(22, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)
                    if let snap = viewModel.snapshot {
                        Text("\(snap.procs) active processes · Pressure: \(snap.memory.pressure.uppercased())")
                            .font(HorizonTheme.monoLabel(11))
                            .foregroundStyle(HorizonTheme.monoMuted)
                    }
                }
                Spacer()
                Text(String(localized: "LIVE"))
                    .font(HorizonTheme.monoLabel(11, weight: .bold))
                    .foregroundStyle(HorizonTheme.okGreen)
            }

            ScrollView {
                if let snap = viewModel.snapshot, !snap.topProcesses.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(snap.topProcesses.enumerated()), id: \.element.id) { idx, proc in
                            TelemetryRowView(
                                value: String(format: "%.1f%% CPU", proc.cpu),
                                detail: "\(proc.name) (PID \(proc.pid)) · \(HorizonByteFormatter.format(proc.memoryBytes))",
                                trailing: String(format: "%.1f%% MEM", proc.memory),
                                trailingColor: proc.cpu > 50 ? HorizonTheme.warnAmber : HorizonTheme.textPrimary,
                                showDivider: idx < snap.topProcesses.count - 1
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
                    Text(String(localized: "Waiting for first telemetry frame..."))
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.textSecondary)
                        .padding(.vertical, 20)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .task(id: "\(moURL.path):\(refreshInterval)") {
            viewModel.startWatching(moURL: moURL, intervalSeconds: refreshInterval)
        }
    }
}
