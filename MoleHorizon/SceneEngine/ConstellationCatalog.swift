import Foundation

/// A normalized star node inside a constellation's local `0...1` coordinate box.
public struct StarPoint: Identifiable, Equatable, Sendable {
    public let id: Int
    public let x: Double
    public let y: Double
    public let magnitude: Double

    public init(id: Int, x: Double, y: Double, magnitude: Double = 1.0) {
        self.id = id
        self.x = x
        self.y = y
        self.magnitude = magnitude
    }
}

/// An undirected line segment connecting two `StarPoint` indices.
public struct StarEdge: Identifiable, Equatable, Sendable {
    public var id: String { "\(from)-\(to)" }
    public let from: Int
    public let to: Int

    public init(from: Int, to: Int) {
        self.from = from
        self.to = to
    }
}

/// Specification of a celestial constellation representing one sub-operation under a god.
public struct ConstellationSpec: Identifiable, Equatable, Sendable {
    public let id: String
    public let god: MythGod
    public let constellationName: String
    public let operationTitleKey: String
    public let operationDetailKey: String
    public let cliHint: String
    public let isPrimaryBright: Bool
    public let stars: [StarPoint]
    public let edges: [StarEdge]
    public let anchorX: Double
    public let anchorY: Double

    public var localizedOperationTitle: String {
        String(localized: String.LocalizationValue(operationTitleKey))
    }

    public var localizedOperationDetail: String {
        String(localized: String.LocalizationValue(operationDetailKey))
    }
}

