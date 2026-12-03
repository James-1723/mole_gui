import Foundation

/// A single parsed candidate or informational row emitted by `mo clean --dry-run`.
public struct CleanDryRunItem: Identifiable, Equatable, Sendable {
    public enum Kind: String, Equatable, Sendable {
        case reclaimable
        case skipped
        case largeFileInfo
    }

    public let id: String
    public let section: String
    public let title: String
    public let detail: String
    public let sizeText: String?
    public let estimatedBytes: UInt64
    public let itemCount: Int?
    public let kind: Kind
    public var isSelected: Bool

    public init(
        id: String,
        section: String,
        title: String,
        detail: String,
        sizeText: String?,
        estimatedBytes: UInt64,
        itemCount: Int?,
        kind: Kind,
        isSelected: Bool
    ) {
        self.id = id
        self.section = section
        self.title = title
        self.detail = detail
        self.sizeText = sizeText
        self.estimatedBytes = estimatedBytes
        self.itemCount = itemCount
        self.kind = kind
        self.isSelected = isSelected
    }
}

/// Summary metadata parsed from the header and footer of `mo clean --dry-run`.
public struct CleanDryRunSummary: Equatable, Sendable {
    public var potentialSpaceText: String?
    public var totalItemsCount: Int?
    public var detailedListPath: String?
    public var freeSpaceText: String?
    public var whitelistSummary: String?
    public var sudoNotice: String?

    public init(
        potentialSpaceText: String? = nil,
        totalItemsCount: Int? = nil,
        detailedListPath: String? = nil,
        freeSpaceText: String? = nil,
        whitelistSummary: String? = nil,
        sudoNotice: String? = nil
    ) {
        self.potentialSpaceText = potentialSpaceText
        self.totalItemsCount = totalItemsCount
        self.detailedListPath = detailedListPath
        self.freeSpaceText = freeSpaceText
        self.whitelistSummary = whitelistSummary
        self.sudoNotice = sudoNotice
    }
}

/// Streaming events emitted while parsing `mo clean --dry-run`.
public enum CleanDryRunEvent: Equatable, Sendable {
    case sectionStarted(String)
    case progress(String)
    case item(CleanDryRunItem)
    case notice(String)
    case summary(CleanDryRunSummary)
    case rawLine(String)
}

/// Stateful line parser for `mo clean --dry-run` output.
public struct CleanDryRunParser: Sendable {
    private static let spinnerScalars: Set<Character> = Set("⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏⠖⠲")
    private static let ansiRegex = try! NSRegularExpression(
        pattern: #"\x1B(?:\[[0-9;?]*[ -/]*[@-~]|\][^\x07]*(?:\x07|\x1B\\))"#
    )
    private static let sizeRegex = try! NSRegularExpression(
        pattern: #"([0-9]+(?:\.[0-9]+)?)\s*(TB|GB|MB|KB|B)\b"#,
        options: [.caseInsensitive]
    )
    private static let itemCountRegex = try! NSRegularExpression(
        pattern: #"\b([0-9]+)\s+(?:item|items|dir|dirs|file|files|simulators?)\b"#,
        options: [.caseInsensitive]
    )

    public private(set) var currentSection: String = "General"
    public private(set) var summary = CleanDryRunSummary()
    private var seenSectionStarted = false
    private var occurrenceCounts: [String: Int] = [:]

    public init() {}

    /// Strips ANSI escape sequences and control characters (preserving spaces/tabs).
    public static func stripANSI(_ string: String) -> String {
        let range = NSRange(string.startIndex..<string.endIndex, in: string)
        let stripped = ansiRegex.stringByReplacingMatches(in: string, range: range, withTemplate: "")
        return stripped
            .replacingOccurrences(of: "\u{001B}[K", with: "")
            .replacingOccurrences(of: "\u{0008}", with: "")
    }

    /// Parses human-readable byte sizes such as `748.4MB`, `4.33GB`, `115KB`, or `512B`.
    public static func parseBytes(from text: String) -> UInt64 {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = sizeRegex.firstMatch(in: text, range: range),
              match.numberOfRanges >= 3,
              let numberRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text),
              let value = Double(text[numberRange]) else {
            return 0
        }

