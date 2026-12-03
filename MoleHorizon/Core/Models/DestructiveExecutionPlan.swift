import Foundation

/// One row shown in the final confirmation dialog.
public struct DestructivePlanItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let sizeText: String?

    public init(id: String, title: String, detail: String, sizeText: String?) {
        self.id = id
        self.title = title
        self.detail = detail
        self.sizeText = sizeText
    }
}

/// Everything the final confirmation dialog needs to show before a destructive `mo` command runs.
public struct DestructiveExecutionPlan: Identifiable, Equatable, Sendable {
    public enum Operation: String, CaseIterable, Sendable {
        case clean
        case optimize
        case purge
        case uninstall
        case installer

        public var localizedTitle: String {
            switch self {
            case .clean: return String(localized: "Execute Cleanup")
            case .optimize: return String(localized: "Execute Optimize")
            case .purge: return String(localized: "Execute Purge")
            case .uninstall: return String(localized: "Send to Trash")
            case .installer: return String(localized: "Clean Installers")
            }
        }
    }

    public enum Mode: Equatable, Sendable {
        /// Runs inside Mole Horizon; `mo` executes non-interactively.
        case inApp
        /// `mo` requires its own interactive confirmation, so the command opens in Terminal.
        case terminalHandoff
    }

    public let id: UUID
    public let operation: Operation
    /// Arguments after `mo`.
    public let arguments: [String]
    public let items: [DestructivePlanItem]
    /// Estimated reclaimable bytes; `nil` when the command does not free disk space (optimize).
    public let estimatedBytes: UInt64?
    public let itemCount: Int
    public let warnings: [String]
    public let mode: Mode
    /// Whether the run can include system-level items via administrator authorization.
    public let supportsAdministrator: Bool

    public init(
        id: UUID = UUID(),
        operation: Operation,
        arguments: [String],
        items: [DestructivePlanItem],
        estimatedBytes: UInt64?,
        itemCount: Int,
        warnings: [String],
        mode: Mode,
        supportsAdministrator: Bool
    ) {
        self.id = id
        self.operation = operation
        self.arguments = arguments
        self.items = items
        self.estimatedBytes = estimatedBytes
        self.itemCount = itemCount
        self.warnings = warnings
        self.mode = mode
        self.supportsAdministrator = supportsAdministrator
    }

    /// Human-readable command line, shell-quoted exactly as it would be typed.
    public var commandLine: String {
        (["mo"] + arguments.map(ShellQuoting.quote)).joined(separator: " ")
    }

    public var estimatedSpaceText: String {
        guard let estimatedBytes else { return "—" }
        return HorizonByteFormatter.format(estimatedBytes)
    }
}

/// Result of checking whether a preview can proceed to the final confirmation dialog.
public enum ExecutionReadiness: Equatable, Sendable {
    case ready(DestructiveExecutionPlan)
    case blocked(String)

    public var plan: DestructiveExecutionPlan? {
        if case .ready(let plan) = self { return plan }
        return nil
    }

    public var blockingReason: String? {
        if case .blocked(let reason) = self { return reason }
        return nil
    }
}

/// Builds confirmation plans from the latest dry-run previews.
///
/// `mo clean`, `mo optimize` and `mo purge --yes` act on every eligible item and cannot skip
/// individual ones, so a partial selection blocks execution instead of silently deleting
/// items the user unchecked.
public enum DestructiveExecutionPlanner {
    public static func clean(
        items: [CleanDryRunItem],
        sudoNotice: String?,
        hasCompletedScan: Bool
    ) -> ExecutionReadiness {
        guard hasCompletedScan else {
            return .blocked(String(localized: "Run Preview (Dry-Run) first to inspect reclaimable items."))
        }
        let reclaimable = items.filter { $0.kind == .reclaimable }
        guard !reclaimable.isEmpty else {
            return .blocked(String(localized: "The latest preview found nothing to clean."))
        }
        guard reclaimable.allSatisfy(\.isSelected) else {
            return .blocked(String(localized: "mo clean removes every item in the preview and cannot skip individual ones. Select all items, or add the paths you want to keep to the Whitelist and preview again."))
        }

        var warnings = [
            String(localized: "Files are deleted permanently and do not go to the Trash."),
            String(localized: "mo clean also empties your Trash permanently."),
        ]
        if sudoNotice != nil {
            warnings.append(String(localized: "System-level caches are only cleaned when you grant administrator access."))
        }

        return .ready(
            DestructiveExecutionPlan(
                operation: .clean,
                arguments: ["clean"],
                items: reclaimable.map {
                    DestructivePlanItem(id: $0.id, title: $0.title, detail: $0.section, sizeText: $0.sizeText)
                },
                estimatedBytes: reclaimable.reduce(UInt64(0)) { $0 &+ $1.estimatedBytes },
                itemCount: reclaimable.count,
                warnings: warnings,
                mode: .inApp,
                supportsAdministrator: true
            )
        )
    }

