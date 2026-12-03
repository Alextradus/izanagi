# Izanagi, the game type: implementation plan

> **Execution:** this plan runs task by task, one implementer per task, each task reviewed before the next. The steps are checkboxes (`- [ ]`).

**Goal:** a game project gets a living GDD, framing questions from its type sheet, an engine chosen at `init` (Godot with a full tested stack), third-party tools with a checked asset pipeline, Git LFS, and a list of MCP servers its agents can use.

**Architecture:** knowledge lives in sheets: `references/types/game.md` for every game, `references/engines/<engine>.md` and `references/tools/<tool>.md` for the rest. Data that scripts read (LFS extensions, export commands) lives in `templates/game/`, not in the Markdown sheets. A new stack, `templates/godot/`, plugs into `install.sh` like Rust. A new plugin script, `scripts/game.sh`, writes the LFS lines of a game project from its engine and tools; `install.sh`, `milestone` and `upgrade` call it. A project script, `scripts/assets.sh`, exports assets and checks the exports. Everything else is skill text and one migration.

**Stack:** Bash (Git Bash on Windows), Claude Code skills, GitHub Actions, Godot 4 with GUT and gdtoolkit in the projects.

**Spec:** `docs/specs/2026-12-03-izanagi-game-type.md`, decisions G1 to G26. The final decision numbers and the version are given when the spec is merged; this plan keeps the G numbers and writes `<version>` for the version.

## Facts to read

The task that uses a fact reads it in the documentation, copies it as a comment with the date and the address, and adapts the command if it differs.

