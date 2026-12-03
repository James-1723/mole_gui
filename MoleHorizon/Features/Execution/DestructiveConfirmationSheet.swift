import SwiftUI

/// Final confirmation before any destructive `mo` command: shows the estimated space to free,
/// the number of items, the full item list and command-specific warnings. Execution stays
/// disabled until the user explicitly acknowledges the plan; Return never confirms.
public struct DestructiveConfirmationSheet: View {
    let plan: DestructiveExecutionPlan
    let onCancel: () -> Void
    let onConfirm: (_ useAdministrator: Bool) -> Void

    @State private var acknowledged = false
    @State private var useAdministrator = false

    public init(
        plan: DestructiveExecutionPlan,
        onCancel: @escaping () -> Void,
        onConfirm: @escaping (_ useAdministrator: Bool) -> Void
    ) {
        self.plan = plan
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            statTiles
            itemList
            warningList

            if plan.supportsAdministrator {
                Toggle(isOn: $useAdministrator) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Include system-level items"))
                            .font(HorizonTheme.monoLabel(12, weight: .semibold))
                            .foregroundStyle(HorizonTheme.textPrimary)
                        Text(String(localized: "Asks for your administrator password. Mole itself still runs as you, never as root."))
                            .font(HorizonTheme.monoLabel(11, weight: .regular))
                            .foregroundStyle(HorizonTheme.monoMuted)
                    }
                }
                .toggleStyle(.switch)
            }

            Toggle(isOn: $acknowledged) {
                Text(acknowledgementText)
                    .font(HorizonTheme.monoLabel(12, weight: .semibold))
                    .foregroundStyle(HorizonTheme.textPrimary)
            }
            .toggleStyle(.checkbox)

            HStack {
                Spacer()
                Button(String(localized: "Cancel"), role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(role: .destructive) {
                    onConfirm(useAdministrator)
                } label: {
                    Text(confirmButtonTitle)
                }
                .disabled(!acknowledged)
            }
        }
        .padding(24)
        .frame(width: 560)
        .background(HorizonTheme.deepNight)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 26))
                .foregroundStyle(HorizonTheme.warnAmber)
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Confirm: \(plan.operation.localizedTitle)"))
                    .font(HorizonTheme.displayTitle(22, weight: .regular))
                    .foregroundStyle(HorizonTheme.textPrimary)
                Text(plan.commandLine)
                    .font(HorizonTheme.monoLabel(12))
                    .foregroundStyle(HorizonTheme.goldAccent)
                    .textSelection(.enabled)
            }
        }
    }

    private var statTiles: some View {
        HStack(spacing: 12) {
            statTile(
                title: String(localized: "Estimated space to free"),
                value: plan.estimatedSpaceText,
                accent: HorizonTheme.goldAccent
            )
            statTile(
                title: String(localized: "Items"),
                value: "\(plan.itemCount)",
                accent: HorizonTheme.skyBlue
            )
        }
    }

    private func statTile(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(HorizonTheme.monoLabel(11))
                .foregroundStyle(HorizonTheme.monoMuted)
            Text(value)
                .font(HorizonTheme.monoData(24, weight: .semibold))
                .foregroundStyle(accent)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(HorizonTheme.cardElevatedBackground)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
        )
        .accessibilityElement(children: .combine)
    }

    private var itemList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(plan.items.enumerated()), id: \.element.id) { index, item in
                    TelemetryRowView(
                        value: item.title,
                        detail: item.detail,
                        trailing: item.sizeText ?? "",
                        trailingColor: HorizonTheme.goldAccent,
                        showDivider: index < plan.items.count - 1
                    )
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(maxHeight: 220)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(HorizonTheme.cardBackground)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(HorizonTheme.cardBorder, lineWidth: 1))
        )
    }

    private var warningList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(plan.warnings, id: \.self) { warning in
                Label {
                    Text(warning)
                        .font(HorizonTheme.monoLabel(11, weight: .regular))
                        .foregroundStyle(HorizonTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                        .foregroundStyle(HorizonTheme.warnAmber)
                }
            }
        }
    }

    private var acknowledgementText: String {
        switch plan.mode {
        case .inApp:
            return String(localized: "I reviewed the list above and understand this cannot be undone.")
        case .terminalHandoff:
            return String(localized: "I reviewed the list above and will confirm the final step in Terminal.")
        }
    }

    private var confirmButtonTitle: String {
        switch plan.mode {
        case .inApp:
            return String(localized: "Execute \(plan.itemCount) Items")
        case .terminalHandoff:
            return String(localized: "Continue in Terminal")
        }
    }
}

/// Native password prompt shown only when `sudo` asks for it during a privileged run.
public struct AdministratorPasswordSheet: View {
    let request: ExecutionViewModel.PasswordRequest
    let onSubmit: (String) -> Void
    let onCancel: () -> Void

    @State private var password = ""
    @FocusState private var isFocused: Bool

    public init(
        request: ExecutionViewModel.PasswordRequest,
        onSubmit: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.request = request
        self.onSubmit = onSubmit
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 26))
                    .foregroundStyle(HorizonTheme.skyBlue)
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Administrator Access"))
                        .font(HorizonTheme.displayTitle(20, weight: .regular))
                        .foregroundStyle(HorizonTheme.textPrimary)
                    Text(String(localized: "Enter your macOS login password so mo can include system-level items. It is passed directly to sudo and never stored or logged."))
                        .font(HorizonTheme.monoLabel(11, weight: .regular))
                        .foregroundStyle(HorizonTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if request.attempt > 1 {
                Text(String(localized: "Incorrect password, try again."))
                    .font(HorizonTheme.monoLabel(12, weight: .semibold))
                    .foregroundStyle(HorizonTheme.alertCoral)
            }

            SecureField(String(localized: "Password"), text: $password)
                .textFieldStyle(.roundedBorder)
                .focused($isFocused)
                .onSubmit(submit)

            HStack {
                Spacer()
                Button(String(localized: "Cancel"), role: .cancel) {
                    password = ""
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)
                Button(String(localized: "Authorize"), action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(password.isEmpty)
            }
        }
        .padding(24)
        .frame(width: 420)
        .background(HorizonTheme.deepNight)
        .preferredColorScheme(.dark)
        .onAppear { isFocused = true }
        .onDisappear { password = "" }
    }

    private func submit() {
        guard !password.isEmpty else { return }
        let value = password
        password = ""
        onSubmit(value)
    }
}
