import SwiftUI

/// Horizon telemetry data row: primary value on left, muted monospace detail in middle, percentage/metric on right.
public struct TelemetryRowView: View {
    let value: String
    let detail: String
    let trailing: String
    let trailingColor: Color
    let showDivider: Bool

    public init(
        value: String,
        detail: String,
        trailing: String,
        trailingColor: Color = HorizonTheme.textPrimary,
        showDivider: Bool = true
    ) {
        self.value = value
        self.detail = detail
        self.trailing = trailing
        self.trailingColor = trailingColor
        self.showDivider = showDivider
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(value)
                    .font(HorizonTheme.monoData(13, weight: .semibold))
                    .foregroundStyle(HorizonTheme.textPrimary)
                    .frame(minWidth: 110, alignment: .leading)

                Text(detail)
                    .font(HorizonTheme.monoLabel(12, weight: .regular))
                    .foregroundStyle(HorizonTheme.monoMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(trailing)
                    .font(HorizonTheme.monoData(13, weight: .semibold))
                    .foregroundStyle(trailingColor)
                    .monospacedDigit()
            }
            .padding(.vertical, 8)

            if showDivider {
                Rectangle()
                    .fill(HorizonTheme.hairline)
                    .frame(height: 1)
            }
        }
    }
}
