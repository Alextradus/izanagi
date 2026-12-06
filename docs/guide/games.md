# Games

A project of type `game` (`- **Type**: game.` in `docs/agents/harness.md`) gets a game design document, an engine, third-party tools with a checked asset pipeline, Git LFS, and a list of MCP servers its agents can use. A project of another type gets none of it. The rules every game shares are in [`references/types/game.md`](../../references/types/game.md); each engine and tool has its own sheet.

## The game design document

The GDD is one living file, `docs/gdd.md` by default. The `gdd` key of `.izanagi/config.env` holds its path. It starts from [`templates/game/gdd.md`](../../templates/game/gdd.md), whose sections are the vision and pillars, the game loop, mechanics and controls, content and progression, art and sound, platforms, performance and accessibility, and what is out of the game.

- **First framing.** `izanagi:brainstorming` goes through the GDD's sections with you, writes `docs/gdd.md` and has you approve it, then writes the milestone's spec.
- **Framing questions.** The game sheet lists questions on feedback to the player, controls, camera, difficulty, save, accessibility, platforms and frame rate, and the size of the assets. `brainstorming` and `grilling` ask each one the request, the spec or the GDD does not answer yet.
- **Each milestone.** The spec has a `**GDD:**` line naming the sections the milestone delivers or changes. `grilling` reads the pillars and says when a decision goes against one. The milestone review passes those sections to the Spec reviewer, and at closing `milestone` checks with you that the GDD describes the game as merged, then commits it.
- **Playtest lines.** A slice whose behaviour can only be seen by playing has a `**Playtest:**` line instead of `**Acceptance:**`: the actions to perform, and the feedback expected for each, taken from the GDD's controls table. The slice PR copies it, and the targeted test goes through it with you. See [Tests](tests.md).

## Engines

`init` asks for the engine of a game, among the sheets of [`references/engines/`](../../references/engines/) and `none` for a home-made engine. The answer goes in a `- **Engine**: <engine>.` line of `harness.md` and gives the component's stack.

| Engine | Stack | What Izanagi provides |
|---|---|---|
| `godot` | `godot` | a full stack in GDScript: GUT tests, gdtoolkit format and lint, a CI that downloads the pinned Godot from the official releases and checks its SHA-512, and an export at release. `init` creates the project in an empty folder, with the GUT version that runs on its Godot version and an `export_presets.cfg` for Linux and Windows |
| `bevy` | `rust` | the Rust stack, plus integration tests that run the app without a window (`MinimalPlugins`) |
| `phaser` | `typescript` | the TypeScript stack, plus a functional layer through Playwright that checks the game starts without a console error |
| `unity` | `unity` | the sheet only: `init` writes a `# TO WRITE` section with the commands of the sheet |
| `unreal` | `unreal` | the sheet only, as for Unity |

For Godot, `.godot-version` at the component's root pins the version (`4.3`). `check.sh` fails when the `godot` on the `PATH` has another version, and when a Godot run prints `SCRIPT ERROR` or `Parse Error`, even with an exit code of 0.

## Tools and assets

The tool sheets of [`references/tools/`](../../references/tools/) cover Blender, Aseprite, and level and audio tools (LDtk, Tiled, Audacity…). At the framing of a milestone, `/izanagi:milestone` reads the art and sound section of the GDD and proposes the tools the milestone needs. Each tool you accept gets a line in the `## Tools` section of `harness.md`:

```text
- tool: aseprite | 1.3 | assets/src/sprites/*.aseprite -> assets/sprites/
```

The milestone gives the install command for your system and runs it only with your agreement. A paid tool (Aseprite) is bought by you, with a step-by-step script from `mattpocock-skills:wizard`. `/izanagi:doctor` checks that each tool is on the `PATH` with the version of its line.

`scripts/assets.sh` of the project handles Blender and Aseprite sources:

- `bash scripts/assets.sh export` runs the tool without a window on each source changed since its last export, and writes the source's hash in `assets/.exports`.
- `bash scripts/assets.sh check`, run by `check.sh`, fails on a source never exported, a source changed since its export, or an export file that is missing. It compares hashes, not dates, so a fresh clone passes.

`check.sh` and the CI never start Blender or Aseprite: you run `export`, and commit the sources with their exports.

## Git LFS

Binary assets go in Git LFS. `init` writes in `.gitattributes` the patterns of the engine's list, and the milestone adds those of each tool (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/game.sh" lfs .`), and each prints the patterns it added. Lines you wrote yourself stay. In a Godot game, the files of `addons/` stay out of Git LFS: a last line `**/addons/** !filter !diff !merge` keeps the fonts and images of an addon such as GUT as plain files.

`init` runs `git lfs install --local --skip-repo`: it sets the LFS filters without installing Git LFS's own hooks, because the project's `.githooks/pre-push` runs `check.sh` and then `git lfs pre-push` itself. Install Git LFS from https://git-lfs.com; `doctor` reports it when it is missing.

The CI keeps the LFS files in a cache keyed on the list of LFS objects, so only a changed file is downloaded again. GitHub Free gives 10 GiB of LFS storage and 10 GiB of LFS bandwidth per month, and each clone or CI run that downloads files uses bandwidth (https://docs.github.com/en/billing/concepts/product-billing/git-lfs). The framing question on the size of the assets is there to estimate this cost.

## MCP servers

Each engine and tool sheet has a `## MCP` section: the known servers, whether they are official or community, and what they let an agent do. After the tools, the framing proposes the servers of the project's engine and tools, and you decide:

- a server the team shares goes in the project's `.mcp.json`, with a pinned version in its command;
- a server only you want stays in your local configuration (`claude mcp add` without `--scope project`).

No check depends on an MCP server: `check.sh`, the CI and the flows never call one, so a clone without them still passes its checks. `doctor` checks that the command of each server of `.mcp.json` exists. An editor addon server runs code in the editor and can write to the project: read its source before adding it.

## A game set up before 0.13

`/izanagi:upgrade` runs the 0.13.0 migration. It adds the `gdd` key and prints `to merge` for `harness.md` when the `Engine` line or the `## Tools` section is missing, and for `.gitattributes` when Git LFS lines are missing. `upgrade` then asks for the engine, writes the line, and runs `game.sh lfs`. The component's stack does not change, and a milestone already open keeps its plan without `**Playtest:**` lines. The project has no GDD until the next framing writes one.
