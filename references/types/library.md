# Type: library

A library published for other developers (crate, npm package, PyPI package).

## Test layers

- Unit: each public function (`cargo test`, `vitest`, `pytest`).
- Integration: the public API from outside the package, like a client, without access to private items (`tests/` in Rust, doctests, an example project).
- Functional: not applicable. A library is not run, and the integration layer already tests what the client touches.

## Default manual test

Write a short trial program that imports the library, from a folder next to the project, and run it.

## CODING_STANDARDS.md sections

- **Public API break.** A rename or a changed signature breaks clients without a major version change.
- **Undocumented panic or exception.** A public function crashes on valid input or does not announce its errors.
- **Needless dependency.** The package forces a heavy dependency on its clients for a marginal use.

## Security

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **Unsafe default.** A public function disables a check by default (TLS certificate, escaping, size limit).
- **Unbounded input.** A public function accepts input without a size or depth limit, and a caller can exhaust memory or CPU.
- **Unsafe deserialization.** The library loads data through a format that runs code.
- **Dependency added without need.** The diff adds a dependency that every client will inherit, for a marginal use.
- **Install script.** The package gains a script run at install time (`postinstall`, a `build.rs` that downloads).

## Deliverable

The release publishes the library's package on its registry: crates.io for Rust, npm for TypeScript, PyPI for Python. For another stack, `release.yml` gets a `publish-<component>` job to write, which fails as long as the project has not written it.

Publishing on a registry goes through trusted publishing, without a token stored as a secret. Only the user can configure it, on the registry. The `wizard` skill guides this setup, to be done before the first tag.

## Prerequisites

The stack's toolchain. To publish: an account on the registry (crates.io, npm, PyPI). `init` publishes nothing.
