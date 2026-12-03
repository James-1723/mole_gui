import SwiftUI

/// Application settings scene (Cmd+,).
public struct SettingsView: View {
    @AppStorage("statusRefreshInterval") private var refreshInterval: Int = 1
    @AppStorage("preferReducedMotion") private var preferReducedMotion: Bool = false
    let cliPath: String
    let cliVersion: String

    public init(cliPath: String, cliVersion: String) {
        self.cliPath = cliPath
        self.cliVersion = cliVersion
    }

    public var body: some View {
        Form {
            Picker(String(localized: "Status Refresh Interval"), selection: $refreshInterval) {
                Text("1s").tag(1)
                Text("2s").tag(2)
                Text("5s").tag(5)
            }
            .pickerStyle(.segmented)

            Toggle(String(localized: "Reduce Motion (Crossfade)"), isOn: $preferReducedMotion)

            LabeledContent("mo Binary") {
                Text(cliPath)
                    .font(HorizonTheme.monoLabel(12))
                    .textSelection(.enabled)
            }

            LabeledContent("Mole Version") {
                Text(cliVersion)
                    .font(HorizonTheme.monoLabel(12))
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
