# Izanagi: the game type

Decisions taken on 2026-12-03, for issues #72 and #51. Another milestone (#73) is being framed at the same time, so this spec numbers its decisions G1, G2 and so on. The final numbers, following the last decision merged on `main`, are given when this spec is merged. The version number of the milestone is given at the same time.

Each decision says whether it is the user's (**user**) or a choice Claude proposed and the user approved with the spec (**proposed**).

## Goal

The `game` type sheet, `references/types/game.md`, covers the test layers, a manual test, three failure classes, the security classes and the deliverable. Nothing more is specific to games. No framing skill reads a type sheet: `brainstorming` and `grilling` know nothing of the application type. On the last game project, the framing never asked what the player sees of their own actions, the targeted test found a game "playable but without any feedback", and the slice needed one more decision, one more change and two more reviews (#51).

A game needs more than other types before the first line of code: a game design document (GDD), an engine, third-party tools for assets (Blender, Aseprite, a level editor), a way to store large binary files, and rules that apply to games only. The user wants Izanagi to anticipate these needs. The framing of a game starts with the GDD, decides the engine and the tools the project needs, and helps set them up. Izanagi writes down the rules of good game development, and its flows apply them.

## Goals, non-goals, anti-goals

Goals:
- a game project has a living GDD, written at its first framing, that every milestone reads and keeps up to date;
- the framing of any type can ask questions specific to that type, read from its sheet; the game sheet has them, starting with the feedback given to the player (#51);
- `init` asks for the engine of a game, and Godot gets a full tested stack: templates, `check.sh`, CI, export;
- the framing decides the third-party tools, Izanagi proposes their installation, `doctor` checks them, and `check.sh` catches an asset export that was forgotten;
- binary assets go through Git LFS, set up by `init`;
- the engine and tool sheets list the MCP servers agents can use, and the framing proposes them.

Non-goals:
- tested templates for Unity, Unreal or Godot with C#. Their sheets describe the commands; the project writes them in its `# TO WRITE` section.
- framing questions for the other types. The mechanism is generic; only the game sheet is filled in this milestone.
- publishing to a store (Steam, itch.io, consoles).
- running an MCP server in the verification.

Anti-goals:
- a project that is not a game gets a question, a file or a check it has no use for;
- `check.sh` or the CI depends on an MCP server, on Blender or on Aseprite;
- Izanagi installs a tool or an MCP server without the user's agreement.

## Constraints

- **Godot exit codes.** Several reports say Godot 4 in `--headless` mode can exit with 0 after a script or parse error, and the GUT documentation does not state its exit code on a failed test. The Godot stack must prove, with a test in `tests/`, that a failing GUT test and a script error both make `check.sh` fail.
- **Git LFS quota.** GitHub includes 10 GiB of LFS storage and 10 GiB of bandwidth per month on Free and Pro accounts, and bills or blocks beyond. Each CI checkout of LFS files uses bandwidth, once per system of the matrix.
- **No lock file in Godot.** Godot addons are copied into `addons/`. The verification contract asks for an install from the lock file; for Godot, the committed addons stand in for it.
- **Third-party MCP servers.** Apart from Unity's official server, the known servers are community projects of uneven maturity. An MCP server drives an editor and can write to the project.
- Plain writing rules for all new docs and sheets, in English (decision 150).

## Approaches considered

Where the knowledge of engines and tools lives:
- **A. One game sheet that grows.** Everything in `references/types/game.md`: framing questions, one section per engine, one per tool, the MCP servers. One file to read, but over 400 lines, and every flow reads Unity and Unreal for a Godot project.
- **B. The game sheet, plus engine sheets and tool sheets.** The game sheet keeps what holds for every game. `references/engines/<engine>.md` and `references/tools/<tool>.md` hold the rest, and the flows read only those the project declares. Adding an engine or a tool means writing one sheet.
- **C. One type per engine** (`game-godot`, `game-unity`). It breaks the `type` identifier, which the security review, the deliverable and `upgrade` read.

The user chose B, and one milestone rather than two.

Shape of the GDD:
- **A. One living `docs/gdd.md`**, updated by each milestone.
- **B. A document frozen at the start**, completed by the specs.
- **C. A `docs/gdd/` folder** split by theme.

The user chose A. A game changes as it is played: a frozen GDD stops describing it after the first manual tests, and one file is simple to read whole at each framing.

Setting up the tools:
- **A. Propose and check**: the framing lists the tools, `init` or the milestone proposes the install commands, `doctor` checks them.
- **B. Propose only**: a list of tools and links.
- **C. A, plus an asset pipeline**: sources separated from exports, an export script per tool, and a check in `check.sh` that catches a forgotten export.

The user chose C, limited to Blender and Aseprite in this milestone.

## Decisions

### Framing questions and the GDD

G1. (**user**) A type sheet may have a `## Framing questions` section. `izanagi:brainstorming` and `izanagi:grilling` read the sheet of each type in `docs/agents/harness.md` and cover each of its questions that the request, the spec or the GDD does not already answer. A sheet without the section changes nothing. In this milestone only `references/types/game.md` gets the section.

G2. (**user**) The game sheet's framing questions cover at least: the feedback given to the player for each action (input received, success, failure, and how long the feedback takes); the controls and their remapping; the camera; the difficulty and how the player fails; the save; accessibility (subtitles, colour-blind modes, remapping, reduced motion); the target platforms and frame rate; the expected size of the assets. This closes #51.

G3. (**user**) A game project has one living GDD at `docs/gdd.md`, created from `templates/game/gdd.md`. Its sections are: vision and pillars (three to five rules the game keeps, each one checkable); the game loop, per minute, per session and over time; mechanics and controls, with a table giving the player's feedback for each action; content and progression; art and sound direction, with the asset formats; platforms, performance targets and accessibility; out of the game, what the game refuses. A section may stay empty with a `<!-- -->` comment saying what it will hold.

G4. (**user**) For a game, the first framing writes the GDD before the milestone's spec. `izanagi:brainstorming` covers the GDD's sections with the user, writes `docs/gdd.md`, and has it approved, then writes the milestone's spec. A new `gdd` key in `.izanagi/config.env` holds its path, `docs/gdd.md` by default, and only game projects get it. A game project opened before this milestone has no GDD: the next framing proposes to write it from the code, the specs and the user's answers.

G5. (**user**) Every milestone of a game reads the GDD at framing. Its spec has a line `**GDD:** <sections this milestone delivers or changes>`. `izanagi:grilling` reads the pillars and says when a decision goes against one; the user then changes the decision or the pillar. The milestone's review passes the GDD sections named on that line to the Spec reviewer with the spec. At closing, before the changelog, `milestone` checks with the user that the GDD describes the game as merged, and commits the changes (`docs: gdd`).

G6. (**proposed**) In a game, a slice whose behaviour can only be seen by playing has, instead of the `**Acceptance:**` line, a line `**Playtest:** <actions to perform, and the feedback expected for each, from the GDD table>`. `izanagi:planning` writes it. The slice PR copies it under "how to try it", and the targeted test goes through it with the user. A slice that has neither line says why, as today.

### Engines

G7. (**user**) Engine knowledge lives in `references/engines/<engine>.md`, one sheet per engine: `godot`, `bevy`, `phaser`, `unity`, `unreal`. Each sheet has the same sections: the stack it maps to; the verification commands per layer; the export; the files to put in Git LFS; the known MCP servers; the prerequisites; the failure classes specific to the engine, for `CODING_STANDARDS.md`.

G8. (**user**) For the `game` type, `init` asks for the engine, among the sheets of `references/engines/` and "none" (a home-made engine). The answer goes in a new `engine=<identifier>` value and in a line `- **Engine**: <identifier>.` of `docs/agents/harness.md`. The engine gives the component's stack: `godot` gives `godot`, `bevy` gives `rust`, `phaser` gives `typescript`, `unity` gives `unity`, `unreal` gives `unreal`. "None" lets the user choose the stack as today. Other types get no engine question and no `Engine` line.

G9. (**user**) Godot, in GDScript, gets a full stack in `templates/godot/`, on the model of `templates/rust/`: `defaults.env`, the `check.sh` section, the CI setup, the test fragments per layer, the release fragments. Godot with C# is described in the Godot sheet, without a tested template.

G10. (**proposed**) The Godot stack's tools:
- the Godot version is pinned in a `.godot-version` file at the component's root, read by `check.sh`, the CI and `doctor`;
- format and lint with gdtoolkit 4 (`gdformat --check`, `gdlint`), pinned and run through `uvx`;
- the project's import cache is built with `godot --headless --path . --import` before the tests;
- tests with GUT, copied into `addons/gut/` at a pinned version: unit in `test/unit/`, integration in `test/integration/`, functional in `test/functional/`, which runs the game binary with arguments outside play (`--version`, a file), as the game sheet already says;
- `check.sh` fails on a non-zero exit code, and also when the Godot output contains `SCRIPT ERROR` or `Parse Error` (see the constraint above);
- no mutation testing, no dependency audit and no coverage measure: these tools do not exist for GDScript. `install.sh` writes `mutation=no` and the summaries say so.

G11. (**proposed**) The Godot CI downloads the pinned version from the official Godot releases on GitHub and checks it against the published checksums, rather than through a third-party action. The release's `deliverable` job for Godot has a default: it installs the export templates of the same version and runs `godot --headless --path . --export-release "<preset>" <file>` for each preset of `export_presets.cfg` that matches a target system, then attaches the archives. A project without `export_presets.cfg` keeps the failing `TO WRITE` job of today. `export_presets.cfg` is committed.

G12. (**proposed**) Bevy and Phaser go through the existing Rust and TypeScript stacks. Their sheets add what is specific to the engine: for Bevy, running the app without a window in integration tests (`MinimalPlugins`, a fixed number of `update` calls); for Phaser, the functional layer through Playwright, which loads the page and checks that the game starts without a console error, with `browser=yes`, and the deployment question asked as for a web front end. The `deliverable` job of a Bevy game stays to write, with a recipe in the Bevy sheet.

G13. (**user**) Unity and Unreal have a sheet only. `init` writes the component with the stack `unity` or `unreal` and a `# TO WRITE` section. The sheet gives the commands to put there (Unity: `-batchmode -runTests` for EditMode and PlayMode tests, the license secret the CI needs; Unreal: the automation tests and `RunUAT BuildCookRun`) and says what the CI costs.

### Tools and assets

G14. (**user**) Tool knowledge lives in `references/tools/<tool>.md`: `blender`, `aseprite`, and one sheet `level-and-audio` for level editors (LDtk, Tiled) and audio tools. Each sheet gives what the tool is for, the command that exports without a window (`blender --background … --python …`, `aseprite --batch …`) when there is one, the extensions to put in Git LFS, the known MCP servers, and the install command per system.

G15. (**user**) The framing of a game decides the tools, from the GDD's art and sound section. Once the spec is approved, `milestone` proposes to set them up: it writes a `## Tools` section in `docs/agents/harness.md`, one line per tool (`- tool: <name> | <version> | <sources> -> <exports>`), proposes the install command of each tool for the current system and runs it only with the user's agreement, and passes to `mattpocock-skills:wizard` what only the user can do (an account, a licence). A later milestone can add a tool the same way.

G16. (**user**) Sources and exports are separate. Sources live in `assets/src/` (`.blend`, `.aseprite`), exports where the engine reads them. A game project gets `scripts/assets.sh` from `templates/game/`, with two commands. `export` runs the export of each `tool:` line of `harness.md`, then writes `assets/.exports` with the SHA-256 of each source it exported. `check` compares the sources with `assets/.exports` and fails when a source is newer than its export or an export is missing. `check.sh` runs `assets.sh check` before the components. The check needs neither Blender nor Aseprite, so the CI does not install them. In this milestone, `export` knows Blender and Aseprite.

G17. (**proposed**) `doctor` checks each `tool:` line of `harness.md`: the tool is on the `PATH`, and its version matches. A missing tool is a gap with its install command. In a game project, `doctor` also checks `git lfs` and the Godot version against `.godot-version`, on Windows and in WSL when `linux` is a target.

G18. (**user**) `init` sets up Git LFS in a game project: `git lfs install` in the repository, and `.gitattributes` lines (`filter=lfs diff=lfs merge=lfs -text`) for the extensions of the engine sheet and of the tool sheets. A tool added later adds its extensions. The game sheet states the GitHub quota (10 GiB of storage and 10 GiB of bandwidth per month on Free), and the framing asks the expected size of the assets (G2).

G19. (**proposed**) The CI of a game project checks out LFS files and caches them, with a cache key computed from `git lfs ls-files --long`. Only a change of an LFS file uses bandwidth again.

### MCP servers

G20. (**user**) Each engine and tool sheet has a `## MCP` section: the known servers, their source, what they let an agent do, whether they are official or community, and how to install them. The section name is generic, so other sheets can take it later.

G21. (**user**) The framing proposes the MCP servers of the project's engine and tools. The user decides. A server the team shares goes in the project's `.mcp.json`, with a pinned version. A personal one stays in the user's local configuration. No flow, no `check.sh` step and no CI job depends on an MCP server. `doctor` lists the servers of `.mcp.json` and checks that their command exists.

### Rules and security

G22. (**proposed**) The game sheet's `CODING_STANDARDS.md` sections gain: feedback missing for an action (an input or an outcome the player cannot see or hear); logic tied to rendering (the rules read a node, a sprite or a frame instead of the game state); and an asset referenced by a path the export does not produce. Each engine sheet adds its own classes (for Godot: a `@tool` script that runs in the editor and changes the scene without being asked; a signal connected twice).

G23. (**proposed**) The game sheet's security section gains: an addon or an asset pack from an unknown source that runs code in the editor (a Godot `@tool` script, a Unity editor script); an MCP server that the project's `.mcp.json` adds without a pinned version.

### Documentation, migration, acceptance

G24. (**proposed**) A new guide page, `docs/guide/games.md`, covers the GDD, the engines, the tools and assets, Git LFS and the MCP servers. `docs/guide/README.md` lists it, and `docs/guide/tests.md` points to the `**Playtest:**` line.

G25. (**proposed**) The milestone's migration script adds nothing to a project that is not a game. In a game project, it prints `to merge` for the Git LFS lines and the `gdd` key, and `/izanagi:upgrade` asks for the engine when `harness.md` has no `Engine` line, then writes the line and the `.gitattributes` lines. It does not change the component's stack. A project opened with a flow in progress keeps its plan without `**Playtest:**` lines.

G26. (**user**) The milestone is accepted when:
- the seven test suites and `claude plugin validate .` pass, with new tests for: a failing GUT test and a GDScript parse error making the Godot `check.sh` fail; `assets.sh check` failing on a source changed without export; `init` of a non-game project writing no `Engine` line, no `gdd` key and no LFS line;
- `init` in an empty folder, type `game`, engine `godot`, creates a project whose `check.sh --full` passes on Windows (with WSL) and whose CI is green on Linux and Windows;
- the framing of a first milestone on that project writes `docs/gdd.md`, asks the feedback for each action, and proposes the tools and the MCP servers;
- a slice that can only be seen by playing has a `**Playtest:**` line, and its targeted test goes through it;
- `/izanagi:upgrade` takes a copy of an existing game project, set up before this milestone, to this version, and `/izanagi:doctor` finds no gap afterwards.

## Left to the builder

- The exact wording of the framing questions of G2, and of the GDD template's comments.
- The format of `assets/.exports`, and how `assets.sh` maps a source to its export.
- How the functional layer of Godot runs the game binary from GUT.
- The GUT and gdtoolkit versions pinned at the time of the build.
- The list of MCP servers in each sheet, checked at the time of the build.
- The layout of the `## Tools` section of `harness.md`, as long as `check-contract.sh` and `doctor` can read it.
