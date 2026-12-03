import Foundation

// MARK: - Uninstall (`mo uninstall`)

public struct InstalledAppInfo: Codable, Equatable, Sendable, Identifiable {
    public var id: String {
        if !path.isEmpty { return path }
        return "\(bundleID)-\(uninstallName)"
    }

    public let name: String
    public let bundleID: String
    public let source: String
    public let uninstallName: String
    public let path: String
    public let size: String

    enum CodingKeys: String, CodingKey {
        case name
        case bundleID = "bundle_id"
        case source
        case uninstallName = "uninstall_name"
        case path
        case size
    }

    public init(
        name: String,
        bundleID: String,
        source: String = "App",
        uninstallName: String,
        path: String,
        size: String = "--"
    ) {
        self.name = name
        self.bundleID = bundleID
        self.source = source
        self.uninstallName = uninstallName
        self.path = path
        self.size = size
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        bundleID = try container.decodeIfPresent(String.self, forKey: .bundleID) ?? ""
        source = try container.decodeIfPresent(String.self, forKey: .source) ?? "App"
        uninstallName = try container.decodeIfPresent(String.self, forKey: .uninstallName) ?? name
        path = try container.decodeIfPresent(String.self, forKey: .path) ?? ""
        size = try container.decodeIfPresent(String.self, forKey: .size) ?? "--"
    }
}

public struct UninstallFileEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let path: String
    public let sizeText: String?
    public let estimatedBytes: UInt64
    public let isPersonalData: Bool
    public var isSelected: Bool

    public init(
        id: String,
        path: String,
        sizeText: String?,
        estimatedBytes: UInt64,
        isPersonalData: Bool,
        isSelected: Bool
    ) {
        self.id = id
        self.path = path
        self.sizeText = sizeText
        self.estimatedBytes = estimatedBytes
        self.isPersonalData = isPersonalData
        self.isSelected = isSelected
    }
}

public struct UninstallDryRunPlan: Equatable, Sendable {
    public var appNames: [String]
    public var matchedSummary: String?
    public var filesToRemove: [UninstallFileEntry]
    public var personalDataKept: [UninstallFileEntry]
    public var rawLines: [String]

    public init(
        appNames: [String] = [],
        matchedSummary: String? = nil,
        filesToRemove: [UninstallFileEntry] = [],
        personalDataKept: [UninstallFileEntry] = [],
        rawLines: [String] = []
    ) {
        self.appNames = appNames
        self.matchedSummary = matchedSummary
        self.filesToRemove = filesToRemove
        self.personalDataKept = personalDataKept
        self.rawLines = rawLines
    }

    public var totalSelectedBytes: UInt64 {
        let appBytes = filesToRemove.filter(\.isSelected).reduce(0) { $0 + $1.estimatedBytes }
        let dataBytes = personalDataKept.filter(\.isSelected).reduce(0) { $0 + $1.estimatedBytes }
        return appBytes + dataBytes
    }
}

