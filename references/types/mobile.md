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

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **Excessive permission.** The application asks for a permission (location, contacts, storage) that no feature in the diff uses.
- **Plain local storage.** A token or personal data is stored outside the system keychain (Keychain, Keystore).
- **Unvalidated deep link.** An incoming link triggers an action or opens a protected screen without a check.
- **Unencrypted transport.** A request goes over HTTP, or certificate verification is disabled.
- **Secret in the binary.** A private key or an API secret is compiled into the application.

## Deliverable

This type has no default deliverable. The project writes the `deliverable` job in `release.yml`, which builds the mobile application it distributes. As long as the project has not written it, this job fails and the release is not created.

## Prerequisites

The stack's toolchain, the Android SDK (Android Studio) and an emulator. For iOS, a Mac with Xcode: a Windows or Linux machine cannot build for iOS.
