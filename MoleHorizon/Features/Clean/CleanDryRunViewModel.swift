import Foundation
import Observation

/// Section grouping for `mo clean --dry-run` preview results.
public struct CleanDryRunSectionGroup: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let items: [CleanDryRunItem]
}

/// ViewModel managing `mo clean --dry-run` streaming preview, item selection, and summary totals.
@MainActor
@Observable
public final class CleanDryRunViewModel {
    public private(set) var items: [CleanDryRunItem] = []
    public private(set) var summary = CleanDryRunSummary()
    public private(set) var isScanning: Bool = false
    public private(set) var progressMessage: String = ""
    public private(set) var errorMessage: String?
    public private(set) var rawLogLines: [String] = []
    public private(set) var hasCompletedScan: Bool = false

    private let service: MoleService
    private var scanTask: Task<Void, Never>?

    public init(service: MoleService = MoleService()) {
        self.service = service
    }

    public var sectionGroups: [CleanDryRunSectionGroup] {
        var order: [String] = []
        var grouped: [String: [CleanDryRunItem]] = [:]
        for item in items {
            if grouped[item.section] == nil {
                order.append(item.section)
            }
            grouped[item.section, default: []].append(item)
        }
        return order.map { CleanDryRunSectionGroup(name: $0, items: grouped[$0] ?? []) }
    }

    public var reclaimableItemsCount: Int {
        items.reduce(into: 0) { count, item in
            if item.kind == .reclaimable { count += 1 }
        }
    }

    public var selectedCount: Int {
        items.reduce(into: 0) { count, item in
            if item.kind == .reclaimable && item.isSelected { count += 1 }
        }
    }

    public var selectedBytes: UInt64 {
        items.reduce(into: UInt64(0)) { total, item in
            if item.kind == .reclaimable && item.isSelected {
                total &+= item.estimatedBytes
            }
        }
    }

    public var selectedBytesFormatted: String {
        HorizonByteFormatter.format(selectedBytes)
    }

    /// Runs `mo clean --dry-run` only. Never invokes destructive cleanup in Phase 1.
    public func runDryRun(moURL: URL) {
        cancel()

        items = []
        summary = CleanDryRunSummary()
        isScanning = true
        progressMessage = String(localized: "Scanning with `mo clean --dry-run`...")
        errorMessage = nil
        rawLogLines = []
        hasCompletedScan = false

        scanTask = Task { [weak self] in
            guard let self else { return }
            let stream = await service.runCleanDryRun(moURL: moURL)
            do {
                for try await event in stream {
                    if Task.isCancelled { break }
                    self.apply(event)
                }
                if !Task.isCancelled {
                    self.hasCompletedScan = true
                    self.progressMessage = ""
                }
            } catch is CancellationError {
                // User cancelled.
            } catch {
                if !Task.isCancelled {
                    self.errorMessage = error.localizedDescription
                }
            }
            self.isScanning = false
            self.scanTask = nil
        }
    }

    public func cancel() {
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
        progressMessage = ""
    }

    /// Discards the preview after a real run changed the disk, so execution requires a fresh dry-run.
    public func invalidatePreview() {
        cancel()
        items = []
        summary = CleanDryRunSummary()
        rawLogLines = []
        hasCompletedScan = false
    }

    public func toggleSelection(for itemID: String) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }),
              items[idx].kind == .reclaimable else {
            return
        }
        items[idx].isSelected.toggle()
    }

    public func selectAllReclaimable(_ selected: Bool) {
        for idx in items.indices where items[idx].kind == .reclaimable {
            items[idx].isSelected = selected
        }
    }

    private func apply(_ event: CleanDryRunEvent) {
        switch event {
        case .sectionStarted(let section):
            progressMessage = section
        case .progress(let text):
            progressMessage = text
        case .item(let item):
            items.append(item)
        case .notice(let note):
            if note.localizedCaseInsensitiveContains("sudo") {
                summary.sudoNotice = note
            } else if note.localizedCaseInsensitiveContains("Whitelist:") {
                summary.whitelistSummary = note
            }
        case .summary(let updatedSummary):
            summary = updatedSummary
        case .rawLine(let line):
            rawLogLines.append(line)
        }
    }
}
