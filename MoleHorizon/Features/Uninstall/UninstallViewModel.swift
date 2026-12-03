import Foundation
import Observation

/// ViewModel for Hades (`mo uninstall --list` and `mo uninstall --dry-run`).
@MainActor
@Observable
public final class UninstallViewModel {
    public private(set) var installedApps: [InstalledAppInfo] = []
    public private(set) var isLoadingApps: Bool = false
    public private(set) var isPreviewing: Bool = false
    public private(set) var errorMessage: String?
    public private(set) var plan: UninstallDryRunPlan?

    public var searchQuery: String = ""
    public var selectedAppNames: Set<String> = []
    public var includePersonalData: Bool = false

    private let service: MoleService

    public init(service: MoleService = MoleService()) {
        self.service = service
    }

    public var isBusy: Bool {
        isLoadingApps || isPreviewing
    }

    public var filteredApps: [InstalledAppInfo] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return installedApps }
        return installedApps.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.bundleID.localizedCaseInsensitiveContains(query) ||
            $0.uninstallName.localizedCaseInsensitiveContains(query)
        }
    }

    public var selectedPreviewCount: Int {
        guard let plan else { return 0 }
        return plan.filesToRemove.filter(\.isSelected).count + plan.personalDataKept.filter(\.isSelected).count
    }

    public var selectedPreviewBytesFormatted: String {
        HorizonByteFormatter.format(plan?.totalSelectedBytes ?? 0)
    }

    public func loadInstalledApps(moURL: URL) async {
        guard !isLoadingApps else { return }
        isLoadingApps = true
        errorMessage = nil
        defer { isLoadingApps = false }

        do {
            installedApps = try await service.listInstalledApps(moURL: moURL)
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func toggleAppSelection(_ uninstallName: String) {
        if selectedAppNames.contains(uninstallName) {
            selectedAppNames.remove(uninstallName)
        } else {
            selectedAppNames.insert(uninstallName)
        }
    }

    public func runDryRunPreview(moURL: URL) async {
        let targets = Array(selectedAppNames).sorted()
        guard !targets.isEmpty, !isPreviewing else { return }
        isPreviewing = true
        errorMessage = nil
        defer { isPreviewing = false }

        do {
            plan = try await service.previewUninstall(
                moURL: moURL,
                appNames: targets,
                includePersonalData: includePersonalData
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func togglePlanFileSelection(id: String) {
        guard var current = plan else { return }
        if let idx = current.filesToRemove.firstIndex(where: { $0.id == id }) {
            current.filesToRemove[idx].isSelected.toggle()
        } else if let idx = current.personalDataKept.firstIndex(where: { $0.id == id }) {
            current.personalDataKept[idx].isSelected.toggle()
        }
        plan = current
    }
}
