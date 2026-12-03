import Foundation
import Observation

public struct OptimizeSectionGroup: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let items: [OptimizeDryRunItem]
}

/// ViewModel for Hephaestus (`mo optimize --dry-run`).
@MainActor
@Observable
public final class OptimizeViewModel {
    public private(set) var report: OptimizeDryRunReport?
    public private(set) var isScanning: Bool = false
    public private(set) var errorMessage: String?

    private let service: MoleService

    public init(service: MoleService = MoleService()) {
        self.service = service
    }

    public var actionableSelectedCount: Int {
        report?.items.filter { $0.status == .actionable && $0.isSelected }.count ?? 0
    }

    public var sectionGroups: [OptimizeSectionGroup] {
        guard let items = report?.items else { return [] }
        var order: [String] = []
        var map: [String: [OptimizeDryRunItem]] = [:]
        for item in items {
            if map[item.section] == nil {
                order.append(item.section)
            }
            map[item.section, default: []].append(item)
        }
        return order.map { OptimizeSectionGroup(name: $0, items: map[$0] ?? []) }
    }

    public func runDryRun(moURL: URL) async {
        guard !isScanning else { return }
        isScanning = true
        errorMessage = nil
        defer { isScanning = false }

        do {
            report = try await service.previewOptimize(moURL: moURL)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Discards the preview after a real run, so execution requires a fresh dry-run.
    public func invalidatePreview() {
        report = nil
    }

    public func toggleSelection(id: String) {
        guard var current = report,
              let idx = current.items.firstIndex(where: { $0.id == id }),
              current.items[idx].status == .actionable else {
            return
        }
        current.items[idx].isSelected.toggle()
        report = current
    }
}
