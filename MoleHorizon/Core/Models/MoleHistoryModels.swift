import Foundation

/// Report returned by `mo history --json --limit N`.
public struct MoleHistoryReport: Codable, Equatable, Sendable {
    public let logs: HistoryLogPaths
    public let limit: Int
    public let sessions: [HistorySession]
    public let deletions: [HistoryDeletionEntry]

    public init(
        logs: HistoryLogPaths = .empty,
        limit: Int = 50,
        sessions: [HistorySession] = [],
        deletions: [HistoryDeletionEntry] = []
    ) {
        self.logs = logs
        self.limit = limit
        self.sessions = sessions
        self.deletions = deletions
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        logs = try container.decodeIfPresent(HistoryLogPaths.self, forKey: .logs) ?? .empty
        limit = try container.decodeIfPresent(Int.self, forKey: .limit) ?? 50
        sessions = try container.decodeIfPresent([HistorySession].self, forKey: .sessions) ?? []
        deletions = try container.decodeIfPresent([HistoryDeletionEntry].self, forKey: .deletions) ?? []
    }
}

public struct HistoryLogPaths: Codable, Equatable, Sendable {
    public let operations: String
    public let deletions: String

    public static let empty = HistoryLogPaths(operations: "", deletions: "")

    public init(operations: String, deletions: String) {
        self.operations = operations
        self.deletions = deletions
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        operations = try container.decodeIfPresent(String.self, forKey: .operations) ?? ""
        deletions = try container.decodeIfPresent(String.self, forKey: .deletions) ?? ""
    }
}

public struct HistorySession: Codable, Equatable, Sendable, Identifiable {
    public var id: String {
        runID.isEmpty ? "\(command)-\(startedAt)" : runID
    }

    public let command: String
    public let runID: String
    public let attribution: String
    public let startedAt: String
    public let endedAt: String
    public let items: Int
    public let size: String
    public let operationCount: Int
    public let failedTasks: Int
    public let actions: HistoryActionCounts

    enum CodingKeys: String, CodingKey {
        case command
        case runID = "run_id"
        case attribution
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case items
        case size
        case operationCount = "operation_count"
        case failedTasks = "failed_tasks"
        case actions
    }

    public init(
        command: String,
        runID: String,
        attribution: String = "run",
        startedAt: String,
        endedAt: String,
        items: Int,
        size: String,
        operationCount: Int,
        failedTasks: Int,
        actions: HistoryActionCounts
    ) {
        self.command = command
        self.runID = runID
        self.attribution = attribution
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.items = items
        self.size = size
        self.operationCount = operationCount
        self.failedTasks = failedTasks
        self.actions = actions
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        command = try container.decodeIfPresent(String.self, forKey: .command) ?? "unknown"
        runID = try container.decodeIfPresent(String.self, forKey: .runID) ?? ""
        attribution = try container.decodeIfPresent(String.self, forKey: .attribution) ?? ""
        startedAt = try container.decodeIfPresent(String.self, forKey: .startedAt) ?? ""
        endedAt = try container.decodeIfPresent(String.self, forKey: .endedAt) ?? ""
        items = try container.decodeIfPresent(Int.self, forKey: .items) ?? 0
        size = try container.decodeIfPresent(String.self, forKey: .size) ?? "0B"
        operationCount = try container.decodeIfPresent(Int.self, forKey: .operationCount) ?? 0
        failedTasks = try container.decodeIfPresent(Int.self, forKey: .failedTasks) ?? 0
        actions = try container.decodeIfPresent(HistoryActionCounts.self, forKey: .actions) ?? .empty
    }
}

public struct HistoryActionCounts: Codable, Equatable, Sendable {
    public let removed: Int
    public let trashed: Int
    public let skipped: Int
    public let failed: Int
    public let rebuilt: Int
    public let other: Int

    public static let empty = HistoryActionCounts(
        removed: 0,
        trashed: 0,
        skipped: 0,
        failed: 0,
        rebuilt: 0,
        other: 0
    )

    public init(removed: Int, trashed: Int, skipped: Int, failed: Int, rebuilt: Int, other: Int) {
        self.removed = removed
        self.trashed = trashed
        self.skipped = skipped
        self.failed = failed
        self.rebuilt = rebuilt
        self.other = other
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        removed = try container.decodeIfPresent(Int.self, forKey: .removed) ?? 0
        trashed = try container.decodeIfPresent(Int.self, forKey: .trashed) ?? 0
        skipped = try container.decodeIfPresent(Int.self, forKey: .skipped) ?? 0
        failed = try container.decodeIfPresent(Int.self, forKey: .failed) ?? 0
        rebuilt = try container.decodeIfPresent(Int.self, forKey: .rebuilt) ?? 0
        other = try container.decodeIfPresent(Int.self, forKey: .other) ?? 0
    }
}

public struct HistoryDeletionEntry: Codable, Equatable, Sendable, Identifiable {
    public var id: String { "\(timestamp)-\(path)-\(status)" }

    public let timestamp: String
    public let command: String
    public let path: String
    public let size: String
    public let status: String

    public init(timestamp: String, command: String, path: String, size: String, status: String) {
        self.timestamp = timestamp
        self.command = command
        self.path = path
        self.size = size
        self.status = status
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        timestamp = try container.decodeIfPresent(String.self, forKey: .timestamp) ?? ""
        command = try container.decodeIfPresent(String.self, forKey: .command) ?? ""
        path = try container.decodeIfPresent(String.self, forKey: .path) ?? ""
        size = try container.decodeIfPresent(String.self, forKey: .size) ?? ""
        status = try container.decodeIfPresent(String.self, forKey: .status) ?? ""
    }
}