- **Godot downloads, task 6.** The asset names of an official release (`Godot_v<version>-stable_linux.x86_64.zip`, `Godot_v<version>-stable_win64.exe.zip`, `Godot_v<version>-stable_export_templates.tpz`) and of its checksum file (`SHA512-SUMS.txt`), on https://github.com/godotengine/godot-builds/releases or https://github.com/godotengine/godot/releases. Where the export templates go on each system (`~/.local/share/godot/export_templates/<version>.stable/` on Linux).
- **Godot command line, task 5.** `--headless`, `--path`, `--import` (Godot 4.2 and later), `--export-release "<preset>" <file>`, and the output of `--version` (`4.3.stable.official.<hash>`): https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html.
- **GUT, task 5.** The command line (`godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -gexit`), and its exit code on a failed test, which the documentation does not state. Read it in `addons/gut/gut_cmdln.gd` of the pinned release (https://github.com/bitwes/Gut), and write the result as a comment. The `check.sh` guard of G10 applies either way.
- **gdtoolkit, task 5.** `gdformat --check <dir>` and `gdlint <dir>`, version 4 (`uvx --from "gdtoolkit==4.<pinned>" gdformat`): https://github.com/Scony/godot-gdscript-toolkit.
- **Bevy without a window, task 3.** `MinimalPlugins` and `App::update()` in an integration test: https://docs.rs/bevy/latest/bevy/struct.MinimalPlugins.html.
- **Unity and Unreal, task 3.** Unity: `-batchmode -nographics -runTests -testPlatform EditMode|PlayMode -testResults <file>` (https://docs.unity3d.com/Packages/com.unity.test-framework@latest), and the licence the CI needs (https://game.ci/docs/github/activation). Unreal: `RunUAT BuildCookRun` and the automation tests from the command line (https://dev.epicgames.com/documentation).
- **Blender and Aseprite exports, task 9.** `blender --background <file.blend> --python-expr "import bpy; bpy.ops.export_scene.gltf(filepath='<out.glb>')"` (https://docs.blender.org/manual/en/latest/advanced/command_line/arguments.html); `aseprite --batch <file.aseprite> --save-as <out.png>` or `--sheet <out.png> --data <out.json>` (https://www.aseprite.org/docs/cli/).
- **Git LFS in GitHub Actions, task 10.** `actions/checkout` with `lfs: true`, and the cache pattern on `.git/lfs` keyed on `git lfs ls-files --long`. GitHub's LFS quota (10 GiB of storage and 10 GiB of bandwidth per month on Free): https://docs.github.com/en/billing/concepts/product-billing/git-lfs.
- **MCP servers, tasks 3, 8 and 11.** For each engine and tool, the known servers at build time: Unity's official server (https://unity.com/blog/mcp-servers-game-development), Godot-MCP (https://github.com/IvanMurzak/Godot-MCP), a Blender MCP server. The `.mcp.json` format of Claude Code (https://code.claude.com/docs/en/mcp, project scope).

## Seams

The tests go through these interfaces, and through them only:

- `scripts/install.sh`: the files set up in an empty project (the `gdd` key, the `Engine` line, the Godot section of `check.sh`, the CI and release jobs, `.gitattributes`, `scripts/assets.sh`).
- The `scripts/check.sh` it sets up, run with fake `godot` and `uvx` on the `PATH` that log their arguments and replay a canned output and exit code.
- The `scripts/assets.sh` it sets up, with fake `blender` and `aseprite` on the `PATH`.
- `scripts/game.sh`: the `.gitattributes` of a trial project after the run, and the printed lines.
- `scripts/check-contract.sh` on a Godot project, and `scripts/doctor.sh` with fake tools.
- The milestone's migration script: the project's files after the run, and the printed lines.
- `tests/skills.sh`: the structure of the skills and of the sheets, through text searches.

## Global constraints

- No script of the plugin uses `jq`, Node or Python. The project's `assets.sh` follows the same rule.
- A project that is not a game gets no `gdd` key, no `Engine` line, no `## Tools` section, no LFS line, no `assets.sh` and no question about any of them (anti-goal of the spec).
- Engine identifiers: `godot`, `bevy`, `phaser`, `unity`, `unreal`, plus `none`. Engine to stack: `godot` to `godot`, `bevy` to `rust`, `phaser` to `typescript`, `unity` to `unity`, `unreal` to `unreal`.
- Tool identifiers: `blender`, `aseprite`, `level-and-audio`. `assets.sh export` knows `blender` and `aseprite` only.
- Each engine sheet has, in this order: `## Stack`, `## Verification`, `## Export`, `## Git LFS`, `## MCP`, `## Prerequisites`, `## CODING_STANDARDS.md sections`. Each tool sheet has: `## Use`, `## Export`, `## Git LFS`, `## MCP`, `## Install`.
- `docs/gdd.md` is the default GDD path; the `gdd` key holds it.
- Godot version file: `.godot-version` at the component's root, one line, `<major>.<minor>[.<patch>]` (`4.3`).
- `check.sh` treats a Godot run as failed on a non-zero exit code, or when its output contains `SCRIPT ERROR` or `Parse Error`.
- `check.sh` and the CI never call an MCP server, Blender or Aseprite.
- Content and messages in English. Prefix of a script's messages: its name followed by `: `.
- Each task ends with the seven scripts of `tests/` passing, run one by one (`install.sh` and `tools.sh` in the background), then `claude plugin validate .`.
- Each slice of this plan is one PR to `main`.

## Review points

- A Godot run that exits with 0 after a script error. `check.sh` fails on `SCRIPT ERROR` or `Parse Error` in the output, and prints the line. Test at task 5.
- A Godot binary whose version differs from `.godot-version`, or no `.godot-version`. `check.sh` fails with `-- <name>: godot <found> does not match .godot-version <wanted>` or `.godot-version missing`. Test at task 5.
- A source asset changed and committed without its export, or a new source never exported. `assets.sh check` fails and names the source. A clone (fresh timestamps) with up-to-date exports passes: the check compares hashes, not dates. Test at task 9.
- `.gitattributes` already in the project, with the `*.sh` rule of the template and lines the user wrote. `game.sh lfs` only appends the missing LFS lines and keeps the rest; run twice, it writes nothing. Test at task 8.
- A non-game project, or an `engine=` value for a non-game type, or an unknown engine. `install.sh` writes nothing of the game type; an `engine=` with another type, or an unknown engine, exits with 2 and `install.sh: engine "<value>" refused: …`. Test at task 4.

## Files

| File | Role |
|---|---|
| `references/types/game.md` | framing questions, new standards and security classes, pointers to engine and tool sheets |
| `references/engines/{godot,bevy,phaser,unity,unreal}.md` | created: one sheet per engine |
| `references/tools/{blender,aseprite,level-and-audio}.md` | created: one sheet per tool |
| `references/interview.md` | engine question, Godot creation, first tests |
| `templates/game/gdd.md` | created: GDD template |
| `templates/game/lfs/<engine or tool>.txt` | created: LFS extensions, one pattern per line |
| `templates/game/scripts/assets.sh` | created: project script, `export` and `check` |
| `templates/game/fragments/ci-lfs.yml`, `check-assets.sh` | created: CI LFS checkout and cache, `check.sh` step |
| `templates/godot/` | created: `defaults.env` and fragments, on the model of `templates/rust/` |
| `templates/core/docs/agents/harness.md` | `Engine` line and `## Tools` section, game only |
| `scripts/game.sh` | created: `lfs <project>` |
| `scripts/install.sh`, `scripts/check-contract.sh`, `scripts/doctor.sh`, `scripts/lib.sh` | changed |
| `scripts/migrations/<version>.sh` | created: brings a game project up to date |
| `skills/brainstorming`, `grilling`, `milestone`, `planning`, `init`, `upgrade`, `doctor` | changed |
| `tests/install.sh`, `tests/tools.sh`, `tests/skills.sh`, `tests/check-contract.sh` | changed |
| `docs/guide/games.md` | created |
| `docs/guide/README.md`, `tests.md`, `getting-started.md`, `README.md`, `CHANGELOG.md`, `.claude-plugin/*.json` | changed (task 12) |

---

## Slice 1: framing questions and the GDD

**Try it:** run `install.sh` on an empty folder with `type=game`: `config.env` has `gdd=docs/gdd.md`. With `type=cli`, it does not. Read `skills/brainstorming/SKILL.md`: for a game, it writes the GDD from `templates/game/gdd.md` before the spec, and covers the `## Framing questions` of the type sheet.

**Risk:** normal.

**Depends on:** none

### Task 1: framing questions, GDD template, `gdd` key (G1 to G4)

**Seams:** `scripts/install.sh`, `tests/skills.sh`.

**Files:**
- Change: `references/types/game.md` (new `## Framing questions` section, after the title)
- Create: `templates/game/gdd.md`
- Change: `scripts/install.sh` (the `gdd` key), `templates/core/.izanagi/config.env` if the key is rendered there
- Test: `tests/install.sh`, `tests/skills.sh`

**Interfaces:**
- Produces: the `gdd` key in `config.env`, only when `type=game`, value from the values file or `docs/gdd.md`. The heading `## Framing questions`, which task 2 tells the skills to read.

- [ ] **Step 1: failing tests.** In `tests/install.sh`: `type=game` gives `gdd=docs/gdd.md` in `config.env`; `type=game` with `gdd=design/gdd.md` gives that value; `type=cli` gives no `gdd=` line. In `tests/skills.sh`: `references/types/game.md` has `## Framing questions`, and its section names `feedback`, `controls`, `camera`, `difficulty`, `save`, `accessibility`, `frame rate` and `size of the assets` (G2); `templates/game/gdd.md` has the seven headings of G3, in order: `## Vision and pillars`, `## Game loop`, `## Mechanics and controls`, `## Content and progression`, `## Art and sound`, `## Platforms, performance and accessibility`, `## Out of the game`; the mechanics section holds a table header `| Action | Input received | Success | Failure | Delay |`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the section, the template and the key.** Each GDD section that can stay empty carries a `<!-- -->` comment saying what it will hold. The pillars section asks for three to five checkable rules.
- [ ] **Step 4: suites green. Commit** `feat(game): framing questions and GDD template (G1 to G4)`.

### Task 2: the GDD in the flows (G1, G4 to G6)

**Seams:** `tests/skills.sh`.

**Files:**
- Change: `skills/brainstorming/SKILL.md`, `skills/grilling/SKILL.md`, `skills/milestone/SKILL.md` (sections 2, 5 and 7), `skills/planning/SKILL.md`
- Test: `tests/skills.sh`

**Interfaces:**
- Consumes: the `gdd` key and the `## Framing questions` heading of task 1.
- Produces: the spec line `**GDD:** <sections>` and the plan line `**Playtest:** <actions and expected feedback>`, which `milestone` copies into the slice PR.

- [ ] **Step 1: failing tests.** `tests/skills.sh` checks that:
  - `brainstorming` and `grilling` name `## Framing questions` and `docs/agents/harness.md`;
  - `brainstorming` names `templates/game/gdd.md` and says the GDD comes before the spec, and that a game without a GDD gets one proposed at the next framing;
  - `grilling` names the pillars;
  - `milestone` names `**GDD:**` in its review step and has a closing step that checks the GDD before the changelog, with the commit `docs: gdd`;
  - `planning` names `**Playtest:**` next to `**Acceptance:**`, and `milestone` copies it under "how to try it".
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the text.** Every new paragraph starts with the condition: "For a game (`type` is `game` in `harness.md`)". The `**Playtest:**` line keeps its English form, like `**Acceptance:**`.
- [ ] **Step 4: suites green. Commit** `feat(game): GDD read at framing, checked at closing, playtest line (G4 to G6)`. PR for slice 1.

---

## Slice 2: engines

**Try it:** run `install.sh` with `type=game` and `engine=bevy`: `harness.md` has `- **Engine**: bevy.` and the component is Rust. With `type=cli` and `engine=bevy`, `install.sh` exits with 2. Read `references/engines/unity.md`: it gives the commands to write in `# TO WRITE`.

**Risk:** normal.

**Depends on:** none

### Task 3: engine sheets, new classes of the game sheet (G7, G12, G13, G22, G23)

**Seams:** `tests/skills.sh`.

**Files:**
- Create: `references/engines/godot.md`, `bevy.md`, `phaser.md`, `unity.md`, `unreal.md`
- Change: `references/types/game.md` (`## CODING_STANDARDS.md sections`, `## Security`, a pointer to `references/engines/` and `references/tools/`)
- Create: `templates/game/lfs/godot.txt`, `bevy.txt`, `phaser.txt`, `unity.txt`, `unreal.txt`
- Test: `tests/skills.sh`

**Interfaces:**
- Produces: the sheet sections of the global constraints; the LFS files, one `*.<ext>` pattern per line, read by `game.sh` (task 8). The `## Git LFS` section of each sheet names its file instead of copying the list.

- [ ] **Step 1: failing tests.** For each file of `references/engines/`: the seven headings, in order. `godot.md` names `GUT`, `gdtoolkit`, `.godot-version`, `SCRIPT ERROR`, and says C# has no tested template. `bevy.md` names `MinimalPlugins`. `phaser.md` names `Playwright` and `deployment`. `unity.md` names `-batchmode` and `-runTests` and the licence secret. `unreal.md` names `BuildCookRun`. Each `templates/game/lfs/<engine>.txt` exists and each line matches `^\*\.[A-Za-z0-9]+$`. `game.md` names the three standards classes of G22 and the two security classes of G23.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the sheets** from the facts of the header. Each `## MCP` section lists the servers with source, what they do and whether they are official or community, or says that none is known.
- [ ] **Step 4: suites green. Commit** `feat(game): engine sheets (G7, G12, G13, G22, G23)`.

### Task 4: the engine at `init` (G8, G12)

**Seams:** `scripts/install.sh`, `tests/skills.sh`.

**Files:**
- Change: `scripts/install.sh`, `templates/core/docs/agents/harness.md`, `references/interview.md`, `skills/init/SKILL.md`
- Test: `tests/install.sh`, `tests/skills.sh`

**Interfaces:**
- Consumes: the file names of `references/engines/`.
- Produces: the `engine=<identifier>` value, and the `harness.md` line `- **Engine**: <identifier>.`, read by `doctor` (task 10) and the migration (task 12).

- [ ] **Step 1: failing tests.** In `tests/install.sh`: `type=game engine=godot` writes `- **Engine**: godot.`; `type=game` without `engine` writes `- **Engine**: none.`; `type=cli` writes no `Engine` line; `type=cli engine=bevy` and `type=game engine=cryengine` exit with 2 and `install.sh: engine "<value>" refused:`. In `tests/skills.sh`: `interview.md` and `init` name `engine=`, the engine-to-stack mapping of the global constraints, and, for `phaser`, `browser=yes` and the deployment question.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the value check, the line and the text.** Valid engines are the file names of `references/engines/` and `none`.
- [ ] **Step 4: suites green. Commit** `feat(game): engine asked at init (G8)`. PR for slice 2.

---

## Slice 3: the Godot stack

**Try it:** run `install.sh` with `type=game engine=godot` and `component=game|.|godot|godot --path .|unit,integration,functional`. `check.sh` has a Godot section, `ci.yml` downloads Godot and checks its checksum, `release.yml` exports each preset. Run that `check.sh` with a fake `godot` that prints `SCRIPT ERROR` and exits with 0: it fails.

**Risk:** high. The CI downloads and runs a binary, and the release publishes the exports.

**Depends on:** 2

### Task 5: `templates/godot/`, the `check.sh` section (G9, G10)

**Seams:** `scripts/install.sh`, the set-up `scripts/check.sh` with fake `godot` and `uvx`.

**Files:**
- Create: `templates/godot/defaults.env`, `templates/godot/fragments/check-section.sh`, `test-unit.sh`, `test-integration.sh`, `test-functional.sh`, `ci-audit.yml`
- Change: `scripts/install.sh` (`mutation=no` for a `godot` component, no coverage measure), `scripts/lib.sh` if the stack list lives there
- Test: `tests/install.sh`

**Interfaces:**
- Produces: in `check.sh`, a function `godot_run <label> <args…>` that runs `godot`, prints its output, and returns 1 on a non-zero exit code or on a line holding `SCRIPT ERROR` or `Parse Error`. The steps `-- <name>: format` (`uvx --from "gdtoolkit==<pinned>" gdformat --check .`), `-- <name>: lint` (`gdlint .`), `-- <name>: import` (`godot_run import --headless --path . --import`), then one step per layer running GUT on `res://test/<layer>` through `godot_run`. Before the steps, a version check against `.godot-version`.
- `defaults.env`: `manual_test=godot --path .`, `version_file=config/version of project.godot`, `review_excluded=addons/, docs/plans/, .izanagi/`.

- [ ] **Step 1: failing tests.** With a fake `godot` (prints `4.3.stable.official.abc` for `--version`, logs the other calls, exits with `$FAKE_GODOT_EXIT` and prints `$FAKE_GODOT_OUT`) and a fake `uvx` that exits with 0:
  - all green: `check.sh --host --full` exits with 0, and the log holds `--import` and `-gdir=res://test/unit`, `res://test/integration`, `res://test/functional`;
  - `FAKE_GODOT_EXIT=1` on the unit run: exit code not 0;
  - `FAKE_GODOT_OUT='SCRIPT ERROR: Parse Error: …'` with exit 0: exit code not 0, and the output holds the line;
  - `.godot-version` holding `4.2`: fails with `does not match .godot-version`;
  - no `.godot-version`: fails with `.godot-version missing`;
  - `config.env` has `mutation=no`; the coverage summary says there is no measurement for `godot`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the fragments and the `install.sh` changes.** `ci-audit.yml` holds a comment, without `TO WRITE`: GDScript has no dependency audit, the addons are committed.
- [ ] **Step 4: suites green. Commit** `feat(godot): stack and check.sh section (G9, G10)`.

### Task 6: Godot CI, release and contract (G11)

**Seams:** `scripts/install.sh`, `scripts/check-contract.sh`.

**Files:**
- Create: `templates/godot/fragments/ci-setup.yml`, `release-deliverable.yml`, `release-version.yml`
- Change: `scripts/install.sh` (the deliverable of a `game` with a `godot` component), `scripts/check-contract.sh`
- Test: `tests/install.sh`, `tests/check-contract.sh`

**Interfaces:**
- Consumes: `.godot-version` (task 5).
- Produces: a CI step that reads `.godot-version`, downloads the Linux or Windows build and `SHA512-SUMS.txt` from the official release, checks the archive with `sha512sum -c` and puts `godot` on the `PATH`. A `deliverable` job that installs the export templates of the same version (checked the same way), and, when `export_presets.cfg` exists, runs `godot --headless --path . --export-release "<preset>" <file>` for each preset whose platform matches a target system, then uploads the archives. Without `export_presets.cfg`, the job prints `::error::release.yml: export_presets.cfg missing` and exits with 1.

- [ ] **Step 1: failing tests.** `ci.yml` of a Godot project holds `SHA512-SUMS.txt`, `sha512sum`, `.godot-version`, and no third-party `setup-godot` action. `release.yml` holds a `deliverable` job with `--export-release` and `export_presets.cfg`, and not `TO WRITE`. A Godot project set up by `install.sh` passes `check-contract.sh`. The release of a `game` with a `rust` component keeps today's failing `deliverable`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the fragments,** with the facts of the header as comments.
- [ ] **Step 4: suites green. Commit** `feat(godot): CI download with checksum, export deliverable (G11)`.

### Task 7: creating a Godot project at `init` (G9, G10)

**Seams:** `tests/skills.sh`.

**Files:**
- Change: `references/interview.md` ("Creating the project", "What `init` adds after creation", first tests), `skills/init/SKILL.md`
- Test: `tests/skills.sh`

- [ ] **Step 1: failing tests.** `interview.md` has a Godot row in the creation table and a `**Godot.**` paragraph naming `project.godot`, `.godot-version`, `addons/gut/`, `test/unit/`, `test/integration/`, `test/functional/` and `--version`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the text.** Godot has no command that creates a project: `init` writes a minimal `project.godot` (`config/name`, `config/version`, the main scene), `.godot-version` with the installed version, downloads GUT at the pinned version into `addons/gut/` with the user's agreement, and writes one first test per layer. The functional test runs the game with `--version` through `OS.execute` and checks the printed version.
- [ ] **Step 4: suites green. Commit** `feat(godot): project creation at init`. PR for slice 3.

---

## Slice 4: tools, assets and Git LFS

**Try it:** set up a Godot game, add `- tool: aseprite | 1.3 | assets/src/sprites/*.aseprite -> assets/sprites/` to `## Tools` in `harness.md`, run `bash <plugin>/scripts/game.sh lfs .`: `.gitattributes` gains `*.aseprite` and `*.png`. Change a `.aseprite` file without exporting: `check.sh` fails at `assets` and names it.

**Risk:** normal.

**Depends on:** 2

### Task 8: tool sheets and `game.sh lfs` (G14, G18)

**Seams:** `scripts/game.sh`, `scripts/install.sh`, `tests/skills.sh`.

**Files:**
- Create: `references/tools/blender.md`, `aseprite.md`, `level-and-audio.md`, `templates/game/lfs/blender.txt`, `aseprite.txt`, `level-and-audio.txt`, `scripts/game.sh`
- Change: `scripts/install.sh` (calls `game.sh lfs` for a game, runs `git lfs install` when `git lfs` exists), `templates/core/docs/agents/harness.md` (the `## Tools` section, game only, `No tool yet.`), `references/types/game.md` (the GitHub quota)
- Test: `tests/tools.sh`, `tests/install.sh`, `tests/skills.sh`

**Interfaces:**
- Consumes: the `Engine` line (task 4) and `templates/game/lfs/*.txt` (task 3).
- Produces: `game.sh lfs <project>`: reads `- **Engine**: <e>.` and the `- tool: <name> | …` lines of `docs/agents/harness.md`, appends to `.gitattributes` `<pattern> filter=lfs diff=lfs merge=lfs -text` for each pattern of `templates/game/lfs/<e>.txt` and `<name>.txt` that the file does not already have, prints `added      <pattern>` per line, `up to date` when nothing is added. Exits with 2 outside a game project. A tool without an LFS file is skipped with `game.sh: no LFS list for <name>`.

- [ ] **Step 1: failing tests.** In `tests/tools.sh`: on a game project with engine `godot` and a `blender` tool line, `game.sh lfs` adds the patterns of both files after the existing lines and keeps them; a second run prints `up to date` and leaves the file byte-identical; a `cli` project exits with 2. In `tests/install.sh`: `type=game` sets up `.gitattributes` with the engine's patterns and the `## Tools` section; `type=cli` has neither. In `tests/skills.sh`: each tool sheet has its five headings; `game.md` names `10 GiB`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the sheets, the data files and the script.**
- [ ] **Step 4: suites green. Commit** `feat(game): tool sheets and LFS lines (G14, G18)`.

### Task 9: `assets.sh` and the `check.sh` step (G16)

**Seams:** the set-up `scripts/assets.sh` with fake `blender` and `aseprite`, the set-up `scripts/check.sh`.

**Files:**
- Create: `templates/game/scripts/assets.sh`, `templates/game/fragments/check-assets.sh`
- Change: `scripts/install.sh` (sets up `assets.sh` and the `assets` step for a game)
- Test: `tests/install.sh`

**Interfaces:**
- Consumes: the `- tool: <name> | <version> | <source glob> -> <export folder>` lines of `harness.md`.
- Produces: `scripts/assets.sh export` runs, for each tool line and each source matching the glob, the tool's export into the export folder (Blender: `.glb` of the same base name; Aseprite: `.png`), then rewrites `assets/.exports`, one line per source: `<sha256>  <source path>`. `scripts/assets.sh check` exits with 1 and prints `assets.sh: <source> changed since its export` or `assets.sh: <source> never exported` for each gap, and 0 with `assets.sh: exports up to date` otherwise. It runs `sha256sum` only. `check.sh` runs `-- assets` (`bash scripts/assets.sh check`) after the secret search and before the components.

- [ ] **Step 1: failing tests.** On a set-up game project with an `aseprite` tool line and a fake `aseprite` that writes its `--save-as` file: `export` calls the fake with the source and writes `assets/.exports`; `check` then passes; after a change to the source, `check` exits with 1 and names it; a new source without export fails with `never exported`; touching the source without changing it (fresh clone) passes; `check.sh` runs `-- assets` before the first component, and does not call the fake `aseprite`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the script and the fragment.**
- [ ] **Step 4: suites green. Commit** `feat(game): asset export and check (G16)`.

### Task 10: LFS in the CI, `doctor`, tool setup in `milestone` (G15, G17, G19)

**Seams:** `scripts/install.sh`, `scripts/doctor.sh`, `tests/skills.sh`.

**Files:**
- Create: `templates/game/fragments/ci-lfs.yml`
- Change: `scripts/install.sh` (the checkout of a game's CI), `scripts/doctor.sh`, `skills/doctor/SKILL.md`, `skills/milestone/SKILL.md` (end of framing), `skills/init/SKILL.md`
- Test: `tests/install.sh`, `tests/tools.sh`, `tests/skills.sh`

**Interfaces:**
- Consumes: `game.sh lfs` (task 8), the `## Tools` lines, `.godot-version`.
- Produces: `doctor.sh` lines `ok      tool <name> <version>` or `gap     tool <name>: <detail>, install with <command>`; `gap     git lfs: missing`; `gap     godot: <found> does not match .godot-version <wanted>`, checked in WSL too when `linux` is a target.

- [ ] **Step 1: failing tests.** `ci.yml` of a game checks out with `lfs: true` and caches `.git/lfs` with a key from `git lfs ls-files --long`; a `cli` project's `ci.yml` does not. `doctor.sh` with a fake `blender` printing `Blender 4.2.0` and a tool line `blender | 4.2` prints `ok`; with version `4.1`, a gap; without `git-lfs` on the `PATH` in a game, a gap; in a `cli`, no LFS line. `milestone` names `## Tools`, `game.sh lfs` and `mattpocock-skills:wizard`, and says nothing is installed without the user's agreement.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the fragment, the checks and the text.**
- [ ] **Step 4: suites green. Commit** `feat(game): LFS cache in CI, tools in doctor and milestone (G15, G17, G19)`. PR for slice 4.

---

## Slice 5: MCP servers

**Try it:** on a game project with a `.mcp.json` declaring a server whose command is missing, `/izanagi:doctor` reports it. Read `brainstorming` and `milestone`: the framing proposes the servers of the engine and tool sheets, and writes the shared ones in `.mcp.json` with the user's agreement.

**Risk:** normal.

**Depends on:** 2, 4

### Task 11: proposing and checking MCP servers (G20, G21)

**Seams:** `scripts/doctor.sh`, `tests/skills.sh`.

**Files:**
- Change: `skills/brainstorming/SKILL.md` or `skills/milestone/SKILL.md` (where task 10 put the tool setup), `scripts/doctor.sh`, `skills/doctor/SKILL.md`, `references/types/game.md` (the rule that no check depends on an MCP server)
- Test: `tests/tools.sh`, `tests/skills.sh`

**Interfaces:**
- Consumes: the `## MCP` sections of tasks 3 and 8.
- Produces: `doctor.sh` lines `ok      mcp <name>` or `gap     mcp <name>: command <command> missing`, one per server of `.mcp.json`, read without `jq` (the `"command"` value of each server object). No `.mcp.json`: no line.

- [ ] **Step 1: failing tests.** `doctor.sh` on a project whose `.mcp.json` has a server `godot` with `"command": "npx"` and one with `"command": "missing-tool"`: `ok      mcp godot`, `gap     mcp missing-tool…`. `tests/skills.sh`: each engine and tool sheet has a non-empty `## MCP` section; the framing text names `.mcp.json`, "pinned version", the user's local configuration, and says no verification step depends on a server; no file of `templates/` calls `mcp`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the checks and the text.**
- [ ] **Step 4: suites green. Commit** `feat(game): MCP servers proposed at framing, checked by doctor (G20, G21)`. PR for slice 5.

---

## Slice 6: delivery

**Depends on:** 1, 2, 3, 4, 5

**Risk:** normal.

### Task 12: guide, migration, `upgrade`, version (G24, G25)

**Seams:** the migration script, `tests/skills.sh`.

**Files:**
- Create: `docs/guide/games.md`, `scripts/migrations/<version>.sh`
- Change: `docs/guide/README.md`, `docs/guide/tests.md`, `docs/guide/getting-started.md`, `README.md`, `skills/upgrade/SKILL.md`, `CHANGELOG.md`, `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`
- Test: `tests/tools.sh`, `tests/skills.sh`

- [ ] **Step 1: failing tests.** The migration on a `cli` project only sets `izanagi_version`. On a game project from 0.11: adds `gdd=docs/gdd.md` to `config.env`, prints `to merge   docs/agents/harness.md` when there is no `Engine` line and `to merge   .gitattributes` when LFS lines are missing; run again, it prints `already migrated` (the `to merge` lines stay as long as they apply). `upgrade` names the engine question for a game without `Engine` line, `game.sh lfs`, and says the stack does not change. `docs/guide/README.md` lists `games.md`; `tests.md` names `**Playtest:**`.
- [ ] **Step 2: run them and see them fail.**
- [ ] **Step 3: write the migration, the text and the guide page.** `games.md` covers the GDD, the engines, the tools and assets, Git LFS and its quota, and the MCP servers. `CHANGELOG.md` section `[<version>]`.
- [ ] **Step 4: suites green, `release-notes.sh <version>` extracts the section. Commit** `chore: <version>`. PR for slice 6.

### Task 13: reception (manual)

The scenarios of G26: a Godot game created by `init` in an empty folder, `check.sh --full` on Windows with WSL, the CI green on Linux and Windows, a real failing GUT test and a real parse error making `check.sh` fail, the framing of a first milestone writing the GDD and proposing tools and MCP servers, a slice with a `**Playtest:**` line through its targeted test, and `upgrade` then `doctor` on a copy of an existing game project. Each gap becomes an issue.

---

## Self-review notes

- G1 to G26 each have a task: G1 tasks 1 and 2; G2, G3 task 1; G4 tasks 1 and 2; G5, G6 task 2; G7 task 3; G8 task 4; G9 tasks 5 and 7; G10 tasks 5 and 7; G11 task 6; G12 tasks 3 and 4; G13 task 3; G14 task 8; G15 task 10; G16 task 9; G17 task 10; G18 task 8; G19 task 10; G20 tasks 3, 8 and 11; G21 task 11; G22, G23 task 3; G24, G25 task 12; G26 tasks 12 and 13.
- `scripts/game.sh` was not among the seams first approved. It is the plugin script that `install.sh`, `milestone` and `upgrade` share to write LFS lines, so a tool added after `init` gets its lines without rerunning `install.sh`.
- The extensions live in `templates/game/lfs/*.txt`, not in the sheets, because scripts read them. The sheets point to these files.
- The real Godot binary runs only at reception (task 13); the suites use fakes, like the fake Windows of `tests/install.sh`.
