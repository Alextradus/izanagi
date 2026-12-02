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

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **Bridge too wide.** The web layer of a Tauri or Electron application gains access to the file system or to commands that no feature uses, or `nodeIntegration` is enabled.
- **Remote content in the window.** A page loaded from the network gets the application's rights.
- **Plain local storage.** A token or personal data is written to a settings file rather than to the system keychain.
- **Command built from input.** A file name or typed text enters a system command without escaping.
- **Unverified update.** The application downloads and runs an update without checking its signature.

## Deliverable

This type has no default deliverable. The project writes the `deliverable` job in `release.yml`, which builds the installable application it distributes. As long as the project has not written it, this job fails and the release is not created.

## Prerequisites

The stack's toolchain, plus the system libraries of the GUI framework (WebView2 and C++ tools on Windows, `libwebkit2gtk` on Linux for Tauri).
