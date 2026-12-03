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

Vulnerability classes that `reviewer-security` looks for in a diff at the high risk level, and that the security audit looks for in the whole project. Each class starts with its slug, which a finding copies into its `Class` line. The domain files of the `Domains:` line (`references/security/domains/`) add their classes, with the domains the project's `harness.md` declares.

- `excessive-permission` **Excessive permission.** The manifest gains a permission or a host that no feature in the diff uses.
- `host-content-executed` **Host content executed.** The plugin evaluates or injects as code a text read in the host (page, document, tool output).
- `command-injection` **Command built from input.** An argument or the content of a file enters a shell command without escaping.
- `plain-secret-storage` **Secret stored in plain text.** A token is stored in plain settings instead of the host's secret storage.
- `remote-code-load` **Code downloaded at runtime.** The plugin loads and runs remote code, outside the review of its store.
- `message-origin-trust` **Message trusted without its origin.** A `postMessage`, a runtime message or a hook input is acted on without checking which page, extension or process sent it.
- `path-traversal` **Path outside the expected folder.** A path from the input contains `..` or an absolute path, and the code reads or writes outside the target folder.

Domains: supply-chain

## Deliverable

The tag and the release are enough. No file is attached by default. If the host distributes the plugin through a registry or a marketplace, the project adds that publication to `release.yml`.

## Prerequisites

The host installed, in the minimum version the plugin declares, and the stack's toolchain.
