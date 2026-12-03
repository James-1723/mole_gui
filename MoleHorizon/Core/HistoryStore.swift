import Foundation

/// One destructive operation that Mole Horizon executed (or attempted) on the user's behalf.
public struct HorizonExecutionRecord: Codable, Identifiable, Equatable, Sendable {
    public enum Outcome: String, Codable, Sendable {
        case succeeded
        case failed
        case cancelled
        /// The command needs mo's own interactive confirmation and was opened in Terminal.
        case handedOffToTerminal
    }

    public let id: UUID
    /// Mole subcommand, e.g. `clean`, `uninstall`, `optimize`, `purge`, `installer`.
    public let command: String
    /// Full argument list passed to `mo` (without the executable path).
    public let arguments: [String]
    public let startedAt: Date
    public var endedAt: Date
    /// Items the user confirmed in the final confirmation dialog.
    public let confirmedItemCount: Int
    /// Estimated reclaimable bytes shown in the final confirmation dialog.
    public let estimatedBytes: UInt64
    public var outcome: Outcome
    public var exitCode: Int32?
    public let usedAdministratorPrivileges: Bool
    /// Last meaningful summary line printed by `mo` (e.g. "Space freed: 1.2GB").
    public var summaryLine: String?
    public var errorMessage: String?
    /// Absolute path of the full stdout/stderr transcript for this run.
    public let logFilePath: String

    public init(
        id: UUID = UUID(),
        command: String,
        arguments: [String],
        startedAt: Date,
        endedAt: Date,
        confirmedItemCount: Int,
        estimatedBytes: UInt64,
        outcome: Outcome,
        exitCode: Int32?,
        usedAdministratorPrivileges: Bool,
        summaryLine: String?,
        errorMessage: String?,
        logFilePath: String
    ) {
        self.id = id
        self.command = command
        self.arguments = arguments
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.confirmedItemCount = confirmedItemCount
        self.estimatedBytes = estimatedBytes
        self.outcome = outcome
        self.exitCode = exitCode
        self.usedAdministratorPrivileges = usedAdministratorPrivileges
        self.summaryLine = summaryLine
        self.errorMessage = errorMessage
        self.logFilePath = logFilePath
    }
}

/// Persists Mole Horizon's own execution records as JSON under Application Support,
/// independent of Mole's `mo history` log so GUI-initiated runs remain auditable.
public actor HistoryStore {
    public static let maxRecords = 500

    public let recordsFileURL: URL
    public let logsDirectory: URL

    public init(
        directory: URL = HistoryStore.defaultDirectory,
        logsDirectory: URL = HistoryStore.defaultLogsDirectory
    ) {
        self.recordsFileURL = directory.appendingPathComponent("execution-history.json", isDirectory: false)
        self.logsDirectory = logsDirectory
    }

    public static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("MoleHorizon", isDirectory: true)
    }

    public static var defaultLogsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/MoleHorizon", isDirectory: true)
    }

    /// Returns all records, newest first. A missing or unreadable file yields an empty list.
    public func loadRecords() -> [HorizonExecutionRecord] {
        guard let data = try? Data(contentsOf: recordsFileURL) else { return [] }
        let records = (try? Self.makeDecoder().decode([HorizonExecutionRecord].self, from: data)) ?? []
        return records.sorted { $0.startedAt > $1.startedAt }
    }

    /// Inserts or replaces a record (matched by `id`) and trims the store to `maxRecords`.
    public func save(_ record: HorizonExecutionRecord) throws {
        var records = loadRecords()
        if let idx = records.firstIndex(where: { $0.id == record.id }) {
            records[idx] = record
        } else {
            records.insert(record, at: 0)
        }
        records.sort { $0.startedAt > $1.startedAt }
        if records.count > Self.maxRecords {
            records.removeLast(records.count - Self.maxRecords)
        }
        try write(records)
    }

    public func removeAll() throws {
        try write([])
    }

    /// Creates an empty transcript file for a new run and returns its URL.
    public func makeLogFile(command: String, id: UUID, startedAt: Date) throws -> URL {
        try FileManager.default.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let name = "\(formatter.string(from: startedAt))-\(command)-\(id.uuidString.prefix(8)).log"
        let url = logsDirectory.appendingPathComponent(name, isDirectory: false)
        FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        return url
    }

    private func write(_ records: [HorizonExecutionRecord]) throws {
        try FileManager.default.createDirectory(
            at: recordsFileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try Self.makeEncoder().encode(records)
        try data.write(to: recordsFileURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: recordsFileURL.path)
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

/// Helpers for the per-run transcript: Mole Horizon writes `#`-prefixed header/footer
/// lines and `mo` writes its raw stdout/stderr between them.
public enum ExecutionLog {
    public static func appendNote(_ text: String, to url: URL) {
        let stamp = ISO8601DateFormatter().string(from: Date())
        guard let data = "# [\(stamp)] \(text)\n".data(using: .utf8),
              let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    }
}