public enum UninstallDryRunParser {
    public static func parse(output: String, appNames: [String]) -> UninstallDryRunPlan {
        enum Section { case none, filesToRemove, personalData }
        var section: Section = .none
        var plan = UninstallDryRunPlan(appNames: appNames)
        var seenIDs: [String: Int] = [:]

        for rawSegment in output.components(separatedBy: CharacterSet.newlines.union(CharacterSet(charactersIn: "\r"))) {
            let clean = CleanDryRunParser.stripANSI(rawSegment).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            if clean.hasPrefix("⠋") || clean.hasPrefix("⠙") || clean.hasPrefix("⠹") ||
                clean.hasPrefix("⠸") || clean.hasPrefix("⠼") || clean.hasPrefix("⠴") ||
                clean.hasPrefix("⠦") || clean.hasPrefix("⠧") || clean.hasPrefix("⠇") ||
                clean.hasPrefix("⠏") || clean.hasPrefix("⠖") || clean.hasPrefix("⠲") {
                continue
            }

            plan.rawLines.append(clean)

            if clean.hasPrefix("1.") || clean.hasPrefix("2.") || clean.hasPrefix("3.") {
                if plan.matchedSummary == nil {
                    plan.matchedSummary = clean
                } else {
                    plan.matchedSummary? += " | " + clean
                }
                continue
            }

            if clean.localizedCaseInsensitiveContains("Files to be removed") {
                section = .filesToRemove
                continue
            }
            if clean.localizedCaseInsensitiveContains("Personal data") {
                section = .personalData
                continue
            }

            if clean.hasPrefix("✓ ") || clean.hasPrefix("⊙ ") {
                let isPersonal = clean.hasPrefix("⊙ ") || section == .personalData
                let body = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                let parts = body.components(separatedBy: " · ")
                let path = parts.first?.trimmingCharacters(in: .whitespaces) ?? body
                let sizeText = parts.count > 1 ? CleanDryRunParser.extractSizeText(from: parts[1]) : CleanDryRunParser.extractSizeText(from: body)
                let bytes = sizeText.map { CleanDryRunParser.parseBytes(from: $0) } ?? 0

                let occ = seenIDs[path, default: 0]
                seenIDs[path] = occ + 1
                let entry = UninstallFileEntry(
                    id: "\(isPersonal ? "personal" : "app")::\(path)#\(occ)",
                    path: path,
                    sizeText: sizeText,
                    estimatedBytes: bytes,
                    isPersonalData: isPersonal,
                    isSelected: !isPersonal
                )
                if isPersonal {
                    plan.personalDataKept.append(entry)
                } else {
                    plan.filesToRemove.append(entry)
                }
            }
        }
        return plan
    }
}

// MARK: - Optimize (`mo optimize --dry-run`)

public struct OptimizeDryRunItem: Identifiable, Equatable, Sendable {
    public enum Status: String, Equatable, Sendable {
        case actionable
        case skippedOrUnavailable
    }

    public let id: String
    public let section: String
    public let title: String
    public let status: Status
    public var isSelected: Bool

    public init(id: String, section: String, title: String, status: Status, isSelected: Bool) {
        self.id = id
        self.section = section
        self.title = title
        self.status = status
        self.isSelected = isSelected
    }
}

public struct OptimizeDryRunReport: Equatable, Sendable {
    public var systemInfo: String?
    public var diagnosisNote: String?
    public var wouldApplySummary: String?
    public var countsSummary: String?
    public var items: [OptimizeDryRunItem]
    public var rawLines: [String]

    public init(
        systemInfo: String? = nil,
        diagnosisNote: String? = nil,
        wouldApplySummary: String? = nil,
        countsSummary: String? = nil,
        items: [OptimizeDryRunItem] = [],
        rawLines: [String] = []
    ) {
        self.systemInfo = systemInfo
        self.diagnosisNote = diagnosisNote
        self.wouldApplySummary = wouldApplySummary
        self.countsSummary = countsSummary
        self.items = items
        self.rawLines = rawLines
    }
}

