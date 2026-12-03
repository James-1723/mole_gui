import AppKit
import SwiftUI

/// Onboarding screen displayed when `mo` is not found locally. Never auto-installs.
public struct MoleMissingView: View {
    let searchedPaths: [String]
    let isRechecking: Bool
    let onRecheck: () -> Void

    @State private var didCopyCommand = false

    private let installCommand = "brew install tw93/tap/mole"

    public init(
        searchedPaths: [String],
        isRechecking: Bool,
        onRecheck: @escaping () -> Void
    ) {
        self.searchedPaths = searchedPaths
        self.isRechecking = isRechecking
        self.onRecheck = onRecheck
    }

    public var body: some View {
        VStack(spacing: 24) {
            FolderCardView(tabTitle: String(localized: "Mole CLI Not Found"), accentColor: HorizonTheme.warnAmber) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(String(localized: "Mole CLI Not Found"))
                        .font(HorizonTheme.displayTitle(28, weight: .light))
                        .foregroundStyle(HorizonTheme.textPrimary)

                    Text(String(localized: "Mole Horizon requires the local `mo` CLI to inspect and maintain your Mac. It will never install tools automatically."))
                        .font(.body)
                        .foregroundStyle(HorizonTheme.textSecondary)

                    Text(String(localized: "Install Mole CLI via Homebrew in Terminal, then click Re-check Installation."))
                        .font(HorizonTheme.monoLabel(12))
                        .foregroundStyle(HorizonTheme.monoMuted)

                    HStack(spacing: 12) {
                        Text(installCommand)
                            .font(HorizonTheme.monoData(14, weight: .semibold))
                            .foregroundStyle(HorizonTheme.goldAccent)
                            .textSelection(.enabled)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(HorizonTheme.deepNight.opacity(0.85))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(HorizonTheme.cardBorder, lineWidth: 1)
                                    )
                            )

                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(installCommand, forType: .string)
                            didCopyCommand = true
                        } label: {
                            Label(
                                didCopyCommand
                                    ? String(localized: "Copied!")
                                    : String(localized: "Copy Command"),
                                systemImage: didCopyCommand ? "checkmark" : "doc.on.doc"
                            )
                            .font(HorizonTheme.monoLabel(12, weight: .semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HorizonTheme.skyBlue)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(String(localized: "Checked Paths").uppercased())
                            .font(HorizonTheme.monoLabel(10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(HorizonTheme.monoMuted)

                        ForEach(searchedPaths, id: \.self) { path in
                            Text("• \(path)")
                                .font(HorizonTheme.monoLabel(11))
                                .foregroundStyle(HorizonTheme.textSecondary)
                        }
                    }

                    HStack {
                        Spacer()
                        Button(action: onRecheck) {
                            HStack(spacing: 8) {
                                if isRechecking {
                                    ProgressView()
                                        .controlSize(.small)
                                }
                                Text(String(localized: "Re-check Installation"))
                                    .font(HorizonTheme.monoLabel(12, weight: .semibold))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HorizonTheme.goldAccent)
                        .foregroundStyle(HorizonTheme.deepNight)
                        .disabled(isRechecking)
                    }
                }
            }
            .frame(maxWidth: 640)
        }
        .padding(32)
    }
}
