import SwiftUI

/// Top Horizon HUD bar with left monospace metadata label and right page indicator.
public struct HUDHeaderView: View {
    let leftLabel: String
    let rightLabel: String

    public init(leftLabel: String, rightLabel: String) {
        self.leftLabel = leftLabel
        self.rightLabel = rightLabel
    }

    public var body: some View {
        HStack(alignment: .center) {
            Text(leftLabel)
                .font(HorizonTheme.monoLabel(11, weight: .semibold))
                .tracking(1.6)
                .foregroundStyle(HorizonTheme.textSecondary)

            Spacer()

            Text(rightLabel)
                .font(HorizonTheme.monoLabel(11, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(HorizonTheme.goldAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(HorizonTheme.cardBackground)
                        .overlay(Capsule().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                )
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }
}
