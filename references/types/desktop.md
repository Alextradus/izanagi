# Type: desktop

A desktop application (Tauri, Electron, Qt, egui, WPF).

## Test layers

- Unit: the logic, outside the interface (`cargo test`, `vitest`, `pytest`).
- Integration: the modules with their real dependencies (files, local database), outside the window (`cargo test` in `tests/`, `vitest`, `pytest`).
- Functional: not applicable by default, the manual test stands in for it. A project that wants to drive the real window adds it later (Playwright for Electron, `tauri-driver` for Tauri). These tests need a display, and on Linux the CI uses `xvfb-run`.

## Default manual test

Run the application in development mode (`npm run tauri dev`, `npm start`, `cargo run`) on each target system, by hand.

## CODING_STANDARDS.md sections

- **Data lost on close.** Closing the window or a crash loses unsaved work.
- **Gap between systems.** A path, a line separator or a font behaves differently on Windows, Linux and macOS.
- **Blocking call on the UI thread.** A long operation freezes the window.

## Security

Vulnerability classes that `reviewer-security` looks for in a diff at the high risk level, and that the security audit looks for in the whole project. Each class starts with its slug, which a finding copies into its `Class` line. The domain files of the `Domains:` line (`references/security/domains/`) add their classes, with the domains the project's `harness.md` declares.

- `bridge-too-wide` **Bridge too wide.** The web layer of a Tauri or Electron application gains access to the file system or to commands that no feature uses, or `nodeIntegration` is enabled.
- `remote-content-privileged` **Remote content in the window.** A page loaded from the network, or a link the application follows, gets the application's rights.
- `deep-link-action` **Unvalidated deep link.** A custom scheme or a file association triggers an action or opens a protected view without a check.
- `plain-local-storage` **Plain local storage.** A token or personal data is stored in a settings file or plain storage rather than in the system keychain.
- `command-injection` **Command built from input.** An argument or the content of a file enters a shell command without escaping.
- `ipc-peer-unchecked` **Local channel without peer check.** A local socket, a named pipe or a local HTTP port accepts commands from any process of the machine, or from a web page, without checking who calls.
- `privileged-helper` **Privileged helper as confused deputy.** A helper running with higher rights does what the unprivileged application asks without checking that the user may.

Domains: supply-chain

## Deliverable

This type has no default deliverable. The project writes the `deliverable` job in `release.yml`, which builds the installable application it distributes. As long as the project has not written it, this job fails and the release is not created.

## Prerequisites

The stack's toolchain, plus the system libraries of the GUI framework (WebView2 and C++ tools on Windows, `libwebkit2gtk` on Linux for Tauri).
