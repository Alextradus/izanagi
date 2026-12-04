# Engine: Bevy

Bevy, in Rust. Read together with `references/types/game.md` and `references/languages/rust.md`.

## Stack

The component has the stack `rust`, from `templates/rust/`. Bevy is a dependency in `Cargo.toml`, pinned by `Cargo.lock` like any crate.

## Verification

- Format, lint and audit: those of the Rust stack (`cargo fmt --check`, `cargo clippy`, `cargo audit`).
- Unit: the rules and the state outside the ECS, in plain functions, with `cargo test`.
- Integration: the app without a window. The test builds an `App` with `MinimalPlugins` and the game's own plugins, inserts a fixed seed, calls `app.update()` a fixed number of times, then reads the resources and the components of the final state. `MinimalPlugins` has no renderer and no window, so the test runs in the CI.
- Functional: the game binary run with arguments outside play, as `references/types/game.md` says, in `tests/functional_*.rs` with the `functional` feature.

## Export

`cargo build --release` builds the binary. The game reads its `assets/` folder next to the binary, so the archive holds both. The `deliverable` job of `release.yml` stays to write. A recipe: one job per target system, `cargo build --release --target <triple>`, then an archive of the binary and `assets/`. A web build goes through `wasm32-unknown-unknown` and `wasm-bindgen`.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/bevy.txt`. Scenes in `.scn.ron` and other RON files are text and stay out of LFS.

## MCP

Checked on 2026-12-04. No server is official.

- `bevy_brp_mcp` (https://github.com/natepiano/bevy_brp), community. Starts a Bevy app, then reads and changes its entities and resources while it runs, over the Bevy Remote Protocol. The game needs `bevy::remote::RemotePlugin` and the `bevy_remote` feature, in a debug build only. Install: `cargo install bevy_brp_mcp`.

## Prerequisites

- The Rust toolchain of the Rust stack.
- On Linux, the development packages of ALSA and udev (`libasound2-dev`, `libudev-dev` on Debian and Ubuntu). The CI installs them before `cargo build`.

## CODING_STANDARDS.md sections

- **System order left to the scheduler.** Two systems read and write the same resource or component with no `.before`, `.after` or `.chain`, and the result changes from one run to the next.
- **Game rule in `Update`.** A rule that must run at a fixed rate (physics, a timer of the rules) runs in `Update` instead of `FixedUpdate`, and depends on the frame rate.
