import Foundation
import Observation

/// ViewModel managing the live `mo status --watch` NDJSON telemetry stream.
@MainActor
@Observable
public final class StatusViewModel {
    public private(set) var snapshot: MoleStatusSnapshot?
    public private(set) var isStreaming: Bool = false
    public private(set) var lastUpdated: Date?
    public private(set) var errorMessage: String?
    public private(set) var sampleCount: Int = 0
    public private(set) var cpuHistory: [Double] = []

    private let service: MoleService
    private var streamTask: Task<Void, Never>?
    private var activeURL: URL?
    private var activeInterval: Int?

    public init(service: MoleService = MoleService()) {
        self.service = service
    }

    public func startWatching(moURL: URL, intervalSeconds: Int) {
        let normalizedInterval = max(1, intervalSeconds)
        if activeURL == moURL, activeInterval == normalizedInterval, streamTask != nil {
            return
        }

        stopWatching()
        activeURL = moURL
        activeInterval = normalizedInterval
        isStreaming = true
        errorMessage = nil

        streamTask = Task { [weak self] in
            guard let self else { return }
            let stream = await service.streamStatus(moURL: moURL, intervalSeconds: normalizedInterval)
            do {
                for try await nextSnapshot in stream {
                    if Task.isCancelled { break }
                    self.snapshot = nextSnapshot
                    self.lastUpdated = Date()
                    self.sampleCount += 1
                    self.errorMessage = nil
                    self.appendCPUHistory(nextSnapshot.cpu.usage)
                }
            } catch is CancellationError {
                // Expected on view teardown or interval change.
            } catch {
                if !Task.isCancelled {
                    self.errorMessage = error.localizedDescription
                }
            }
            self.isStreaming = false
            self.streamTask = nil
        }
    }

    public func stopWatching() {
        streamTask?.cancel()
        streamTask = nil
        activeURL = nil
        activeInterval = nil
        isStreaming = false
    }

    /// Seeds preview data in SwiftUI Previews without spawning a CLI process.
    public func loadPreviewSnapshot(_ previewSnapshot: MoleStatusSnapshot) {
        snapshot = previewSnapshot
        lastUpdated = Date()
        sampleCount = 1
        cpuHistory = [8.4, 9.2, 11.1, 10.3, previewSnapshot.cpu.usage]
        isStreaming = true
    }

    private func appendCPUHistory(_ usage: Double) {
        var next = cpuHistory
        next.append(usage)
        if next.count > 30 {
            next.removeFirst(next.count - 30)
        }
        cpuHistory = next
    }
}
