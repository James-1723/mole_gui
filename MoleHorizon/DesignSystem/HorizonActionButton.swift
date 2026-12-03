import SwiftUI

/// Explicit dark-mode Horizon button style so labels stay high-contrast in AppKit and ImageRenderer.
public struct HorizonActionButton: View {
    public enum Tone {
        case primary
        case secondary
        case danger
    }

    let title: String
    let systemImage: String?
    let tone: Tone
    let isDisabled: Bool
    let action: () -> Void

    public init(
        _ title: String,
        systemImage: String? = nil,
        tone: Tone = .secondary,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.tone = tone
        self.isDisabled = isDisabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(HorizonTheme.monoLabel(11, weight: .semibold))
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(borderColor, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1.0)
    }

    private var foregroundColor: Color {
        switch tone {
        case .primary: return HorizonTheme.deepNight
        case .secondary: return HorizonTheme.textPrimary
        case .danger: return HorizonTheme.alertCoral
        }
    }

    private var backgroundColor: Color {
        switch tone {
        case .primary: return HorizonTheme.skyBlue
        case .secondary: return HorizonTheme.cardElevatedBackground
        case .danger: return HorizonTheme.alertCoral.opacity(0.16)
        }
    }

    private var borderColor: Color {
        switch tone {
        case .primary: return HorizonTheme.skyBlue.opacity(0.85)
        case .secondary: return HorizonTheme.cardBorder
        case .danger: return HorizonTheme.alertCoral.opacity(0.45)
        }
    }
}
