import SwiftUI

/// Dark translucent "folder" card with an upper tab ear, swatch chips, and thin border.
public struct FolderCardView<HeaderAccessory: View, Content: View>: View {
    let tabTitle: String
    let accentColor: Color
    private let headerAccessory: HeaderAccessory
    private let content: Content

    public init(
        tabTitle: String,
        accentColor: Color = HorizonTheme.skyBlue,
        @ViewBuilder headerAccessory: () -> HeaderAccessory,
        @ViewBuilder content: () -> Content
    ) {
        self.tabTitle = tabTitle
        self.accentColor = accentColor
        self.headerAccessory = headerAccessory()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Folder tab ear
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(accentColor)
                        .frame(width: 8, height: 8)

                    Text(tabTitle.uppercased())
                        .font(HorizonTheme.monoLabel(11, weight: .semibold))
                        .tracking(1.3)
                        .foregroundStyle(HorizonTheme.textPrimary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 10,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 10
                    )
                    .fill(HorizonTheme.cardBackground)
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 10,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: 10
                        )
                        .stroke(HorizonTheme.cardBorder, lineWidth: 1)
                    )
                )

                Spacer()

                // Horizon 4-color swatch bar signature
                HStack(spacing: 4) {
                    swatchChip(HorizonTheme.deepNight)
                    swatchChip(HorizonTheme.midnightBlue)
                    swatchChip(HorizonTheme.skyBlue)
                    swatchChip(HorizonTheme.sandHorizon)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(HorizonTheme.deepNight.opacity(0.65))
                        .overlay(Capsule().stroke(HorizonTheme.cardBorder, lineWidth: 1))
                )

                headerAccessory
            }

            // Card body
            VStack(alignment: .leading, spacing: 14) {
                content
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 14,
                    bottomTrailingRadius: 14,
                    topTrailingRadius: 14
                )
                .fill(HorizonTheme.cardBackground)
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: 14,
                        bottomTrailingRadius: 14,
                        topTrailingRadius: 14
                    )
                    .stroke(HorizonTheme.cardBorder, lineWidth: 1)
                )
                .shadow(color: HorizonTheme.deepNight.opacity(0.45), radius: 14, x: 0, y: 8)
            )
        }
    }

    private func swatchChip(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(color)
            .frame(width: 8, height: 8)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.white.opacity(0.18), lineWidth: 0.5))
    }
}

extension FolderCardView where HeaderAccessory == EmptyView {
    public init(
        tabTitle: String,
        accentColor: Color = HorizonTheme.skyBlue,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            tabTitle: tabTitle,
            accentColor: accentColor,
            headerAccessory: { EmptyView() },
            content: content
        )
    }
}
