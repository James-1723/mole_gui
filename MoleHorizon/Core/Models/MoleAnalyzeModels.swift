import Foundation

/// Disk analysis tree report emitted by `mo analyze --json [PATH]`.
public struct MoleAnalyzeReport: Codable, Equatable, Sendable {
    public let scanStatus: String
    public let path: String
    public let overview: Bool
    public let entries: [AnalyzeEntry]
    public let totalSize: UInt64
    public let totalFiles: Int

    enum CodingKeys: String, CodingKey {
        case scanStatus = "scan_status"
        case path
        case overview
        case entries
        case totalSize = "total_size"
        case totalFiles = "total_files"
    }

    public init(
        scanStatus: String,
        path: String,
        overview: Bool,
        entries: [AnalyzeEntry],
        totalSize: UInt64,
        totalFiles: Int
    ) {
        self.scanStatus = scanStatus
        self.path = path
        self.overview = overview
        self.entries = entries
        self.totalSize = totalSize
        self.totalFiles = totalFiles
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        scanStatus = try container.decodeIfPresent(String.self, forKey: .scanStatus) ?? "complete"
        path = try container.decodeIfPresent(String.self, forKey: .path) ?? "/"
        overview = try container.decodeIfPresent(Bool.self, forKey: .overview) ?? false
        entries = try container.decodeIfPresent([AnalyzeEntry].self, forKey: .entries) ?? []
        totalSize = try container.decodeIfPresent(UInt64.self, forKey: .totalSize) ?? 0
        totalFiles = try container.decodeIfPresent(Int.self, forKey: .totalFiles) ?? 0
    }
}

public struct AnalyzeEntry: Codable, Equatable, Sendable, Identifiable {
    public var id: String { path.isEmpty ? name : path }

    public let scanStatus: String
    public let name: String
    public let path: String
    public let size: UInt64
    public let isDir: Bool
    public let cleanable: Bool
    public let lastAccess: String?

    enum CodingKeys: String, CodingKey {
        case scanStatus = "scan_status"
        case name
        case path
        case size
        case isDir = "is_dir"
        case cleanable
        case lastAccess = "last_access"
    }

    public init(
        scanStatus: String = "complete",
        name: String,
        path: String,
        size: UInt64,
        isDir: Bool,
        cleanable: Bool = false,
        lastAccess: String? = nil
    ) {
        self.scanStatus = scanStatus
        self.name = name
        self.path = path
        self.size = size
        self.isDir = isDir
        self.cleanable = cleanable
        self.lastAccess = lastAccess
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        scanStatus = try container.decodeIfPresent(String.self, forKey: .scanStatus) ?? "complete"
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        path = try container.decodeIfPresent(String.self, forKey: .path) ?? ""
        size = try container.decodeIfPresent(UInt64.self, forKey: .size) ?? 0
        isDir = try container.decodeIfPresent(Bool.self, forKey: .isDir) ?? false
        cleanable = try container.decodeIfPresent(Bool.self, forKey: .cleanable) ?? false
        lastAccess = try container.decodeIfPresent(String.self, forKey: .lastAccess)
    }
}
