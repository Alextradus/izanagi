# Type: game

A video game (home-made engine, Bevy, Godot, Unity, Phaser).

Each engine has its own sheet in `references/engines/` (stack, verification, export, Git LFS, MCP servers, its own failure classes), and each third-party tool has one in `references/tools/`. This sheet holds what every game shares.

## Framing questions

`izanagi:brainstorming` and `izanagi:grilling` cover each of these questions that the request, the spec or the GDD (`gdd` key of `.izanagi/config.env`) does not already answer. The answers go into the GDD, from `templates/game/gdd.md`.

- **Feedback to the player.** For each action of the player: how they see or hear that the input was received, that it succeeded, and that it failed, and how long each feedback takes after the input. An action without feedback is a gap, even when the rules are right.
- **Controls.** The devices (keyboard, mouse, gamepad, touch), the default binding of each action, and whether the player can remap them.
- **Camera.** What the camera follows, who moves it, and what the player must always see.
- **Difficulty.** How the player fails, what failing costs them, and how the game gets harder over time. Whether there are difficulty levels.
- **Save.** What is saved, when (checkpoints, any time, never), and what happens to a save from an older version of the game.
- **Accessibility.** Subtitles, colour-blind modes, remapping, reduced motion, text size, and which of them the first version has.
- **Platforms and frame rate.** The target systems and devices, the frame rate aimed at, and the smallest machine the game must run on.
- **Size of the assets.** The expected total size of the assets (models, textures, sounds, music). It decides the Git LFS setup and its cost: GitHub Free gives 10 GiB of LFS storage and 10 GiB of LFS bandwidth per month (checked on 2026-12-04 on https://docs.github.com/en/billing/concepts/product-billing/git-lfs), and each clone or CI run that downloads the files uses bandwidth.

## Test layers

- Unit: the rules, the score and the movements, without rendering (`cargo test`, `vitest`, `pytest`).
- Integration: the game loop without a window for N frames, with a fixed random seed. The test checks the final state, with the same tools.
- Functional: the game binary run by the test, through its inputs outside play: `--version`, `--help`, a level, a song or a save passed as an argument, valid or not. The test checks the exit code, stdout, stderr and the written files, without opening a window (`assert_cmd` in Rust, `execa` with vitest, `subprocess` with pytest). In Rust, these tests go in `tests/functional_*.rs`, with the `functional` feature: a test in `tests/` that runs the binary belongs to this layer, not to integration. A game with a headless mode driven by an input file (`--headless --inputs game.txt`, which writes the final state) also writes its acceptance scenarios there.
- What the functional layer does not cross, actual play, rendering and game feel, stays with the manual test. A slice whose visible behaviour can only be seen by playing has no `**Acceptance:**` line, and the plan says why.
- No check depends on an MCP server, nor on Blender or Aseprite: `check.sh` and the CI never start one. An agent may use a server to look at the game while it works, but a test it writes runs without it.

## Default manual test

Start the game (`cargo run`, `npm run dev`) and play a full game, by hand. Rendering and game feel are not tested by script.

## CODING_STANDARDS.md sections

- **Frame-rate dependency.** A speed or a duration varies with frames per second instead of elapsed time.
- **Non-reproducible randomness.** A bug depends on a draw that cannot be replayed, for lack of a seed.
- **Corrupted save.** A crash during writing or a format change makes the save unreadable.
- **Feedback missing for an action.** An input or an outcome the player cannot see or hear: the rules run, the screen and the sound do not change.
- **Logic tied to rendering.** The rules read a node, a sprite or a frame instead of the game state, so no test can reach them without rendering.
- **Asset path the export does not produce.** The code loads an asset by a path that no export writes, and the game fails only once built.

The engine sheet of the project adds its own classes.

## Security

Vulnerability classes that `reviewer-security` looks for in a diff at the high risk level, and that the security audit looks for in the whole project. Each class starts with its slug, which a finding copies into its `Class` line. The domain files of the `Domains:` line (`references/security/domains/`) add their classes, with the domains the project's `harness.md` declares.

- `trusting-the-client` **Trusting the client.** In multiplayer, the server accepts a position, a score or an inventory sent by the client without recomputing it.
- `unsafe-player-file` **Player file loaded without checks.** A save or a mod provided by the player is deserialized through a format that runs code, or writes outside the game folder.
- `mod-without-sandbox` **Mod script without a sandbox.** A third-party script reaches the file system or the network.
- `secret-in-build` **Secret in the shipped build.** A private key or an API secret enters the files shipped to users (bundle, binary, game files).
- `unauthenticated-game-server` **Game server action without identity.** A server message changes another player's state (account, inventory, match) without checking which player sent it.
- `editor-code-unknown-source` **Editor code from an unknown source.** An addon or an asset pack from an unknown source runs code in the editor (a Godot `@tool` script, a Unity editor script) as soon as the project opens.
- `mcp-server-unpinned` **MCP server without a pinned version.** The project's `.mcp.json` adds a server that `npx` or `uvx` fetches at its latest version, so each start can run new code.

Domains: supply-chain, resource-exhaustion

## Deliverable

This type has no default deliverable. The project writes the `deliverable` job in `release.yml`, which builds the game it distributes. As long as the project has not written it, this job fails and the release is not created.

## Prerequisites

The stack's toolchain, a GPU or a software driver for rendering, and the engine's editor if there is one (Godot, Unity).
