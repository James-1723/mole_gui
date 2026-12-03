import SwiftUI

private struct CoreBarItem: Identifiable, Equatable {
    let id: Int
    let usage: Double
}

/// Asclepius Phase 1 verification dashboard powered by live `mo status --watch` telemetry.
public struct StatusVerificationView: View {
    let moURL: URL
    let refreshInterval: Int
    @Bindable var viewModel: StatusViewModel

    public init(moURL: URL, refreshInterval: Int, viewModel: StatusViewModel) {
        self.moURL = moURL
        self.refreshInterval = refreshInterval
        self.viewModel = viewModel
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerBanner

                if let error = viewModel.errorMessage {
                    errorBanner(error)
                }

                if let snapshot = viewModel.snapshot {
                    metricsGrid(for: snapshot)
                    processesCard(for: snapshot)
                } else {
                    waitingCard
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
        }
        .task(id: "\(moURL.path):\(refreshInterval)") {
            viewModel.startWatching(moURL: moURL, intervalSeconds: refreshInterval)
        }
        .onDisappear {
            viewModel.stopWatching()
        }
    }

    private var headerBanner: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(String(localized: "Asclepius · System Health").uppercased())
                    .font(HorizonTheme.monoLabel(11, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(HorizonTheme.goldAccent)

                Text(viewModel.snapshot?.host ?? String(localized: "System Health"))
                    .font(HorizonTheme.displayTitle(30, weight: .light))
                    .foregroundStyle(HorizonTheme.textPrimary)

                if let hw = viewModel.snapshot?.hardware {
                    Text("\(hw.model) · \(hw.cpuModel) · \(hw.totalRAM) · \(hw.osVersion)")
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.textSecondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(viewModel.isStreaming ? HorizonTheme.okGreen : HorizonTheme.warnAmber)
                        .frame(width: 8, height: 8)
                    Text(String(localized: "LIVE"))
                        .font(HorizonTheme.monoLabel(11, weight: .bold))
                        .foregroundStyle(viewModel.isStreaming ? HorizonTheme.okGreen : HorizonTheme.warnAmber)
                    Text("#\(viewModel.sampleCount)")
                        .font(HorizonTheme.monoLabel(11))
                        .foregroundStyle(HorizonTheme.monoMuted)
                        .monospacedDigit()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(HorizonTheme.cardBackground)
                        .overlay(Capsule().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                )

                if let snapshot = viewModel.snapshot {
                    Text("\(String(localized: "Health Score")): \(snapshot.healthScore) · \(snapshot.healthScoreMsg)")
                        .font(HorizonTheme.monoData(12, weight: .semibold))
                        .foregroundStyle(HorizonTheme.okGreen)
                }
            }
        }
    }