    public static func optimize(report: OptimizeDryRunReport?) -> ExecutionReadiness {
        guard let report else {
            return .blocked(String(localized: "Run VULPECULA dry-run first to inspect optimization tasks."))
        }
        let actionable = report.items.filter { $0.status == .actionable }
        guard !actionable.isEmpty else {
            return .blocked(String(localized: "The latest preview found no optimization tasks to apply."))
        }
        guard actionable.allSatisfy(\.isSelected) else {
            return .blocked(String(localized: "mo optimize applies every task in the preview and cannot skip individual ones. Select all tasks, or add the tasks you want to skip to the Optimize Whitelist and preview again."))
        }

        return .ready(
            DestructiveExecutionPlan(
                operation: .optimize,
                arguments: ["optimize"],
                items: actionable.map {
                    DestructivePlanItem(id: $0.id, title: $0.title, detail: $0.section, sizeText: nil)
                },
                estimatedBytes: nil,
                itemCount: actionable.count,
                warnings: [
                    String(localized: "Refreshes system caches and services; tasks that need administrator access are skipped unless you grant it."),
                    String(localized: "The login items check may ask to let Mole Horizon control System Events."),
                ],
                mode: .inApp,
                supportsAdministrator: true
            )
        )
    }

    public static func purge(items: [PurgeDryRunItem], hasCompletedScan: Bool) -> ExecutionReadiness {
        guard hasCompletedScan else {
            return .blocked(String(localized: "Run CAPRICORNUS dry-run first to inspect stale build artifacts."))
        }
        guard !items.isEmpty else {
            return .blocked(String(localized: "The latest preview found no build artifacts to purge."))
        }
        guard items.allSatisfy(\.isSelected) else {
            return .blocked(String(localized: "mo purge removes every eligible artifact and cannot skip individual ones. Select all items, or remove scan paths you want to keep and preview again."))
        }

        return .ready(
            DestructiveExecutionPlan(
                operation: .purge,
                arguments: ["purge", "--yes"],
                items: items.map {
                    DestructivePlanItem(id: $0.id, title: $0.title, detail: $0.detail, sizeText: $0.sizeText)
                },
                estimatedBytes: items.reduce(UInt64(0)) { $0 &+ $1.estimatedBytes },
                itemCount: items.count,
                warnings: [
                    String(localized: "Build artifacts are deleted permanently and do not go to the Trash."),
                    String(localized: "Projects modified in the last 7 days and cloud-synced folders are skipped automatically."),
                ],
                mode: .inApp,
                supportsAdministrator: false
            )
        )
    }

    public static func uninstall(plan: UninstallDryRunPlan?) -> ExecutionReadiness {
        guard let plan, !plan.appNames.isEmpty else {
            return .blocked(String(localized: "Preview an app under SCORPIUS first to inspect app & leftover files."))
        }
        guard plan.filesToRemove.allSatisfy(\.isSelected) else {
            return .blocked(String(localized: "mo uninstall removes the app together with all of its listed leftovers. Select all app files, or preview again."))
        }

        let selectedPersonal = plan.personalDataKept.filter(\.isSelected)
        var arguments = ["uninstall"]
        if !selectedPersonal.isEmpty {
            arguments.append("--with-data")
        }
        arguments.append(contentsOf: plan.appNames)

        let entries = plan.filesToRemove + selectedPersonal
        var warnings = [
            String(localized: "Terminal opens next: mo shows its own final review there. Press Enter to confirm or ESC to cancel."),
            String(localized: "Removed files go to the Trash and can be recovered until the Trash is emptied (mo clean empties it)."),
        ]
        if !selectedPersonal.isEmpty {
            warnings.append(String(localized: "Personal data starts selected in mo's review; press D there to keep any of it."))
        }

        return .ready(
            DestructiveExecutionPlan(
                operation: .uninstall,
                arguments: arguments,
                items: entries.map {
                    DestructivePlanItem(
                        id: $0.id,
                        title: ($0.path as NSString).lastPathComponent,
                        detail: $0.path,
                        sizeText: $0.sizeText
                    )
                },
                estimatedBytes: plan.totalSelectedBytes,
                itemCount: entries.count,
                warnings: warnings,
                mode: .terminalHandoff,
                supportsAdministrator: false
            )
        )
    }

    public static func installer(items: [InstallerDryRunItem], hasCompletedScan: Bool) -> ExecutionReadiness {
        guard hasCompletedScan else {
            return .blocked(String(localized: "Run CYGNUS dry-run first to inspect installer files."))
        }
        let selected = items.filter(\.isSelected)
        guard !selected.isEmpty else {
            return .blocked(String(localized: "Select at least one installer file in the preview."))
        }

        return .ready(
            DestructiveExecutionPlan(
                operation: .installer,
                arguments: ["installer"],
                items: selected.map {
                    DestructivePlanItem(id: $0.id, title: $0.filename, detail: $0.sourceFolder, sizeText: $0.sizeText)
                },
                estimatedBytes: selected.reduce(UInt64(0)) { $0 &+ $1.estimatedBytes },
                itemCount: selected.count,
                warnings: [
                    String(localized: "Terminal opens next: pick the same installers in mo's selector, then confirm there."),
                    String(localized: "Installer files are removed by mo after you confirm in Terminal."),
                ],
                mode: .terminalHandoff,
                supportsAdministrator: false
            )
        )
    }
}

/// POSIX shell single-quote escaping for command lines shown to the user or written to scripts.
public enum ShellQuoting {
    public static func quote(_ argument: String) -> String {
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_./=:@%+,"))
        if !argument.isEmpty, argument.unicodeScalars.allSatisfy({ safe.contains($0) && $0.isASCII }) {
            return argument
        }
        return "'" + argument.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
