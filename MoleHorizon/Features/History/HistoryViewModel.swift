import Foundation
import Observation

/// ViewModel loading and filtering Mole CLI operation history via `mo history --json`.
@MainActor
@Observable
public final class HistoryViewModel {
    public private(set) var report: MoleHistoryReport?
    public private(set) var isLoading: Bool = false
    public private(set) var errorMessage: String?
    public var filterCommand: String?

    private let service: MoleService

    public init(service: MoleService = MoleService()) {
        self.service = service
    }

    public var filteredSessions: [HistorySession] {
        let all = report?.sessions ?? []
        guard let filterCommand, !filterCommand.isEmpty else {
            return all
        }
        return all.filter { $0.command.localizedCaseInsensitiveContains(filterCommand) }
    }

    public func loadHistory(moURL: URL, limit: Int = 50) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            report = try await service.fetchHistory(moURL: moURL, limit: limit)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
