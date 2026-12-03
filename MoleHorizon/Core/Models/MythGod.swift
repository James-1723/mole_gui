import SwiftUI

/// The 7 mythological figures standing along the ground horizon, each mapped to a Mole CLI command.
public enum MythGod: String, CaseIterable, Identifiable, Equatable, Sendable {
    case hercules
    case hades
    case hephaestus
    case athena
    case asclepius
    case kronos
    case hermes

    public var id: String { rawValue }

    /// 1-based slot index (1...7).
    public var slotNumber: Int {
        switch self {
        case .hercules: return 1
        case .hades: return 2
        case .hephaestus: return 3
        case .athena: return 4
        case .asclepius: return 5
        case .kronos: return 6
        case .hermes: return 7
        }
    }

    public var pageIndicator: String {
        String(format: "%02d/07", slotNumber)
    }

    public var cliCommand: String {
        switch self {
        case .hercules: return "mo clean"
        case .hades: return "mo uninstall"
        case .hephaestus: return "mo optimize"
        case .athena: return "mo analyze"
        case .asclepius: return "mo status"
        case .kronos: return "mo purge"
        case .hermes: return "mo installer"
        }
    }

    public var localizedName: String {
        switch self {
        case .hercules: return String(localized: "Hercules")
        case .hades: return String(localized: "Hades")
        case .hephaestus: return String(localized: "Hephaestus")
        case .athena: return String(localized: "Athena")
        case .asclepius: return String(localized: "Asclepius")
        case .kronos: return String(localized: "Kronos")
        case .hermes: return String(localized: "Hermes")
        }
    }

    public var localizedSubtitle: String {
        switch self {
        case .hercules: return String(localized: "Free up disk space")
        case .hades: return String(localized: "Remove apps & leftovers")
        case .hephaestus: return String(localized: "Refresh caches & services")
        case .athena: return String(localized: "Explore disk usage")
        case .asclepius: return String(localized: "Monitor system health")
        case .kronos: return String(localized: "Purge build artifacts")
        case .hermes: return String(localized: "Clean installer files")
        }
    }

    public var localizedPropDescription: String {
        switch self {
        case .hercules: return String(localized: "Lion Pelt & Club")
        case .hades: return String(localized: "Bident & Cerberus")
        case .hephaestus: return String(localized: "Hammer & Anvil")
        case .athena: return String(localized: "Helm, Spear & Aegis")
        case .asclepius: return String(localized: "Serpent Staff & Elixir")
        case .kronos: return String(localized: "Crown & Scythe")
        case .hermes: return String(localized: "Winged Helm & Caduceus")
        }
    }

    public var accentColor: Color {
        switch self {
        case .hercules: return HorizonTheme.goldAccent
        case .hades: return HorizonTheme.skyBlue
        case .hephaestus: return HorizonTheme.sandHorizon
        case .athena: return HorizonTheme.skyBlue
        case .asclepius: return HorizonTheme.okGreen
        case .kronos: return HorizonTheme.goldAccent
        case .hermes: return HorizonTheme.sandHorizon
        }
    }
}

/// Shared horizontal slot geometry so SpriteKit characters and SwiftUI hit targets stay aligned.
public enum GodGroundLayout {
    public static let horizontalInsetFraction: Double = 0.09
    public static let spriteBasePixelSize: CGFloat = 48
    public static let spriteDisplayScale: CGFloat = 3
    public static let spriteDisplaySize: CGFloat = spriteBasePixelSize * spriteDisplayScale // 144pt
    public static let spriteMaxDisplayHeight: CGFloat = 148
    public static let spriteMaxDisplayWidth: CGFloat = 158
    public static let pedestalOffsetFromBottom: CGFloat = 104

    /// Returns normalized X in `0.0...1.0` for the god's slot center.
    public static func normalizedCenterX(for god: MythGod) -> Double {
        let count = Double(MythGod.allCases.count)
        let span = 1.0 - (horizontalInsetFraction * 2.0)
        let step = span / max(1.0, count - 1.0)
        return horizontalInsetFraction + step * Double(god.slotNumber - 1)
    }

    /// Returns exact X coordinate inside a container of `width`.
    public static func centerX(for god: MythGod, inWidth width: CGFloat) -> CGFloat {
        width * CGFloat(normalizedCenterX(for: god))
    }
}
