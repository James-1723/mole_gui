import Foundation
import Observation

/// ViewModel for Kronos (`mo purge --dry-run` and `purge_paths` inspection).
@MainActor
@Observable
public final class PurgeViewModel {
    public private(set) var items: [PurgeDryRunItem] = []
    public private(set) var statusMessage: String?
    public private(set) var configuredPaths: [String] = []
    public private(set) var isScanning: Bool = false
    public private(set) var errorMessage: String?
    public private(set) var hasCompletedScan: Bool = false

    private let service: MoleService
    private let configStore: MoleConfigStore

    public init(
        service: MoleService = MoleService(),
        configStore: MoleConfigStore = MoleConfigStore()
    ) {
        self.service = service
        self.configStore = configStore
    }

    public var selectedCount: Int {
        items.filter(\.isSelected).count
    }

    public var selectedBytes: UInt64 {
        items.filter(\.isSelected).reduce(0) { $0 + $1.estimatedBytes }
    }

    public var selectedBytesFormatted: String {
        HorizonByteFormatter.format(selectedBytes)
    }

    public func reloadConfiguredPaths() {
        configuredPaths = (try? configStore.loadEntries(kind: .purgePaths)) ?? []
    }

    public func runDryRun(moURL: URL) async {
        guard !isScanning else { return }
        isScanning = true
        errorMessage = nil
        reloadConfiguredPaths()
        defer { isScanning = false }

        do {
            let result = try await service.previewPurge(moURL: moURL)
            items = result.items
            statusMessage = result.statusMessage
            hasCompletedScan = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Discards the preview after a real run, so execution requires a fresh dry-run.
    public func invalidatePreview() {
        items = []
        statusMessage = nil
        hasCompletedScan = false
    }

    public func toggleSelection(id: String) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].isSelected.toggle()
    }
}
