import Foundation
import Observation

/// ViewModel for Hermes (`mo installer --dry-run` and `mo slim --dry-run`).
@MainActor
@Observable
public final class InstallerViewModel {
    public private(set) var installerItems: [InstallerDryRunItem] = []
    public private(set) var slimReport: SlimDryRunReport?
    public private(set) var isScanningInstallers: Bool = false
    public private(set) var isScanningSlim: Bool = false
    public private(set) var errorMessage: String?
    public private(set) var hasCompletedInstallerScan: Bool = false

    private let service: MoleService

    public init(service: MoleService = MoleService()) {
        self.service = service
    }

    public var isBusy: Bool {
        isScanningInstallers || isScanningSlim
    }

    public var selectedCount: Int {
        installerItems.filter(\.isSelected).count
    }

    public var selectedBytes: UInt64 {
        installerItems.filter(\.isSelected).reduce(0) { $0 + $1.estimatedBytes }
    }

    public var selectedBytesFormatted: String {
        HorizonByteFormatter.format(selectedBytes)
    }

    public func runInstallerDryRun(moURL: URL) async {
        guard !isScanningInstallers else { return }
        isScanningInstallers = true
        errorMessage = nil
        defer { isScanningInstallers = false }

        do {
            let result = try await service.previewInstallers(moURL: moURL)
            installerItems = result.items
            hasCompletedInstallerScan = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func runSlimDryRun(moURL: URL) async {
        guard !isScanningSlim else { return }
        isScanningSlim = true
        errorMessage = nil
        defer { isScanningSlim = false }

        do {
            slimReport = try await service.previewSlim(moURL: moURL)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func toggleInstallerSelection(id: String) {
        guard let idx = installerItems.firstIndex(where: { $0.id == id }) else { return }
        installerItems[idx].isSelected.toggle()
    }

    public func selectAllInstallers(_ selected: Bool) {
        for idx in installerItems.indices {
            installerItems[idx].isSelected = selected
        }
    }
}