/// Authentic mythological constellation catalog mapped to Mole CLI operations.
public enum ConstellationCatalog {
    public static func constellations(for god: MythGod) -> [ConstellationSpec] {
        switch god {
        case .hercules:
            return [
                ConstellationSpec(
                    id: "hercules-dry-run",
                    god: .hercules,
                    constellationName: "HERCULES",
                    operationTitleKey: "Preview (Dry-Run)",
                    operationDetailKey: "Scan reclaimable caches and leftovers without deleting anything.",
                    cliHint: "mo clean --dry-run",
                    isPrimaryBright: true,
                    stars: [
                        StarPoint(id: 0, x: 0.35, y: 0.16, magnitude: 1.3),
                        StarPoint(id: 1, x: 0.62, y: 0.18, magnitude: 1.2),
                        StarPoint(id: 2, x: 0.68, y: 0.48, magnitude: 1.4),
                        StarPoint(id: 3, x: 0.32, y: 0.50, magnitude: 1.25),
                        StarPoint(id: 4, x: 0.14, y: 0.32, magnitude: 0.9),
                        StarPoint(id: 5, x: 0.86, y: 0.34, magnitude: 0.95),
                        StarPoint(id: 6, x: 0.24, y: 0.82, magnitude: 1.05),
                        StarPoint(id: 7, x: 0.76, y: 0.84, magnitude: 1.05),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 0),
                        StarEdge(from: 3, to: 4), StarEdge(from: 2, to: 5),
                        StarEdge(from: 3, to: 6), StarEdge(from: 2, to: 7),
                    ],
                    anchorX: 0.19,
                    anchorY: 0.42
                ),
                ConstellationSpec(
                    id: "hercules-execute",
                    god: .hercules,
                    constellationName: "CORONA BOREALIS",
                    operationTitleKey: "Execute Cleanup",
                    operationDetailKey: "Clean selected items after dry-run review and confirmation.",
                    cliHint: "mo clean",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.14, y: 0.34, magnitude: 0.9),
                        StarPoint(id: 1, x: 0.26, y: 0.58, magnitude: 1.0),
                        StarPoint(id: 2, x: 0.46, y: 0.72, magnitude: 1.35),
                        StarPoint(id: 3, x: 0.68, y: 0.66, magnitude: 1.05),
                        StarPoint(id: 4, x: 0.84, y: 0.44, magnitude: 0.95),
                        StarPoint(id: 5, x: 0.86, y: 0.22, magnitude: 0.85),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                        StarEdge(from: 4, to: 5),
                    ],
                    anchorX: 0.41,
                    anchorY: 0.30
                ),
                ConstellationSpec(
                    id: "hercules-whitelist",
                    god: .hercules,
                    constellationName: "LYRA",
                    operationTitleKey: "Whitelist",
                    operationDetailKey: "Protect critical caches and paths from cleanup.",
                    cliHint: "mo clean --whitelist",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.36, y: 0.18, magnitude: 1.4),
                        StarPoint(id: 1, x: 0.54, y: 0.34, magnitude: 1.0),
                        StarPoint(id: 2, x: 0.38, y: 0.48, magnitude: 0.95),
                        StarPoint(id: 3, x: 0.64, y: 0.64, magnitude: 1.05),
                        StarPoint(id: 4, x: 0.46, y: 0.82, magnitude: 1.0),
                        StarPoint(id: 5, x: 0.28, y: 0.68, magnitude: 0.9),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 0), StarEdge(from: 1, to: 3),
                        StarEdge(from: 3, to: 4), StarEdge(from: 4, to: 5),
                        StarEdge(from: 5, to: 2),
                    ],
                    anchorX: 0.63,
                    anchorY: 0.44
                ),
                ConstellationSpec(
                    id: "hercules-history",
                    god: .hercules,
                    constellationName: "DRACO",
                    operationTitleKey: "History",
                    operationDetailKey: "Inspect recent cleanup records and reclaimed space.",
                    cliHint: "mo history --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.16, y: 0.72, magnitude: 1.15),
                        StarPoint(id: 1, x: 0.32, y: 0.82, magnitude: 1.0),
                        StarPoint(id: 2, x: 0.42, y: 0.60, magnitude: 1.05),
                        StarPoint(id: 3, x: 0.28, y: 0.44, magnitude: 0.95),
                        StarPoint(id: 4, x: 0.56, y: 0.32, magnitude: 1.1),
                        StarPoint(id: 5, x: 0.78, y: 0.20, magnitude: 1.2),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 0),
                        StarEdge(from: 2, to: 4), StarEdge(from: 4, to: 5),
                    ],
                    anchorX: 0.83,
                    anchorY: 0.31
                ),
            ]

        case .hades:
            return [
                ConstellationSpec(
                    id: "hades-dry-run",
                    god: .hades,
                    constellationName: "SCORPIUS",
                    operationTitleKey: "Preview (Dry-Run)",
                    operationDetailKey: "Preview application bundle and leftover support files before removal.",
                    cliHint: "mo uninstall --dry-run <app>",
                    isPrimaryBright: true,
                    stars: [
                        StarPoint(id: 0, x: 0.20, y: 0.22, magnitude: 1.1),
                        StarPoint(id: 1, x: 0.34, y: 0.30, magnitude: 1.4),
                        StarPoint(id: 2, x: 0.46, y: 0.42, magnitude: 1.1),
                        StarPoint(id: 3, x: 0.56, y: 0.58, magnitude: 1.0),
                        StarPoint(id: 4, x: 0.66, y: 0.76, magnitude: 1.05),
                        StarPoint(id: 5, x: 0.82, y: 0.78, magnitude: 1.15),
                        StarPoint(id: 6, x: 0.84, y: 0.62, magnitude: 1.0),
                        StarPoint(id: 7, x: 0.14, y: 0.46, magnitude: 0.9),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 7),
                        StarEdge(from: 1, to: 2), StarEdge(from: 2, to: 3),
                        StarEdge(from: 3, to: 4), StarEdge(from: 4, to: 5),
                        StarEdge(from: 5, to: 6),
                    ],
                    anchorX: 0.19,
                    anchorY: 0.42
                ),
                ConstellationSpec(
                    id: "hades-apps",
                    god: .hades,
                    constellationName: "TRIANGULUM AUSTRALE",
                    operationTitleKey: "Installed Apps",
                    operationDetailKey: "List installed apps recognized by Mole uninstaller.",
                    cliHint: "mo uninstall --list",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.50, y: 0.18, magnitude: 1.3),
                        StarPoint(id: 1, x: 0.20, y: 0.76, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.82, y: 0.72, magnitude: 1.15),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2), StarEdge(from: 2, to: 0),
                    ],
                    anchorX: 0.41,
                    anchorY: 0.30
                ),
                ConstellationSpec(
                    id: "hades-execute",
                    god: .hades,
                    constellationName: "ARA",
                    operationTitleKey: "Send to Trash",
                    operationDetailKey: "Move selected app and leftovers safely to macOS Trash.",
                    cliHint: "mo uninstall <app>",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.24, y: 0.26, magnitude: 1.05),
                        StarPoint(id: 1, x: 0.74, y: 0.24, magnitude: 1.05),
                        StarPoint(id: 2, x: 0.70, y: 0.64, magnitude: 1.15),
                        StarPoint(id: 3, x: 0.28, y: 0.68, magnitude: 1.0),
                        StarPoint(id: 4, x: 0.50, y: 0.84, magnitude: 1.2),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 0),
                        StarEdge(from: 3, to: 4), StarEdge(from: 2, to: 4),
                    ],
                    anchorX: 0.63,
                    anchorY: 0.44
                ),
                ConstellationSpec(
                    id: "hades-history",
                    god: .hades,
                    constellationName: "HYDRA",
                    operationTitleKey: "History",
                    operationDetailKey: "Review past application removals and recovered bytes.",
                    cliHint: "mo history --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.14, y: 0.38, magnitude: 1.0),
                        StarPoint(id: 1, x: 0.28, y: 0.24, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.44, y: 0.42, magnitude: 1.25),
                        StarPoint(id: 3, x: 0.64, y: 0.54, magnitude: 1.0),
                        StarPoint(id: 4, x: 0.84, y: 0.74, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                    ],
                    anchorX: 0.83,
                    anchorY: 0.31
                ),
            ]

        case .hephaestus:
            return [
                ConstellationSpec(
                    id: "hephaestus-dry-run",
                    god: .hephaestus,
                    constellationName: "VULPECULA",
                    operationTitleKey: "Preview (Dry-Run)",
                    operationDetailKey: "Preview system optimizations, cache rebuilds, and safe repairs.",
                    cliHint: "mo optimize --dry-run",
                    isPrimaryBright: true,
                    stars: [
                        StarPoint(id: 0, x: 0.16, y: 0.52, magnitude: 1.3),
                        StarPoint(id: 1, x: 0.36, y: 0.40, magnitude: 1.15),
                        StarPoint(id: 2, x: 0.56, y: 0.56, magnitude: 1.2),
                        StarPoint(id: 3, x: 0.78, y: 0.42, magnitude: 1.05),
                        StarPoint(id: 4, x: 0.88, y: 0.62, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                    ],
                    anchorX: 0.19,
                    anchorY: 0.42
                ),
                ConstellationSpec(
                    id: "hephaestus-execute",
                    god: .hephaestus,
                    constellationName: "FORNAX",
                    operationTitleKey: "Execute Optimize",
                    operationDetailKey: "Run system maintenance and cache refresh with authorization.",
                    cliHint: "mo optimize",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.20, y: 0.30, magnitude: 1.25),
                        StarPoint(id: 1, x: 0.48, y: 0.56, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.76, y: 0.36, magnitude: 1.0),
                        StarPoint(id: 3, x: 0.56, y: 0.80, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2), StarEdge(from: 1, to: 3),
                    ],
                    anchorX: 0.41,
                    anchorY: 0.30
                ),
                ConstellationSpec(
                    id: "hephaestus-whitelist",
                    god: .hephaestus,
                    constellationName: "CAELUM",
                    operationTitleKey: "Whitelist",
                    operationDetailKey: "Manage protected optimization checks and rules.",
                    cliHint: "mo optimize --whitelist",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.28, y: 0.18, magnitude: 1.0),
                        StarPoint(id: 1, x: 0.46, y: 0.42, magnitude: 1.15),
                        StarPoint(id: 2, x: 0.52, y: 0.66, magnitude: 1.0),
                        StarPoint(id: 3, x: 0.72, y: 0.82, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2), StarEdge(from: 2, to: 3),
                    ],
                    anchorX: 0.63,
                    anchorY: 0.44
                ),
                ConstellationSpec(
                    id: "hephaestus-history",
                    god: .hephaestus,
                    constellationName: "PYXIS",
                    operationTitleKey: "History",
                    operationDetailKey: "View past system maintenance and optimization runs.",
                    cliHint: "mo history --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.32, y: 0.20, magnitude: 1.1),
                        StarPoint(id: 1, x: 0.52, y: 0.48, magnitude: 1.2),
                        StarPoint(id: 2, x: 0.66, y: 0.78, magnitude: 1.0),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                    ],
                    anchorX: 0.83,
                    anchorY: 0.31
                ),
            ]

        case .athena:
            return [
                ConstellationSpec(
                    id: "athena-overview",
                    god: .athena,
                    constellationName: "ARIES",
                    operationTitleKey: "Analyze Disk",
                    operationDetailKey: "Inspect space usage breakdown across your Mac via JSON scan.",
                    cliHint: "mo analyze --json",
                    isPrimaryBright: true,
                    stars: [
                        StarPoint(id: 0, x: 0.18, y: 0.34, magnitude: 1.35),
                        StarPoint(id: 1, x: 0.48, y: 0.40, magnitude: 1.2),
                        StarPoint(id: 2, x: 0.74, y: 0.56, magnitude: 1.05),
                        StarPoint(id: 3, x: 0.82, y: 0.74, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2), StarEdge(from: 2, to: 3),
                    ],
                    anchorX: 0.19,
                    anchorY: 0.42
                ),
                ConstellationSpec(
                    id: "athena-folder",
                    god: .athena,
                    constellationName: "PERSEUS",
                    operationTitleKey: "Scan Folder",
                    operationDetailKey: "Choose a specific directory or volume to inspect.",
                    cliHint: "mo analyze --json <path>",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.44, y: 0.16, magnitude: 1.3),
                        StarPoint(id: 1, x: 0.48, y: 0.40, magnitude: 1.2),
                        StarPoint(id: 2, x: 0.28, y: 0.58, magnitude: 1.05),
                        StarPoint(id: 3, x: 0.66, y: 0.62, magnitude: 1.15),
                        StarPoint(id: 4, x: 0.22, y: 0.82, magnitude: 0.95),
                        StarPoint(id: 5, x: 0.76, y: 0.84, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 1, to: 3), StarEdge(from: 2, to: 4), StarEdge(from: 3, to: 5),
                    ],
                    anchorX: 0.41,
                    anchorY: 0.30
                ),
                ConstellationSpec(
                    id: "athena-volumes",
                    god: .athena,
                    constellationName: "TRIANGULUM",
                    operationTitleKey: "External Drives",
                    operationDetailKey: "Focus analysis on mounted external volumes.",
                    cliHint: "mo analyze --json /Volumes",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.22, y: 0.44, magnitude: 1.15),
                        StarPoint(id: 1, x: 0.78, y: 0.24, magnitude: 1.2),
                        StarPoint(id: 2, x: 0.74, y: 0.74, magnitude: 1.1),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2), StarEdge(from: 2, to: 0),
                    ],
                    anchorX: 0.63,
                    anchorY: 0.44
                ),
                ConstellationSpec(
                    id: "athena-history",
                    god: .athena,
                    constellationName: "CASSIOPEIA",
                    operationTitleKey: "History",
                    operationDetailKey: "Compare past disk usage snapshots and cleanups.",
                    cliHint: "mo history --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.14, y: 0.28, magnitude: 1.2),
                        StarPoint(id: 1, x: 0.32, y: 0.68, magnitude: 1.15),
                        StarPoint(id: 2, x: 0.50, y: 0.42, magnitude: 1.25),
                        StarPoint(id: 3, x: 0.68, y: 0.72, magnitude: 1.1),
                        StarPoint(id: 4, x: 0.86, y: 0.30, magnitude: 1.15),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                    ],
                    anchorX: 0.83,
                    anchorY: 0.31
                ),
            ]

        case .asclepius:
            return [
                ConstellationSpec(
                    id: "asclepius-live",
                    god: .asclepius,
                    constellationName: "OPHIUCHUS",
                    operationTitleKey: "Live Telemetry",
                    operationDetailKey: "Stream real-time CPU, memory, disk, battery, and process health.",
                    cliHint: "mo status --watch --interval 1s",
                    isPrimaryBright: true,
                    stars: [
                        StarPoint(id: 0, x: 0.50, y: 0.14, magnitude: 1.45),
                        StarPoint(id: 1, x: 0.24, y: 0.38, magnitude: 1.15),
                        StarPoint(id: 2, x: 0.76, y: 0.38, magnitude: 1.2),
                        StarPoint(id: 3, x: 0.28, y: 0.66, magnitude: 1.1),
                        StarPoint(id: 4, x: 0.72, y: 0.66, magnitude: 1.15),
                        StarPoint(id: 5, x: 0.18, y: 0.84, magnitude: 0.95),
                        StarPoint(id: 6, x: 0.82, y: 0.84, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 0, to: 2),
                        StarEdge(from: 1, to: 3), StarEdge(from: 2, to: 4),
                        StarEdge(from: 3, to: 4), StarEdge(from: 3, to: 5), StarEdge(from: 4, to: 6),
                    ],
                    anchorX: 0.19,
                    anchorY: 0.42
                ),
                ConstellationSpec(
                    id: "asclepius-snapshot",
                    god: .asclepius,
                    constellationName: "SERPENS",
                    operationTitleKey: "Single Snapshot",
                    operationDetailKey: "Capture an instant JSON health report.",
                    cliHint: "mo status --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.18, y: 0.26, magnitude: 1.05),
                        StarPoint(id: 1, x: 0.36, y: 0.46, magnitude: 1.25),
                        StarPoint(id: 2, x: 0.52, y: 0.36, magnitude: 1.0),
                        StarPoint(id: 3, x: 0.68, y: 0.64, magnitude: 1.1),
                        StarPoint(id: 4, x: 0.84, y: 0.78, magnitude: 1.0),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                    ],
                    anchorX: 0.41,
                    anchorY: 0.30
                ),
                ConstellationSpec(
                    id: "asclepius-alerts",
                    god: .asclepius,
                    constellationName: "AQUILA",
                    operationTitleKey: "Process Watch",
                    operationDetailKey: "Inspect high-CPU processes and memory pressure alerts.",
                    cliHint: "mo status --proc-cpu-alerts",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.50, y: 0.20, magnitude: 1.4),
                        StarPoint(id: 1, x: 0.24, y: 0.46, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.76, y: 0.46, magnitude: 1.1),
                        StarPoint(id: 3, x: 0.50, y: 0.54, magnitude: 1.15),
                        StarPoint(id: 4, x: 0.50, y: 0.84, magnitude: 1.0),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 3), StarEdge(from: 1, to: 3),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                    ],
                    anchorX: 0.63,
                    anchorY: 0.44
                ),
                ConstellationSpec(
                    id: "asclepius-history",
                    god: .asclepius,
                    constellationName: "SAGITTA",
                    operationTitleKey: "History",
                    operationDetailKey: "View maintenance timeline and system operations.",
                    cliHint: "mo history --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.16, y: 0.62, magnitude: 1.0),
                        StarPoint(id: 1, x: 0.44, y: 0.48, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.78, y: 0.34, magnitude: 1.25),
                        StarPoint(id: 3, x: 0.22, y: 0.76, magnitude: 0.9),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2), StarEdge(from: 3, to: 1),
                    ],
                    anchorX: 0.83,
                    anchorY: 0.31
                ),
            ]

        case .kronos:
            return [
                ConstellationSpec(
                    id: "kronos-dry-run",
                    god: .kronos,
                    constellationName: "CAPRICORNUS",
                    operationTitleKey: "Preview (Dry-Run)",
                    operationDetailKey: "Scan old build outputs (node_modules, target, build) safely.",
                    cliHint: "mo purge --dry-run",
                    isPrimaryBright: true,
                    stars: [
                        StarPoint(id: 0, x: 0.16, y: 0.30, magnitude: 1.3),
                        StarPoint(id: 1, x: 0.50, y: 0.26, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.84, y: 0.34, magnitude: 1.35),
                        StarPoint(id: 3, x: 0.70, y: 0.62, magnitude: 1.1),
                        StarPoint(id: 4, x: 0.48, y: 0.78, magnitude: 1.2),
                        StarPoint(id: 5, x: 0.28, y: 0.56, magnitude: 1.0),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                        StarEdge(from: 4, to: 5), StarEdge(from: 5, to: 0),
                    ],
                    anchorX: 0.19,
                    anchorY: 0.42
                ),
                ConstellationSpec(
                    id: "kronos-paths",
                    god: .kronos,
                    constellationName: "HOROLOGIUM",
                    operationTitleKey: "Scan Paths",
                    operationDetailKey: "Configure workspace directories scanned by purge.",
                    cliHint: "mo purge --paths",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.58, y: 0.16, magnitude: 1.25),
                        StarPoint(id: 1, x: 0.50, y: 0.42, magnitude: 1.05),
                        StarPoint(id: 2, x: 0.42, y: 0.64, magnitude: 1.0),
                        StarPoint(id: 3, x: 0.36, y: 0.84, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2), StarEdge(from: 2, to: 3),
                    ],
                    anchorX: 0.41,
                    anchorY: 0.30
                ),
                ConstellationSpec(
                    id: "kronos-execute",
                    god: .kronos,
                    constellationName: "AQUARIUS",
                    operationTitleKey: "Execute Purge",
                    operationDetailKey: "Delete confirmed stale build artifacts from workspace.",
                    cliHint: "mo purge",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.24, y: 0.24, magnitude: 1.25),
                        StarPoint(id: 1, x: 0.48, y: 0.28, magnitude: 1.15),
                        StarPoint(id: 2, x: 0.38, y: 0.52, magnitude: 1.05),
                        StarPoint(id: 3, x: 0.68, y: 0.56, magnitude: 1.1),
                        StarPoint(id: 4, x: 0.58, y: 0.82, magnitude: 1.0),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 4),
                    ],
                    anchorX: 0.63,
                    anchorY: 0.44
                ),
                ConstellationSpec(
                    id: "kronos-history",
                    god: .kronos,
                    constellationName: "CEPHEUS",
                    operationTitleKey: "History",
                    operationDetailKey: "Review purged project artifact logs.",
                    cliHint: "mo history --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.50, y: 0.16, magnitude: 1.25),
                        StarPoint(id: 1, x: 0.24, y: 0.44, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.76, y: 0.44, magnitude: 1.15),
                        StarPoint(id: 3, x: 0.72, y: 0.78, magnitude: 1.05),
                        StarPoint(id: 4, x: 0.28, y: 0.78, magnitude: 1.05),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 0, to: 2),
                        StarEdge(from: 1, to: 2), StarEdge(from: 2, to: 3),
                        StarEdge(from: 3, to: 4), StarEdge(from: 4, to: 1),
                    ],
                    anchorX: 0.83,
                    anchorY: 0.31
                ),
            ]

        case .hermes:
            return [
                ConstellationSpec(
                    id: "hermes-dry-run",
                    god: .hermes,
                    constellationName: "CYGNUS",
                    operationTitleKey: "Preview (Dry-Run)",
                    operationDetailKey: "Find downloaded .dmg, .pkg, .iso, .xip, and .zip installers.",
                    cliHint: "mo installer --dry-run",
                    isPrimaryBright: true,
                    stars: [
                        StarPoint(id: 0, x: 0.50, y: 0.14, magnitude: 1.45),
                        StarPoint(id: 1, x: 0.50, y: 0.46, magnitude: 1.25),
                        StarPoint(id: 2, x: 0.50, y: 0.84, magnitude: 1.15),
                        StarPoint(id: 3, x: 0.16, y: 0.46, magnitude: 1.1),
                        StarPoint(id: 4, x: 0.84, y: 0.46, magnitude: 1.1),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 3, to: 1), StarEdge(from: 1, to: 4),
                    ],
                    anchorX: 0.19,
                    anchorY: 0.42
                ),
                ConstellationSpec(
                    id: "hermes-execute",
                    god: .hermes,
                    constellationName: "PEGASUS",
                    operationTitleKey: "Clean Installers",
                    operationDetailKey: "Remove checked installer packages after confirmation.",
                    cliHint: "mo installer",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.24, y: 0.24, magnitude: 1.2),
                        StarPoint(id: 1, x: 0.72, y: 0.24, magnitude: 1.2),
                        StarPoint(id: 2, x: 0.72, y: 0.70, magnitude: 1.25),
                        StarPoint(id: 3, x: 0.24, y: 0.70, magnitude: 1.15),
                        StarPoint(id: 4, x: 0.88, y: 0.14, magnitude: 1.0),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 0),
                        StarEdge(from: 1, to: 4),
                    ],
                    anchorX: 0.41,
                    anchorY: 0.30
                ),
                ConstellationSpec(
                    id: "hermes-slim",
                    god: .hermes,
                    constellationName: "DELPHINUS",
                    operationTitleKey: "Slim Universal Apps",
                    operationDetailKey: "Preview removing unused Intel slices on Apple Silicon.",
                    cliHint: "mo slim --dry-run",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.48, y: 0.20, magnitude: 1.15),
                        StarPoint(id: 1, x: 0.72, y: 0.38, magnitude: 1.1),
                        StarPoint(id: 2, x: 0.56, y: 0.56, magnitude: 1.1),
                        StarPoint(id: 3, x: 0.32, y: 0.40, magnitude: 1.05),
                        StarPoint(id: 4, x: 0.22, y: 0.80, magnitude: 0.95),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 3), StarEdge(from: 3, to: 0),
                        StarEdge(from: 2, to: 4),
                    ],
                    anchorX: 0.63,
                    anchorY: 0.44
                ),
                ConstellationSpec(
                    id: "hermes-history",
                    god: .hermes,
                    constellationName: "LYRA",
                    operationTitleKey: "History",
                    operationDetailKey: "Review past installer and binary slimming activity.",
                    cliHint: "mo history --json",
                    isPrimaryBright: false,
                    stars: [
                        StarPoint(id: 0, x: 0.36, y: 0.18, magnitude: 1.35),
                        StarPoint(id: 1, x: 0.54, y: 0.34, magnitude: 1.0),
                        StarPoint(id: 2, x: 0.38, y: 0.48, magnitude: 0.95),
                        StarPoint(id: 3, x: 0.64, y: 0.64, magnitude: 1.05),
                        StarPoint(id: 4, x: 0.46, y: 0.82, magnitude: 1.0),
                        StarPoint(id: 5, x: 0.28, y: 0.68, magnitude: 0.9),
                    ],
                    edges: [
                        StarEdge(from: 0, to: 1), StarEdge(from: 1, to: 2),
                        StarEdge(from: 2, to: 0), StarEdge(from: 1, to: 3),
                        StarEdge(from: 3, to: 4), StarEdge(from: 4, to: 5),
                        StarEdge(from: 5, to: 2),
                    ],
                    anchorX: 0.83,
                    anchorY: 0.31
                ),
            ]
        }
    }
}