public enum OptimizeDryRunParser {
    public static func parse(output: String) -> OptimizeDryRunReport {
        var report = OptimizeDryRunReport()
        var currentSection = "System"
        var occCounts: [String: Int] = [:]

        for rawSegment in output.components(separatedBy: CharacterSet.newlines.union(CharacterSet(charactersIn: "\r"))) {
            let clean = CleanDryRunParser.stripANSI(rawSegment).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            if clean.allSatisfy({ $0 == "=" || $0 == "-" }) { continue }
            if let first = clean.first, "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏⠖⠲".contains(first) { continue }

            report.rawLines.append(clean)

            if clean.hasPrefix("⚙ ") {
                report.systemInfo = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if clean.hasPrefix("✓ ") {
                report.diagnosisNote = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if clean.hasPrefix("➤ ") {
                currentSection = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else if clean.hasPrefix("○ ") {
                let body = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if body.localizedCaseInsensitiveContains("DRY RUN MODE") { continue }
                let isSkipped = body.localizedCaseInsensitiveContains("skipped") ||
                    body.localizedCaseInsensitiveContains("already optimal") ||
                    body.localizedCaseInsensitiveContains("already clean") ||
                    body.localizedCaseInsensitiveContains("already healthy") ||
                    body.localizedCaseInsensitiveContains("all healthy") ||
                    body.localizedCaseInsensitiveContains("files valid") ||
                    body.localizedCaseInsensitiveContains("no databases found") ||
                    body.localizedCaseInsensitiveContains("no login items") ||
                    body.localizedCaseInsensitiveContains("no legacy")
                let key = "\(currentSection)::\(body)"
                let occ = occCounts[key, default: 0]
                occCounts[key] = occ + 1
                report.items.append(
                    OptimizeDryRunItem(
                        id: "\(key)#\(occ)",
                        section: currentSection,
                        title: body,
                        status: isSkipped ? .skippedOrUnavailable : .actionable,
                        isSelected: !isSkipped
                    )
                )
            } else if clean.hasPrefix("- ") {
                let body = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                let key = "\(currentSection)::\(body)"
                let occ = occCounts[key, default: 0]
                occCounts[key] = occ + 1
                report.items.append(
                    OptimizeDryRunItem(
                        id: "\(key)#\(occ)",
                        section: currentSection,
                        title: body,
                        status: .skippedOrUnavailable,
                        isSelected: false
                    )
                )
            } else if clean.localizedCaseInsensitiveContains("Would apply") {
                report.wouldApplySummary = clean
            } else if clean.localizedCaseInsensitiveContains("unchanged") && clean.contains("|") {
                report.countsSummary = clean
            }
        }
        return report
    }
}

// MARK: - Installer (`mo installer --dry-run`)

public struct InstallerDryRunItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let filename: String
    public let sizeText: String
    public let estimatedBytes: UInt64
    public let sourceFolder: String
    public var isSelected: Bool

    public init(
        id: String,
        filename: String,
        sizeText: String,
        estimatedBytes: UInt64,
        sourceFolder: String,
        isSelected: Bool = true
    ) {
        self.id = id
        self.filename = filename
        self.sizeText = sizeText
        self.estimatedBytes = estimatedBytes
        self.sourceFolder = sourceFolder
        self.isSelected = isSelected
    }
}

public enum InstallerDryRunParser {
    public static func parse(output: String) -> (items: [InstallerDryRunItem], rawLines: [String]) {
        var items: [InstallerDryRunItem] = []
        var rawLines: [String] = []
        var occCounts: [String: Int] = [:]

        for rawSegment in output.components(separatedBy: CharacterSet.newlines.union(CharacterSet(charactersIn: "\r"))) {
            let clean = CleanDryRunParser.stripANSI(rawSegment).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            if let first = clean.first, "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏⠖⠲".contains(first) { continue }
            if clean.hasPrefix("↑↓") || clean.hasPrefix("Select Installers") { continue }

            rawLines.append(clean)

            var candidate = clean
            if candidate.hasPrefix("➤ ○ ") {
                candidate = String(candidate.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            } else if candidate.hasPrefix("○ ") {
                candidate = String(candidate.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            } else {
                continue
            }

            if candidate.localizedCaseInsensitiveContains("DRY RUN MODE") { continue }
            guard candidate.contains("|") else { continue }

            let parts = candidate.components(separatedBy: "|")
            let leftPart = parts[0].trimmingCharacters(in: .whitespaces)
            let sourceFolder = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : "Downloads"

            let sizeText = CleanDryRunParser.extractSizeText(from: leftPart) ?? "--"
            let bytes = CleanDryRunParser.parseBytes(from: leftPart)
            let filename: String
            if let sizeRange = leftPart.range(of: sizeText) {
                filename = String(leftPart[..<sizeRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            } else {
                filename = leftPart
            }

            guard !filename.isEmpty else { continue }
            let key = "\(sourceFolder)::\(filename)"
            let occ = occCounts[key, default: 0]
            occCounts[key] = occ + 1

            items.append(
                InstallerDryRunItem(
                    id: "\(key)#\(occ)",
                    filename: filename,
                    sizeText: sizeText,
                    estimatedBytes: bytes,
                    sourceFolder: sourceFolder,
                    isSelected: true
                )
            )
        }

        return (items, rawLines)
    }
}

// MARK: - Purge (`mo purge --dry-run`)

public struct PurgeDryRunItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let sizeText: String?
    public let estimatedBytes: UInt64
    public var isSelected: Bool

    public init(
        id: String,
        title: String,
        detail: String,
        sizeText: String?,
        estimatedBytes: UInt64,
        isSelected: Bool = true
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.sizeText = sizeText
        self.estimatedBytes = estimatedBytes
        self.isSelected = isSelected
    }
}

public enum PurgeDryRunParser {
    public static func parse(output: String) -> (items: [PurgeDryRunItem], statusMessage: String?, rawLines: [String]) {
        var items: [PurgeDryRunItem] = []
        var statusMessage: String?
        var rawLines: [String] = []
        var occCounts: [String: Int] = [:]

        for rawSegment in output.components(separatedBy: CharacterSet.newlines.union(CharacterSet(charactersIn: "\r"))) {
            let clean = CleanDryRunParser.stripANSI(rawSegment).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            if let first = clean.first, "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏⠖⠲".contains(first) { continue }

            rawLines.append(clean)

            if clean.hasPrefix("✓ ") {
                statusMessage = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                continue
            }

            if clean.hasPrefix("○ ") || clean.hasPrefix("➤ ○ ") {
                let body = clean
                    .replacingOccurrences(of: "➤ ○ ", with: "")
                    .replacingOccurrences(of: "○ ", with: "")
                    .trimmingCharacters(in: .whitespaces)
                if body.localizedCaseInsensitiveContains("DRY RUN MODE") { continue }

                let parts = body.components(separatedBy: "|")
                let left = parts.first?.trimmingCharacters(in: .whitespaces) ?? body
                let detail = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
                let sizeText = CleanDryRunParser.extractSizeText(from: body)
                let bytes = CleanDryRunParser.parseBytes(from: body)

                let title: String
                if let sizeText, let range = left.range(of: sizeText) {
                    title = String(left[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                } else {
                    title = left
                }

                let occ = occCounts[title, default: 0]
                occCounts[title] = occ + 1
                items.append(
                    PurgeDryRunItem(
                        id: "\(title)#\(occ)",
                        title: title.isEmpty ? left : title,
                        detail: detail,
                        sizeText: sizeText,
                        estimatedBytes: bytes,
                        isSelected: true
                    )
                )
            }
        }

        return (items, statusMessage, rawLines)
    }
}

// MARK: - Slim (`mo slim --dry-run`)

public struct SlimAppCandidate: Identifiable, Equatable, Sendable {
    public let id: String
    public let appName: String
    public let sizeText: String
    public let estimatedBytes: UInt64
    public var isSelected: Bool

    public init(id: String, appName: String, sizeText: String, estimatedBytes: UInt64, isSelected: Bool = true) {
        self.id = id
        self.appName = appName
        self.sizeText = sizeText
        self.estimatedBytes = estimatedBytes
        self.isSelected = isSelected
    }
}

public struct SlimDryRunReport: Equatable, Sendable {
    public var candidates: [SlimAppCandidate]
    public var summaryMessage: String?
    public var rawLines: [String]

    public init(candidates: [SlimAppCandidate] = [], summaryMessage: String? = nil, rawLines: [String] = []) {
        self.candidates = candidates
        self.summaryMessage = summaryMessage
        self.rawLines = rawLines
    }
}

public enum SlimDryRunParser {
    public static func parse(output: String) -> SlimDryRunReport {
        var report = SlimDryRunReport()
        var occCounts: [String: Int] = [:]

        for rawSegment in output.components(separatedBy: CharacterSet.newlines.union(CharacterSet(charactersIn: "\r"))) {
            let clean = CleanDryRunParser.stripANSI(rawSegment).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            if let first = clean.first, "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏⠖⠲".contains(first) { continue }
            if clean.localizedCaseInsensitiveContains("DRY RUN MODE") { continue }

            report.rawLines.append(clean)

            if clean.hasPrefix("✓ ") {
                report.summaryMessage = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                continue
            }
            if clean.localizedCaseInsensitiveContains("of Intel code") {
                report.summaryMessage = clean
                continue
            }

            if let sizeText = CleanDryRunParser.extractSizeText(from: clean),
               let range = clean.range(of: sizeText) {
                let appName = String(clean[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                guard !appName.isEmpty else { continue }
                let bytes = CleanDryRunParser.parseBytes(from: sizeText)
                let occ = occCounts[appName, default: 0]
                occCounts[appName] = occ + 1
                report.candidates.append(
                    SlimAppCandidate(
                        id: "\(appName)#\(occ)",
                        appName: appName,
                        sizeText: sizeText,
                        estimatedBytes: bytes,
                        isSelected: true
                    )
                )
            }
        }
        return report
    }
}