        let multiplier: Double
        switch text[unitRange].uppercased() {
        case "TB":
            multiplier = 1_000_000_000_000
        case "GB":
            multiplier = 1_000_000_000
        case "MB":
            multiplier = 1_000_000
        case "KB":
            multiplier = 1_000
        default:
            multiplier = 1
        }
        return UInt64((value * multiplier).rounded())
    }

    /// Extracts the first human-readable size token from `text`, if present.
    public static func extractSizeText(from text: String) -> String? {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = sizeRegex.firstMatch(in: text, range: range),
              let fullRange = Range(match.range(at: 0), in: text) else {
            return nil
        }
        return String(text[fullRange]).replacingOccurrences(of: " ", with: "")
    }

    /// Extracts the first count token (e.g. `23 items`, `1 dir`) from `text`, if present.
    public static func extractItemCount(from text: String) -> Int? {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = itemCountRegex.firstMatch(in: text, range: range),
              match.numberOfRanges >= 2,
              let countRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[countRange])
    }

    /// Parses a single chunk or line (handling `\r`-delimited spinner frames) into structured events.
    public mutating func parseLine(_ raw: String) -> [CleanDryRunEvent] {
        let segments = raw.components(separatedBy: "\r")
        var events: [CleanDryRunEvent] = []

        for segment in segments {
            let clean = Self.stripANSI(segment).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }

            // Ignore pure separator rules such as `======...`.
            if clean.allSatisfy({ $0 == "=" || $0 == "-" }) {
                continue
            }

            // Detect ephemeral braille spinner frames.
            if let firstChar = clean.first, Self.spinnerScalars.contains(firstChar) {
                let message = String(clean.dropFirst()).trimmingCharacters(in: .whitespaces)
                if !message.isEmpty {
                    events.append(.progress(message))
                }
                continue
            }

            events.append(.rawLine(clean))

            if clean.hasPrefix("➤ ") {
                let sectionName = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if !sectionName.isEmpty {
                    currentSection = sectionName
                    seenSectionStarted = true
                    events.append(.sectionStarted(sectionName))
                }
                continue
            }

            if clean.hasPrefix("⚙ ") {
                let text = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if text.localizedCaseInsensitiveContains("Whitelist:") {
                    summary.whitelistSummary = text
                } else if let freeRange = text.range(of: "Free space:") {
                    summary.freeSpaceText = String(text[freeRange.upperBound...])
                        .trimmingCharacters(in: .whitespaces)
                }
                events.append(.notice(text))
                continue
            }

            if clean.hasPrefix("○ ") {
                let body = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if let item = makeItem(body: body, kind: .reclaimable, defaultSelected: true) {
                    events.append(.item(item))
                }
                continue
            }

            if clean.hasPrefix("◎ ") {
                let body = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if !seenSectionStarted {
                    summary.sudoNotice = body
                    events.append(.notice(body))
                } else if let item = makeItem(body: body, kind: .skipped, defaultSelected: false) {
                    events.append(.item(item))
                }
                continue
            }

            if clean.hasPrefix("⊙ ") {
                let body = String(clean.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if let item = makeItem(body: body, kind: .largeFileInfo, defaultSelected: false) {
                    events.append(.item(item))
                }
                continue
            }

            if clean.hasPrefix("Potential space:") {
                let payload = String(clean.dropFirst("Potential space:".count))
                    .trimmingCharacters(in: .whitespaces)
                let parts = payload.components(separatedBy: "·")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                if let first = parts.first, !first.isEmpty {
                    summary.potentialSpaceText = first
                }
                if parts.count > 1, let count = Self.extractItemCount(from: parts[1]) {
                    summary.totalItemsCount = count
                }
                events.append(.summary(summary))
                continue
            }

            if clean.hasPrefix("Detailed file list:") {
                let path = String(clean.dropFirst("Detailed file list:".count))
                    .trimmingCharacters(in: .whitespaces)
                summary.detailedListPath = path
                events.append(.summary(summary))
                continue
            }
        }

        return events
    }

    private mutating func makeItem(
        body: String,
        kind: CleanDryRunItem.Kind,
        defaultSelected: Bool
    ) -> CleanDryRunItem? {
        guard !body.isEmpty else { return nil }

        let title: String
        let detail: String

        if let bulletRange = body.range(of: " · ") {
            title = String(body[..<bulletRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            detail = String(body[bulletRange.upperBound...]).trimmingCharacters(in: .whitespaces)
        } else if let commaRange = body.range(of: ", would clean") {
            title = String(body[..<commaRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            detail = String(body[commaRange.lowerBound...].dropFirst(2)).trimmingCharacters(in: .whitespaces)
        } else {
            title = body
            detail = ""
        }

        let combinedForMetrics = detail.isEmpty ? body : detail
        let sizeText = Self.extractSizeText(from: combinedForMetrics)
        let bytes = Self.parseBytes(from: combinedForMetrics)
        let itemCount = Self.extractItemCount(from: combinedForMetrics)

        let baseKey = "\(currentSection)::\(kind.rawValue)::\(title)"
        let nextIndex = occurrenceCounts[baseKey, default: 0]
        occurrenceCounts[baseKey] = nextIndex + 1

        return CleanDryRunItem(
            id: "\(baseKey)#\(nextIndex)",
            section: currentSection,
            title: title,
            detail: detail,
            sizeText: sizeText,
            estimatedBytes: bytes,
            itemCount: itemCount,
            kind: kind,
            isSelected: defaultSelected
        )
    }
}
