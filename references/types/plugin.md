# Type: plugin

A plugin or extension of a host: editor, browser, command-line tool, application.

## Test layers

- Unit: the logic, outside the host (`vitest`, `pytest`, `cargo test`).
- Integration: the plugin against a simulated host, or against the real host if the host allows it (`@vscode/test-electron` for VS Code, `claude plugin validate .` for a Claude Code plugin).
- Functional: not applicable by default. The manual test in the host stands in for it.

## Default manual test

Load the plugin in development mode in the host (F5 in VS Code, "Load unpacked" in Chrome, `claude --plugin-dir .`) and trigger each feature.

## CODING_STANDARDS.md sections

- **Unsupported host version.** The plugin relies on an API missing from a host version it claims to support.
- **Inconsistent manifest.** The manifest announces a command, a permission or a file that the code does not provide, or the reverse.
- **Excessive permission.** The plugin asks for more access than its features use.

## Security

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **Excessive permission.** The manifest gains a permission or a host that no feature in the diff uses.
- **Host content executed.** The plugin evaluates or injects as code a text read in the host (page, document, tool output).
- **Command built from input.** Host data enters a system command without escaping.
- **Secret stored in plain text.** A token is stored in plain settings instead of the host's secret storage.
- **Code downloaded at runtime.** The plugin loads and runs remote code, outside the review of its store.

## Deliverable

The tag and the release are enough. No file is attached by default. If the host distributes the plugin through a registry or a marketplace, the project adds that publication to `release.yml`.

## Prerequisites

The host installed, in the minimum version the plugin declares, and the stack's toolchain.