    private func metricsGrid(for snapshot: MoleStatusSnapshot) -> some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 16),
                GridItem(.flexible(), spacing: 16),
            ],
            spacing: 16
        ) {
            cpuCard(snapshot.cpu)
            memoryCard(snapshot.memory)
            diskCard(snapshot)
            batteryCard(snapshot)
        }
    }

    private func cpuCard(_ cpu: CPUMetrics) -> some View {
        FolderCardView(tabTitle: String(localized: "CPU"), accentColor: HorizonTheme.skyBlue) {
            HStack(alignment: .firstTextBaseline) {
                Text(String(format: "%.1f%%", cpu.usage))
                    .font(HorizonTheme.displayTitle(32, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(HorizonTheme.textPrimary)
                Spacer()
                Text("\(cpu.pCoreCount)P + \(cpu.eCoreCount)E · \(cpu.coreCount) CORES")
                    .font(HorizonTheme.monoLabel(11))
                    .foregroundStyle(HorizonTheme.monoMuted)
            }

            let coreItems = cpu.perCore.enumerated().map { CoreBarItem(id: $0.offset, usage: $0.element) }
            if !coreItems.isEmpty {
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(coreItems) { item in
                        CoreUsageBar(usage: item.usage)
                    }
                }
                .frame(height: 30)
            }

            TelemetryRowView(
                value: String(format: "%.2f", cpu.load1),
                detail: "LOAD AVG (1m / 5m / 15m)",
                trailing: String(format: "%.2f / %.2f", cpu.load5, cpu.load15),
                trailingColor: HorizonTheme.textSecondary,
                showDivider: false
            )
        }
    }

    private func memoryCard(_ memory: MemoryMetrics) -> some View {
        FolderCardView(tabTitle: String(localized: "Memory"), accentColor: HorizonTheme.goldAccent) {
            HStack(alignment: .firstTextBaseline) {
                Text(HorizonByteFormatter.format(memory.used))
                    .font(HorizonTheme.displayTitle(32, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(HorizonTheme.textPrimary)
                Spacer()
                Text(String(format: "%.1f%%", memory.usedPercent))
                    .font(HorizonTheme.monoData(18, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(memory.usedPercent > 85 ? HorizonTheme.warnAmber : HorizonTheme.okGreen)
            }

            ProgressTrackBar(fraction: memory.usedPercent / 100.0, tint: HorizonTheme.goldAccent)

            VStack(spacing: 0) {
                TelemetryRowView(
                    value: HorizonByteFormatter.format(memory.available),
                    detail: "AVAILABLE / TOTAL \(HorizonByteFormatter.format(memory.total))",
                    trailing: memory.pressure.uppercased(),
                    trailingColor: memory.pressure == "normal" ? HorizonTheme.okGreen : HorizonTheme.warnAmber
                )
                TelemetryRowView(
                    value: HorizonByteFormatter.format(memory.swapUsed),
                    detail: "SWAP USED (CACHED \(HorizonByteFormatter.format(memory.cached)))",
                    trailing: HorizonByteFormatter.format(memory.swapTotal),
                    trailingColor: HorizonTheme.textSecondary,
                    showDivider: false
                )
            }
        }
    }

    private func diskCard(_ snapshot: MoleStatusSnapshot) -> some View {
        FolderCardView(tabTitle: String(localized: "Disk"), accentColor: HorizonTheme.sandHorizon) {
            if let disk = snapshot.primaryDisk {
                let freeBytes = disk.total >= disk.used ? (disk.total - disk.used) : 0
                HStack(alignment: .firstTextBaseline) {
                    Text(HorizonByteFormatter.format(freeBytes))
                        .font(HorizonTheme.displayTitle(32, weight: .regular))
                        .monospacedDigit()
                        .foregroundStyle(HorizonTheme.textPrimary)
                    Spacer()
                    Text(String(format: "%.1f%% USED", disk.usedPercent))
                        .font(HorizonTheme.monoData(13, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(HorizonTheme.sandHorizon)
                }

                ProgressTrackBar(fraction: disk.usedPercent / 100.0, tint: HorizonTheme.sandHorizon)

                VStack(spacing: 0) {
                    TelemetryRowView(
                        value: HorizonByteFormatter.format(disk.used),
                        detail: "\(disk.mount) (\(disk.fstype.uppercased())) · TOTAL \(HorizonByteFormatter.format(disk.total))",
                        trailing: disk.smartStatus.uppercased(),
                        trailingColor: HorizonTheme.okGreen
                    )
                    TelemetryRowView(
                        value: HorizonByteFormatter.format(disk.purgeable ?? 0),
                        detail: "PURGEABLE · TRASH \(HorizonByteFormatter.format(snapshot.trashSize))",
                        trailing: String(format: "R %.1f / W %.1f MB/s", snapshot.diskIO.readRate, snapshot.diskIO.writeRate),
                        trailingColor: HorizonTheme.textSecondary,
                        showDivider: false
                    )
                }
            } else {
                Text("No disk metrics reported")
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.monoMuted)
            }
        }
    }

    private func batteryCard(_ snapshot: MoleStatusSnapshot) -> some View {
        FolderCardView(tabTitle: String(localized: "Battery"), accentColor: HorizonTheme.okGreen) {
            if let battery = snapshot.primaryBattery {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Int(battery.percent.rounded()))%")
                        .font(HorizonTheme.displayTitle(32, weight: .regular))
                        .monospacedDigit()
                        .foregroundStyle(HorizonTheme.textPrimary)
                    Spacer()
                    Text(battery.status.uppercased())
                        .font(HorizonTheme.monoData(13, weight: .semibold))
                        .foregroundStyle(HorizonTheme.okGreen)
                }

                ProgressTrackBar(fraction: battery.percent / 100.0, tint: HorizonTheme.okGreen)

                VStack(spacing: 0) {
                    TelemetryRowView(
                        value: battery.timeLeft.isEmpty ? "--" : battery.timeLeft,
                        detail: "TIME REMAINING · HEALTH \(battery.health.uppercased())",
                        trailing: "\(battery.capacity)%"
                    )
                    TelemetryRowView(
                        value: "\(battery.cycleCount) CYCLES",
                        detail: String(format: "TEMP %.1f°C · POWER %.1fW", snapshot.thermal.batteryTemp, snapshot.thermal.batteryPower),
                        trailing: snapshot.uptime,
                        trailingColor: HorizonTheme.textSecondary,
                        showDivider: false
                    )
                }
            } else {
                Text(String(localized: "AC / Desktop (No Battery)"))
                    .font(HorizonTheme.monoData(14, weight: .semibold))
                    .foregroundStyle(HorizonTheme.textPrimary)

                TelemetryRowView(
                    value: "\(snapshot.procs) PROCS",
                    detail: "UPTIME \(snapshot.uptime)",
                    trailing: snapshot.primaryNetwork?.ip ?? "--",
                    trailingColor: HorizonTheme.textSecondary,
                    showDivider: false
                )
            }
        }
    }

    private func processesCard(for snapshot: MoleStatusSnapshot) -> some View {
        FolderCardView(tabTitle: String(localized: "Top Processes"), accentColor: HorizonTheme.skyBlue) {
            if snapshot.topProcesses.isEmpty {
                Text(String(localized: "Waiting for first telemetry frame..."))
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.monoMuted)
            } else {
                let topFive = Array(snapshot.topProcesses.prefix(5))
                VStack(spacing: 0) {
                    ForEach(Array(topFive.enumerated()), id: \.element.id) { index, proc in
                        TelemetryRowView(
                            value: String(format: "%.1f%% CPU", proc.cpu),
                            detail: "\(proc.name) (PID \(proc.pid)) · \(HorizonByteFormatter.format(proc.memoryBytes))",
                            trailing: String(format: "%.1f%% MEM", proc.memory),
                            trailingColor: proc.cpu > 30 ? HorizonTheme.warnAmber : HorizonTheme.textSecondary,
                            showDivider: index < topFive.count - 1
                        )
                    }
                }
            }
        }
    }

    private var waitingCard: some View {
        FolderCardView(tabTitle: String(localized: "System Health"), accentColor: HorizonTheme.skyBlue) {
            HStack(spacing: 12) {
                ProgressView()
                    .controlSize(.small)
                Text(String(localized: "Waiting for first telemetry frame..."))
                    .font(HorizonTheme.monoLabel(13))
                    .foregroundStyle(HorizonTheme.textSecondary)
            }
            .padding(.vertical, 24)
        }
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

private struct CoreUsageBar: View {
    let usage: Double

    var body: some View {
        let clamped = min(max(usage / 100.0, 0.06), 1.0)
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(0.08))
                RoundedRectangle(cornerRadius: 2)
                    .fill(usage > 75 ? HorizonTheme.warnAmber : HorizonTheme.skyBlue)
                    .frame(height: geo.size.height * clamped)
            }
        }
    }
}

private struct ProgressTrackBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.white.opacity(0.08))
                RoundedRectangle(cornerRadius: 3)
                    .fill(tint)
                    .frame(width: geo.size.width * clamped)
            }
        }
        .frame(height: 6)
    }
}
