import Foundation

/// Administrator authorization for `mo` runs that include system-level items.
///
/// Mole refuses to run as root ("Run Mole without sudo; it requests administrator access when
/// needed"), so Mole Horizon must not elevate `mo` itself (e.g. via `osascript ... with
/// administrator privileges`). Instead it authorizes `sudo` inside a private pseudo-terminal
/// session created by `/usr/bin/script`, then runs `mo` as the current user in that same session
/// with stdin/stdout redirected away from the terminal:
///
/// * `mo` still sees a non-TTY stdin/stdout, so it stays in its non-interactive mode, and
/// * its internal `sudo -n` checks find the ticket cached for this session's terminal, so
///   system-level items are included.
///
/// The password is requested from the user only when `sudo` actually prompts (Touch ID may
/// satisfy it without a prompt), is written straight to the pseudo-terminal with echo disabled
/// by `sudo`, and is never logged or stored. The cached ticket is revoked when `mo` exits.
public enum PrivilegeRunner {
    /// Exit status of the wrapper when `sudo -v` fails or the user cancels authorization.
    public static let authorizationFailedExitCode: Int32 = 77

    /// Unique prompt passed to `sudo -p`, so the runner can recognise its own prompt.
    public static let promptMarker = "MOLEHORIZON_SUDO_PROMPT:"

    static let scriptURL = URL(fileURLWithPath: "/usr/bin/script")
    static let sudoPath = "/usr/bin/sudo"

    /// `/usr/bin/script` invocation that authorizes sudo on a fresh pty, then runs `mo`
    /// non-interactively with its output appended to `logURL`.
    ///
    /// Arguments are passed as positional parameters, never interpolated into the script.
    static func makeInvocation(moURL: URL, arguments: [String], logURL: URL) -> [String] {
        let wrapper = """
        log="$1"; shift
        \(sudoPath) -v -p '\(promptMarker)' || exit \(authorizationFailedExitCode)
        printf '%s\\n' '# administrator authorization granted' >>"$log"
        "$@" </dev/null >>"$log" 2>&1
        status=$?
        \(sudoPath) -k
        exit $status
        """
        return ["-q", "/dev/null", "/bin/sh", "-c", wrapper, "mole-horizon", logURL.path, moURL.path] + arguments
    }
}

/// Recognises `sudo` password prompts in the pseudo-terminal output stream.
public struct SudoPromptScanner: Sendable {
    public enum Prompt: Equatable, Sendable {
        /// Mole Horizon's own `sudo -v` prompt before `mo` starts.
        case authorization
        /// `sudo`'s default prompt, e.g. when Mole re-validates an expired ticket mid-run.
        case revalidation
    }

    private var buffer = ""
    private static let defaultPrompt = "Password:"

    public init() {}

    /// Feeds raw pty output and returns prompts that appeared, in order.
    public mutating func feed(_ text: String) -> [Prompt] {
        buffer += text
        var prompts: [Prompt] = []
        while true {
            let marker = buffer.range(of: PrivilegeRunner.promptMarker)
            let fallback = buffer.range(of: Self.defaultPrompt)
            switch (marker, fallback) {
            case let (m?, f?):
                if m.lowerBound <= f.lowerBound {
                    prompts.append(.authorization)
                    buffer.removeSubrange(buffer.startIndex..<m.upperBound)
                } else {
                    prompts.append(.revalidation)
                    buffer.removeSubrange(buffer.startIndex..<f.upperBound)
                }
            case let (m?, nil):
                prompts.append(.authorization)
                buffer.removeSubrange(buffer.startIndex..<m.upperBound)
            case let (nil, f?):
                prompts.append(.revalidation)
                buffer.removeSubrange(buffer.startIndex..<f.upperBound)
            case (nil, nil):
                // Keep only a tail long enough to complete a prompt split across reads.
                let keep = PrivilegeRunner.promptMarker.count
                if buffer.count > keep {
                    buffer = String(buffer.suffix(keep))
                }
                return prompts
            }
        }
    }
}
