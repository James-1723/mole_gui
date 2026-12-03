import Foundation

/// Reads and writes Mole CLI plain-text configuration files under `~/.config/mole/`
/// so Horizon GUI edits stay synchronized with `mo` CLI flags (`--whitelist`, `--paths`).
public struct MoleConfigStore: Sendable {
    public enum ConfigKind: String, CaseIterable, Identifiable, Sendable {
        case cleanWhitelist
        case optimizeWhitelist
        case purgePaths

        public var id: String { rawValue }

        public var fileName: String {
            switch self {
            case .cleanWhitelist: return "whitelist"
            case .optimizeWhitelist: return "whitelist_optimize"
            case .purgePaths: return "purge_paths"
            }
        }

        public var headerComment: String {
            switch self {
            case .cleanWhitelist:
                return "# Mole Clean Whitelist - Protected cache & path patterns\n# Managed by Mole Horizon & mo clean --whitelist"
            case .optimizeWhitelist:
                return "# Mole Optimize Whitelist - Protected system optimization items\n# Managed by Mole Horizon & mo optimize --whitelist"
            case .purgePaths:
                return "# Mole Purge Paths - Custom project scan directories\n# Managed by Mole Horizon & mo purge --paths"
            }
        }
    }

    public let baseDirectory: URL

    public init(baseDirectory: URL = MoleConfigStore.defaultDirectory) {
        self.baseDirectory = baseDirectory
    }

    public static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("mole", isDirectory: true)
    }

    public func fileURL(for kind: ConfigKind) -> URL {
        baseDirectory.appendingPathComponent(kind.fileName, isDirectory: false)
    }

    public func loadEntries(kind: ConfigKind) throws -> [String] {
        let url = fileURL(for: kind)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return []
        }
        let raw = try String(contentsOf: url, encoding: .utf8)
        var seen = Set<String>()
        var result: [String] = []
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }
            if seen.insert(trimmed).inserted {
                result.append(trimmed)
            }
        }
        return result
    }

    public func saveEntries(_ entries: [String], kind: ConfigKind) throws {
        try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)

        var seen = Set<String>()
        var normalized: [String] = []
        for entry in entries {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }
            if seen.insert(trimmed).inserted {
                normalized.append(trimmed)
            }
        }

        let body = normalized.isEmpty ? "" : normalized.joined(separator: "\n") + "\n"
        let content = kind.headerComment + "\n\n" + body
        let url = fileURL(for: kind)
        try content.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
