import Foundation

/// Records real SpriteKit frame intervals (one sample per `SKScene.update`) for named phases,
/// used to verify the Horizon scene sustains 60 fps. Enabled only via `--fps-probe <output.json>`.
@MainActor
public final class FrameRateProbe {
    public struct PhaseStats: Codable, Equatable, Sendable {
        public let phase: String
        public let frames: Int
        public let durationSeconds: Double
        public let averageFPS: Double
        public let p95FrameMilliseconds: Double
        public let p99FrameMilliseconds: Double
        public let maxFrameMilliseconds: Double
        /// Frames that took longer than 1.5× the 60 fps budget (25 ms), i.e. visibly dropped.
        public let slowFrames: Int
    }

    private var currentPhase: String?
    private var lastTimestamp: TimeInterval?
    private var intervals: [String: [Double]] = [:]
    private var order: [String] = []

    public init() {}

    public func begin(_ phase: String) {
        currentPhase = phase
        lastTimestamp = nil
        if intervals[phase] == nil {
            intervals[phase] = []
            order.append(phase)
        }
    }

    public func end() {
        currentPhase = nil
        lastTimestamp = nil
    }

    public func recordFrame(at timestamp: TimeInterval) {
        guard let currentPhase else { return }
        if let lastTimestamp {
            intervals[currentPhase, default: []].append(timestamp - lastTimestamp)
        }
        lastTimestamp = timestamp
    }

    public func stats() -> [PhaseStats] {
        order.compactMap { phase in
            Self.stats(phase: phase, intervals: intervals[phase] ?? [])
        }
    }

    nonisolated static func stats(phase: String, intervals: [Double]) -> PhaseStats? {
        guard !intervals.isEmpty else { return nil }
        let sorted = intervals.sorted()
        let duration = intervals.reduce(0, +)
        func percentile(_ p: Double) -> Double {
            let index = min(sorted.count - 1, Int((Double(sorted.count - 1) * p).rounded()))
            return sorted[index] * 1000
        }
        return PhaseStats(
            phase: phase,
            frames: intervals.count,
            durationSeconds: duration,
            averageFPS: duration > 0 ? Double(intervals.count) / duration : 0,
            p95FrameMilliseconds: percentile(0.95),
            p99FrameMilliseconds: percentile(0.99),
            maxFrameMilliseconds: (sorted.last ?? 0) * 1000,
            slowFrames: intervals.filter { $0 > 0.025 }.count
        )
    }
}
