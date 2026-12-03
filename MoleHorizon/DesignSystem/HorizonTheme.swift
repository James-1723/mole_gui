import SwiftUI

/// Color palette and typographic tokens for the Horizon aesthetic.
public enum HorizonTheme {
    // MARK: - Core 4-Stop Horizon Palette
    public static let deepNight = Color(red: 0x0A / 255.0, green: 0x0D / 255.0, blue: 0x14 / 255.0)
    public static let midnightBlue = Color(red: 0x0C / 255.0, green: 0x3A / 255.0, blue: 0x78 / 255.0)
    public static let skyBlue = Color(red: 0x2F / 255.0, green: 0x8F / 255.0, blue: 0xD8 / 255.0)
    public static let sandHorizon = Color(red: 0xEF / 255.0, green: 0xC7 / 255.0, blue: 0x94 / 255.0)

    // MARK: - Surface & Semantic Tokens
    public static let cardBackground = Color(red: 0x0C / 255.0, green: 0x12 / 255.0, blue: 0x1E / 255.0).opacity(0.86)
    public static let cardElevatedBackground = Color(red: 0x12 / 255.0, green: 0x1B / 255.0, blue: 0x2D / 255.0).opacity(0.92)
    public static let cardBorder = Color.white.opacity(0.12)
    public static let hairline = Color.white.opacity(0.12)

    public static let textPrimary = Color.white.opacity(0.94)
    public static let textSecondary = Color(red: 0xA8 / 255.0, green: 0xBC / 255.0, blue: 0xD6 / 255.0)
    public static let monoMuted = Color(red: 0x8B / 255.0, green: 0xA1 / 255.0, blue: 0xBF / 255.0)

    public static let goldAccent = Color(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0)
    public static let okGreen = Color(red: 0x6E / 255.0, green: 0xE7 / 255.0, blue: 0xB7 / 255.0)
    public static let warnAmber = Color(red: 0xFB / 255.0, green: 0xBF / 255.0, blue: 0x24 / 255.0)
    public static let alertCoral = Color(red: 0xF8 / 255.0, green: 0x71 / 255.0, blue: 0x71 / 255.0)

    public static let horizonGradient = LinearGradient(
        stops: [
            .init(color: deepNight, location: 0.00),
            .init(color: midnightBlue, location: 0.33),
            .init(color: skyBlue, location: 0.67),
            .init(color: sandHorizon, location: 1.00),
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    // MARK: - Typography
    public static func monoLabel(_ size: CGFloat = 11, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    public static func monoData(_ size: CGFloat = 13, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    public static func displayTitle(_ size: CGFloat = 28, weight: Font.Weight = .light) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}
