# Type: mobile

An application for phone or tablet (React Native, Flutter, Kotlin, Swift).

## Test layers

- Unit: the logic (`vitest` or Jest for React Native, `flutter test`, JUnit).
- Integration: the modules with their real dependencies (local storage, HTTP client against a local server), outside the emulator, with the same tools.
- Functional: not applicable by default, the manual test stands in for it. Interface tests on an emulator or simulator (Maestro, Detox, `flutter drive`) are added later, if the CI provides the emulator.

## Default manual test

Run the application on an emulator or a plugged-in device (`npx expo start`, `flutter run`), by hand.

## CODING_STANDARDS.md sections

- **State lost in the background.** The application forgets its state when the system suspends or kills it.
- **Offline behaviour.** A screen crashes or stays empty without network.
- **Permission denied.** A denied camera, location or notification permission breaks the flow instead of degrading it.

## Security

Vulnerability classes that `reviewer-security` looks for in a diff at the high risk level, and that the security audit looks for in the whole project. Each class starts with its slug, which a finding copies into its `Class` line. The domain files of the `Domains:` line (`references/security/domains/`) add their classes, with the domains the project's `harness.md` declares.

- `excessive-permission` **Excessive permission.** The manifest gains a permission or a host that no feature in the diff uses.
- `plain-local-storage` **Plain local storage.** A token or personal data is stored in a settings file or plain storage rather than in the system keychain.
- `deep-link-action` **Unvalidated deep link.** A custom scheme or a file association triggers an action or opens a protected view without a check.
- `unencrypted-transport` **Unencrypted transport.** A request goes over HTTP, or certificate verification is disabled.
- `secret-in-build` **Secret in the shipped build.** A private key or an API secret enters the files shipped to users (bundle, binary, game files).
- `exported-component` **Exported component.** An activity, a service, a receiver or a content provider is exported to other applications without a permission that restricts who calls it.
- `webview-bridge` **WebView bridge open to any page.** A JavaScript interface or a message handler of a WebView answers pages from any origin, or file access is enabled.

Domains: supply-chain, auth-sessions

## Deliverable

This type has no default deliverable. The project writes the `deliverable` job in `release.yml`, which builds the mobile application it distributes. As long as the project has not written it, this job fails and the release is not created.

## Prerequisites

The stack's toolchain, the Android SDK (Android Studio) and an emulator. For iOS, a Mac with Xcode: a Windows or Linux machine cannot build for iOS.
