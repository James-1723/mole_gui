import Foundation
import Observation

/// ViewModel for Athena (`mo analyze --json [PATH]`) with directory drill-down navigation.
@MainActor
@Observable
public final class AnalyzeViewModel {
    public private(set) var report: MoleAnalyzeReport?
    public private(set) var isScanning: Bool = false
    public private(set) var errorMessage: String?
    public private(set) var currentPath: String?
    private var pathHistory: [String?] = []

    private let service: MoleService

    public init(service: MoleService = MoleService()) {
        self.service = service
    }

    public var canNavigateUp: Bool {
        !pathHistory.isEmpty
    }

    public func scan(moURL: URL, path: String?, pushHistory: Bool = false) async {
        guard !isScanning else { return }
        if pushHistory {
            pathHistory.append(currentPath)
        }
        isScanning = true
        errorMessage = nil
        currentPath = path
        defer { isScanning = false }

        do {
            let result = try await service.analyzePath(moURL: moURL, path: path)
            report = MoleAnalyzeReport(
                scanStatus: result.scanStatus,
                path: result.path,
                overview: result.overview,
                entries: result.entries.sorted { $0.size > $1.size },
                totalSize: result.totalSize,
                totalFiles: result.totalFiles
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func navigateUp(moURL: URL) async {
        guard let previous = pathHistory.popLast() else { return }
        await scan(moURL: moURL, path: previous, pushHistory: false)
    }
}
