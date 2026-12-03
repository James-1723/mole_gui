import SwiftUI

/// Phase 1 Horizon 4-stop vertical gradient backdrop.
/// Phase 2 upgrades this into the 2px Ordered Dither long scrollable canvas.
public struct HorizonBackdropView: View {
    public init() {}

    public var body: some View {
        ZStack {
            HorizonTheme.horizonGradient

            // Subtle dark scrim in the middle-lower area to preserve high contrast for Phase 1 cards.
            LinearGradient(
                colors: [
                    HorizonTheme.deepNight.opacity(0.20),
                    HorizonTheme.deepNight.opacity(0.32),
                    HorizonTheme.deepNight.opacity(0.55),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}
