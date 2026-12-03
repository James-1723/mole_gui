# Mole Horizon

A native macOS SwiftUI + SpriteKit pixel-art GUI for the [tw93/Mole](https://github.com/tw93/mole) (`mo`) CLI. Seven gods map to Mole's commands. Each god has its own constellations: preview, execute, whitelist/paths, and history.

| God | Command | In-app actions |
|---|---|---|
| Hercules | `mo clean` | Dry-run preview, execute, whitelist, history |
| Hades | `mo uninstall` | App list, dry-run preview, hand-off to Terminal |
| Hephaestus | `mo optimize` | Dry-run preview, execute, whitelist |
| Athena | `mo analyze` | Disk, folder, and volume analysis (read-only) |
| Asclepius | `mo status` | Live telemetry (read-only) |
| Kronos | `mo purge` | Dry-run preview, execute, scan paths |
| Hermes | `mo installer`, `mo slim` | Dry-run previews, hand-off to Terminal |

## Requirements

- macOS 14.0+. Release builds are Apple Silicon (arm64).
- Xcode 16+ / Swift 6 (strict concurrency).
- **Mole CLI v1.75.0+ installed locally.** Mole Horizon never installs it for you:

  ```bash
  brew install tw93/tap/mole
  ```

## Dependency on `mo`

Mole Horizon has no cleaning logic of its own. Every scan and every change is made by the `mo` binary:

- **Locating `mo`.** At launch the app looks in `/opt/homebrew/bin/mo`, `/usr/local/bin/mo`, and `PATH`. It shows the version from `mo --version`. If `mo` is missing, an onboarding screen explains how to install it.
- **Reading data.** Previews and telemetry use `mo`'s machine-readable output: `--json`, `--dry-run` text, and `status --watch` NDJSON.
- **Child process environment.** `mo` runs with `NO_COLOR=1`, `TERM=dumb`, and stdin set to `/dev/null`. The app also removes these variables before starting `mo`, because each one silently changes Mole's behaviour: `MOLE_DRY_RUN`, `MOLE_TEST_MODE`, `MOLE_TEST_NO_AUTH`, `MO_NO_OPLOG`, `MOLE_DELETE_MODE`, `MOLE_PURGE_YES`.
- **Shared configuration.** Whitelist and purge-path edits are written to the same plain-text files the CLI uses (`~/.config/mole/whitelist`, `whitelist_optimize`, `purge_paths`). The GUI and `mo … --whitelist` stay in sync.

## Why App Sandbox Is Disabled

`com.apple.security.app-sandbox` is set to `false` in `MoleHorizon/Resources/MoleHorizon.entitlements`, because a sandboxed app cannot do what Mole Horizon needs:

1. **Run an external Homebrew binary.** The sandbox does not allow running `/opt/homebrew/bin/mo`, a bash program that starts many system tools of its own.
2. **Read and write Mole's files outside the app container.** These are `~/.config/mole/` (whitelists and scan paths) and `~/Library/Logs/mole/` (`operations.log`, `deletions.log`). `mo` itself must also reach caches across `~/Library`.
3. **Authorize `sudo` in a pseudo-terminal.** This happens through `/usr/bin/script` (see below), and the sandbox does not allow it.

Because the app runs unsandboxed, the work `mo` does on disk is attributed to Mole Horizon. To let `mo clean` reach protected locations, grant **Full Disk Access** to Mole Horizon (System Settings → Privacy & Security). Without it, `mo` skips those items and reports them as skipped.

## Safety Model for Destructive Operations

Every command that changes the disk goes through four gates:

1. **Dry-run first.** Execute stays blocked until a `--dry-run` preview for that command has completed. After a real run the preview is discarded, so the next run needs a fresh preview.
2. **No partial selections that would mislead.** `mo clean`, `mo optimize`, and `mo purge --yes` act on every eligible item and cannot skip individual ones. If any item in the preview is unchecked, Execute is blocked with an explanation. To keep a path or task, add it to the whitelist or scan paths and preview again.
3. **Final confirmation dialog.** The dialog shows:
   - the exact command line;
   - **estimated space to free** and **item count**;
   - the full item list;
   - warnings for this command, for example "files are deleted permanently" or "`mo clean` also empties the Trash".

   The Execute button stays disabled until the user ticks an acknowledgement. It is never the default button, so pressing Return cannot trigger it. Esc cancels.
4. **Execution mode depends on what Mole allows:**

| Command | How it runs | Why |
|---|---|---|
| `mo clean` | In the app, non-interactive, with optional admin rights | Mole auto-confirms when there is no TTY |
| `mo optimize` | In the app, non-interactive, with optional admin rights | Same |
| `mo purge --yes` | In the app | `--yes` is Mole's documented unattended flag. It skips projects modified in the last 7 days and cloud-synced folders |
| `mo uninstall <exact names>` | **Opened in Terminal** | Mole refuses uninstall confirmation from non-terminal callers by design, so that no script can confirm an uninstall nobody reviewed. Mole Horizon respects that and does not fake a TTY. Removed files go to the Trash |
| `mo installer` | **Opened in Terminal** | Mole's installer selector is interactive only |

For a Terminal hand-off, Mole Horizon writes a one-off `.command` script and opens it in Terminal. Every argument is shell-quoted. Uninstall passes the exact `uninstall_name` values from `mo uninstall --list`, which avoids Mole's substring fallback. The script deletes itself after it runs. Mole then shows its own final review, where Enter confirms and ESC cancels.

### PrivilegeRunner: administrator access

Mole refuses to run as root, so the app never elevates `mo` itself (for example with `osascript … with administrator privileges`). When the user turns on **Include system-level items**:

1. `PrivilegeRunner` starts `/usr/bin/script`, which opens a private pseudo-terminal session, and runs `sudo -v` inside it with a unique prompt.
2. When `sudo` actually prompts, the app shows a native password sheet. The password goes straight to `sudo` on that terminal with echo off. It is **never stored or logged**. If Touch ID is set up for `sudo`, it may satisfy the prompt without a password.
3. `mo` then runs as the current user in the same session, with stdin and stdout redirected away from the terminal. It stays in non-interactive mode, and its internal `sudo -n` checks find this session's ticket.
4. After `mo` exits, the ticket is revoked with `sudo -k`. If the password is declined or wrong, `mo` never starts, and the run is recorded as failed with "nothing was changed".

Without admin rights, `mo` runs user-level items only and reports system items as skipped.

## Logs and History

- **Run transcripts.** Each in-app run writes its full stdout/stderr to `~/Library/Logs/MoleHorizon/<timestamp>-<command>-<id>.log`, with file mode 0600. Mole Horizon adds header and footer lines starting with `#`, covering the command, the confirmed item count and estimate, admin use, and the outcome. The live output panel streams this same file.
- **HistoryStore.** `~/Library/Application Support/MoleHorizon/execution-history.json` (mode 0600) keeps up to 500 records. Each record holds the command, arguments, start and end time, confirmed item count, estimated bytes, outcome (succeeded / failed / cancelled / handed off to Terminal), exit code, whether admin rights were used, Mole's closing summary line, and the log path.
- **History panel.** Every god's History constellation can switch between **Mole Horizon** records (with an "Open Log" button) and **mo history**, which is Mole's own `mo history --json` record of every run, including runs finished in Terminal.

## Localization

All UI strings live in `MoleHorizon/Resources/Localizable.xcstrings`. The source language is English, and Traditional Chinese (`zh-Hant`) is fully translated. Format-only keys, such as `%@ · %@`, are marked `shouldTranslate: false`. Constellation titles are looked up at runtime through `String.LocalizationValue(key)`. Xcode can't detect those uses, so don't delete them as stale.

## Build & Test

```bash
# Unit + integration tests (Debug)
xcodebuild test \
  -project MoleHorizon.xcodeproj \
  -scheme MoleHorizon \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DerivedData

# Apple Silicon release build
xcodebuild build \
  -project MoleHorizon.xcodeproj \
  -scheme MoleHorizon \
  -configuration Release \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DerivedData \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES
# → build/DerivedData/Build/Products/Release/MoleHorizon.app
```

The tests never run destructive `mo` commands. The execution runner is tested against a fake `mo` script. The privileged path is tested by declining the real `sudo` prompt, which checks that `mo` never starts without authorization.

The Release build is signed ad hoc ("Sign to Run Locally"). To distribute it, sign with a Developer ID certificate, enable the Hardened Runtime, and notarize.

### 60 fps verification

```bash
open -W -n build/DerivedData/Build/Products/Release/MoleHorizon.app \
  --args --fps-probe /tmp/mole-horizon-fps.json
```

The app measures real SpriteKit frame intervals in six phases (ground idle, ground hover, ascend, starfield idle, operation effects, descend). It writes per-phase statistics as JSON and quits. It never runs `mo` commands. The SpriteKit view is capped at 60 fps (`preferredFramesPerSecond = 60`).

Latest result: Release build, Apple Silicon, 2× Retina, 120 Hz display, 1120×760 window.

| Phase | Avg fps | p99 frame | Frames > 25 ms |
|---|---|---|---|
| ground-idle | 60.0 | 17.6 ms | 0 |
| ground-hover | 60.0 | 17.5 ms | 0 |
| ascend-transition | 59.6 | 17.6 ms | 1 |
| starfield-idle | 60.0 | 17.5 ms | 0 |
| operation-running-effects | 60.0 | 17.6 ms | 0 |
| descend-transition | 59.6 | 17.5 ms | 1 |

Each camera transition drops a single frame (33 ms) at its first frame. That is when the SwiftUI overlay switches between the ground and starfield layouts.
