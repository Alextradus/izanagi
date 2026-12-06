# Games

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

A project of type `game` (`- **Type**: game.` in `docs/agents/harness.md`) gets a game design document, an engine, third-party tools with a checked asset pipeline, Git LFS, and a list of MCP servers its agents can use. A project of another type gets none of it. The rules every game shares are in [`references/types/game.md`](../../references/types/game.md); each engine and tool has its own sheet.

The game parts come in at three moments of a project's life:

```mermaid
flowchart TD
    I["/izanagi:init"] --> I1["engine, then stack"]
    I --> I2["Git LFS patterns of the engine<br/>and LFS filters"]
    I --> I3["scripts/assets.sh<br/>and its check in check.sh"]
    I1 & I2 & I3 --> F
    subgraph M["each /izanagi:milestone"]
        F["Framing: GDD first,<br/>then the spec with its GDD: line"] --> T["tools of the milestone<br/>and their LFS patterns"]
        T --> P["MCP servers"]
        P --> PL["Plan: Playtest lines"]
        PL --> S["Slices: playtests with you"]
        S --> R["Milestone review:<br/>GDD sections to the Spec reviewer"]
        R --> C["Closing: GDD as merged"]
    end
    C --> RL["v* tag: release and export"]
```

## The game design document

The GDD is one living file that describes the whole game as it is. Each milestone reads it, names the sections it delivers or changes, and brings it up to date at its closing. The spec of a milestone says how a change is made; the GDD says what the game is.

Its path is the `gdd` key of `.izanagi/config.env`, `docs/gdd.md` by default. It starts from [`templates/game/gdd.md`](../../templates/game/gdd.md):

| Section | What it holds |
|---|---|
| Vision and pillars | the game in two sentences, then three to five pillars: rules the game keeps, each checkable on a decision or a slice |
| Game loop | what the player does minute to minute, over a session, over the whole game |
| Mechanics and controls | each mechanic with its rules and numbers, and a table with one row per action: input received, success, failure, delay |
| Content and progression | levels, enemies, items, and how the player moves through them |
| Art and sound | the direction, the references, the asset formats and the tools that make them |
| Platforms, performance and accessibility | target systems, frame rate, smallest machine, accessibility options |
| Out of the game | what the game refuses, even if asked |

### Across milestones

1. **First framing.** When the GDD does not exist, `izanagi:brainstorming` creates it from the template before anything else. It goes through the sections with you, starting with the vision and the pillars. A section you cannot answer yet keeps its comment. You approve the GDD, then `brainstorming` writes the milestone's spec.
2. **Framing questions.** The game sheet lists questions on feedback to the player, controls, camera, difficulty, save, accessibility, platforms and frame rate, and the size of the assets. `brainstorming` and `grilling` ask each one that the request, the spec or the GDD does not answer yet, and the answers go into the GDD.
3. **Later framings.** `brainstorming` reads the whole GDD before its first message. The spec starts with a `**GDD:**` line naming the sections the milestone delivers or changes. When the milestone changes what the game is, it says which sections change and changes them with your agreement.
4. **Pillars as a check.** `grilling` reads the pillars. When a decision goes against one, it names the pillar in the round, and you change the decision or the pillar.
5. **Framing pull request.** The framing branch (`milestone/<name>-framing`) carries the spec, `CONTEXT.md` and the GDD to the main branch, merged with your agreement.
6. **Plan.** A slice whose behaviour can only be seen by playing has a `**Playtest:**` line instead of `**Acceptance:**`: the actions to perform, and the feedback expected for each, taken from the GDD's controls table for the actions the slice adds or changes. A slice with neither line says why.
7. **Slices.** The slice pull request copies the `**Playtest:**` line, and the targeted test goes through it with you, by hand. See [Tests](tests.md).
8. **Milestone review.** The flow passes the GDD sections named on the spec's `**GDD:**` line to the Spec reviewer, with the spec.
9. **Closing.** `milestone` reads the GDD with you. It must describe the game as merged, including what your test feedback changed. The flow commits it on the milestone branch (`docs: gdd`) before the merge.

```mermaid
sequenceDiagram
    participant U as You
    participant B as brainstorming and grilling
    participant G as docs/gdd.md
    participant P as planning
    participant M as milestone
    B->>G: create from the template (first framing)
    B->>U: GDD sections, framing questions
    U->>G: approves
    B->>B: spec with its GDD: line
    P->>G: reads the controls table
    P->>P: Playtest lines in the plan
    M->>U: playtest of each slice
    M->>U: closing: does the GDD describe the merged game?
    U->>G: changes, committed as docs: gdd
```

## Engines

### From engine to stack

`init` asks for the engine of a game, among the sheets of [`references/engines/`](../../references/engines/) and `none` for a home-made engine. It recommends one from the languages you know and the platforms of the game. The answer goes in a `- **Engine**: <engine>.` line of `harness.md` and gives the component's stack, which sets `check.sh`, the CI and the release.

| Engine | Stack | What Izanagi provides |
|---|---|---|
| `godot` | `godot` | a full stack in GDScript, described below |
| `bevy` | `rust` | the Rust stack, plus integration tests that run the app without a window (`MinimalPlugins`) |
| `phaser` | `typescript` | the TypeScript stack, plus a functional layer through Playwright that checks the game starts without a console error (`browser=yes`), and the deployment question of a web front end |
| `unity` | `unity` | the sheet only: `init` writes a `# TO WRITE` section with the commands of the sheet |
| `unreal` | `unreal` | the sheet only, as for Unity |
| `none` | chosen as for any project | the stack's own template |

Every engine sheet has the same parts: the stack, the verification, the export, the Git LFS patterns, the MCP servers, the prerequisites and the engine's own code smells for `docs/CODING_STANDARDS.md`.

### The Godot stack

**What `init` writes.** Godot has no command that creates a project, so `init` writes it in GDScript, in an empty folder:

- `project.godot` with the name, the version (`config/version="0.1.0"`, the version file of the release) and the main scene;
- `main.tscn` and `main.gd`. The script reads its command-line arguments: with `--version`, it prints the project's version and quits before any window opens;
- `.godot-version`, the installed Godot version read from `godot --version` (`4.7.2.stable.official.<hash>` gives `4.7.2`);
- GUT, copied into `addons/gut/`, at the version that runs on that Godot version. `scripts/game.sh gut <version>` reads it in the "GUT versions" table of [`references/engines/godot.md`](../../references/engines/godot.md). `init` downloads it only with your agreement. GUT has no lock file, so the committed copy stands in for one;
- one folder per test layer, `test/unit/`, `test/integration/` and `test/functional/`. The first functional test runs the game with `--version` through `OS.execute`, and checks the exit code and the printed version;
- `export_presets.cfg`, with a `Linux` and a `Windows` preset for those target systems, so that the first tag exports. A macOS preset needs a bundle identifier and a signing choice: make it in the editor;
- `.godot/`, the import cache, in `.gitignore`.

**What `check.sh` runs**, for each Godot component:

1. It installs gdtoolkit with uv from `tools/python/gdtoolkit.txt`, where each package carries its hash, into a virtual environment under `~/.cache/izanagi/` named after the file's checksum. A change to the file gives a new environment.
2. It compares `godot --version` with `.godot-version`, and fails on another version or a missing `godot`.
3. `gdformat --check` and `gdlint` on the project's `.gd` files, outside `addons/` and `.godot/`.
4. `godot --headless --path . --import`, which builds the import cache the tests need.
5. GUT on each layer: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/<layer> -gexit`.

Godot can exit with 0 after a script error. Each Godot run of `check.sh` therefore fails on a non-zero exit code, and also when its output holds `SCRIPT ERROR` or `Parse Error`. GDScript has no mutation tool, no dependency audit and no coverage tool, so the stack has none of them.

**In the CI.** The `check` job downloads the Godot of `.godot-version` from the official builds (`godotengine/godot-builds`), checks the archive against the release's `SHA512-SUMS.txt`, and puts it on the `PATH` as `godot`. On Windows it takes the `_console.exe` build, which writes to the terminal. No third-party action is involved.

**The export.** On a `v*` tag, the `deliverable` job of `release.yml`:

1. checks out the code with its LFS files, since the export reads the assets;
2. downloads the editor and the export templates of the same version, checks both against `SHA512-SUMS.txt`, and installs the templates;
3. runs the import, then `godot --headless --export-release "<preset>"` for each preset of `export_presets.cfg` whose platform is a target system;
4. fails on a failed export, on a script error in the output, or when no preset matches a target system;
5. packs each export into `<component>-<tag>-<system>.tar.gz` and uploads the archives.

[Release](release.md) describes what happens to the archives.

## Tools and assets

### Choosing the tools

The tool sheets of [`references/tools/`](../../references/tools/) cover Blender, Aseprite, and level and audio tools (LDtk, Tiled, Audacity). At the framing of a milestone, once the spec is approved, `/izanagi:milestone` reads the art and sound section of the GDD and proposes the tools the milestone needs. For each tool you accept:

1. It writes a line in the `## Tools` section of `harness.md`, with the sources under `assets/src/`:

   ```text
   - tool: aseprite | 1.3 | assets/src/sprites/*.aseprite -> assets/sprites/
   ```

   The fields are the tool, its version, a glob of its sources, and the folder of its exports.
2. It runs `scripts/game.sh lfs .`, which adds the tool's Git LFS patterns (see [Git LFS](#git-lfs)).
3. It gives the install command of the sheet for your system, and runs it only with your agreement.
4. What only you can do, buying a licence (Aseprite) or creating an account, goes through a step-by-step script from `mattpocock-skills:wizard`.

A tool already in `## Tools` is not proposed again; a later milestone adds a tool the same way. `/izanagi:doctor` checks that each tool is on the `PATH` with the version of its line, and gives the install command when it is not.

### The asset pipeline

The project's `scripts/assets.sh` turns Blender and Aseprite sources into the files the game loads, and checks that the committed exports match their sources. It reads the `tool:` lines of `harness.md`, and knows two tools:

| Tool | Source | Export | Command |
|---|---|---|---|
| `blender` | `.blend` | one `.glb` per source | `blender --background <source> --python-exit-code 1 --python-expr "…export_scene.gltf…"` |
| `aseprite` | `.aseprite` | one `.png` per source | `aseprite --batch <source> --save-as <export>` |

Other tools' lines (LDtk, Tiled, audio) are skipped: their files are what the engine reads, or you export them yourself.

`bash scripts/assets.sh export` exports every source of these lines, without a window. After each successful export, it records the source's SHA-256 in `assets/.exports`, one line per source, `<hash>  <path>`, sorted by path. A failed export keeps the source's old line, so the check below still fails on it.

`bash scripts/assets.sh check` runs inside `check.sh`, before the components. It fails on:

- a source never exported (no line in `assets/.exports`);
- a source changed since its export (its hash differs from its line);
- an export file that is missing.

It compares hashes, not dates, so a fresh clone passes. It needs neither Blender nor Aseprite, so it runs on every machine and in the CI.

```mermaid
flowchart LR
    S["assets/src/*.aseprite<br/>assets/src/*.blend"] -->|"you run<br/>assets.sh export"| E["assets/sprites/*.png<br/>*.glb"]
    S -->|"SHA-256"| X["assets/.exports"]
    X --> C{"assets.sh check<br/>(in check.sh and the CI)"}
    S --> C
    E --> C
    C -->|"hashes match,<br/>exports present"| OK["passes"]
    C -->|otherwise| KO["fails: run export"]
```

`check.sh` and the CI never start Blender or Aseprite. You run `export`, and commit the sources with their exports and `assets/.exports`.

## Git LFS

Binary assets go in Git LFS, so that the repository stores a pointer per version of a file and each clone downloads only the versions it checks out.

### The patterns

`scripts/game.sh lfs <project>` writes the patterns into the project's `.gitattributes`. It reads the `Engine` line and the `tool:` lines of `harness.md`, and for each one the list `templates/game/lfs/<name>.txt` of the plugin (the Godot list holds images, HDR images, 3D models, sounds and fonts). For each pattern of a list that `.gitattributes` does not have yet, it appends:

```text
*.png filter=lfs diff=lfs merge=lfs -text
```

It prints `added      <pattern>` for each line it writes, and `up to date` when nothing changed. Lines you wrote yourself stay. `init` runs it for the engine, and the milestone runs it again for each tool.

A list line that starts with `!` keeps a pattern out of LFS. The Godot list has `!**/addons/**`: the fonts and images of an addon such as GUT stay plain files. `game.sh` writes the exclusion as `**/addons/** !filter !diff !merge`, after every LFS line, because the last matching line of `.gitattributes` wins. When an LFS line is added later, it moves the exclusion back to the end and prints `excluded   <pattern>`. Text files the engine reads (`.tscn`, `.tres`, `.gd`) stay out of LFS, so Git can diff and merge them.

### The push

`init` runs `git lfs install --local --skip-repo`. This sets the LFS filters of the repository without installing Git LFS's own hooks, because the project keeps its hooks in `.githooks/`. The game's `.githooks/pre-push` does both jobs:

1. It runs `check.sh --host`, unless the push sends no code (only deletions, or tags whose commit the remote already has).
2. It always calls `git lfs pre-push`, which uploads the LFS files. Without this call, the push would send the pointers and not the files.

Install Git LFS from https://git-lfs.com; `doctor` reports it when it is missing, and `init` prints the command to run once it is there.

### The CI cache and the quota

The CI jobs that run the checks (`check` and `coverage` in `ci.yml`, the secret search in `security.yml`) keep the LFS files in a cache:

1. They list the LFS objects (`git lfs ls-files --long`) and hash the sorted list into a key.
2. They restore `.git/lfs` from the cache entry of that key, or from the latest entry of the same system.
3. They run `git lfs pull`, which downloads only the files the cache does not have.

GitHub Free gives 10 GiB of LFS storage and 10 GiB of LFS bandwidth per month, and each clone or CI run that downloads files uses bandwidth (https://docs.github.com/en/billing/concepts/product-billing/git-lfs). The framing question on the size of the assets is there to estimate this cost before the first asset is committed.

## MCP servers

An MCP server lets an agent act on an engine or a tool while it works: start the editor, run the game and read its debug output, or edit scenes. Each engine and tool sheet has a `## MCP` section that lists the known servers, says whether each is official or community, and what it lets an agent do.

At the framing, after the tools, `/izanagi:milestone` proposes the servers of the project's engine and of each tool in `## Tools`. You decide server by server:

- A server the team shares goes in the project's `.mcp.json`, with a pinned version in its command (`npx @coding-solo/godot-mcp@<version>`). The flow writes it only with your agreement, and commits it with the framing.
- A server only you want stays in your local configuration (`claude mcp add` without `--scope project`), outside the repository.

A server already in `.mcp.json` is not proposed again. `doctor` checks that the command of each server of `.mcp.json` exists.

No check depends on an MCP server: `check.sh`, the CI and the flows never call one, so a clone without them still passes its checks. A test an agent writes runs without the server it used while working. An editor addon server runs code in the editor and can write to the project: read its source before adding it, and pin its version.

## A game set up before 0.13

`/izanagi:upgrade` runs the 0.13.0 migration. It adds the `gdd` key and prints `to merge` for `harness.md` when the `Engine` line or the `## Tools` section is missing, and for `.gitattributes` when Git LFS lines are missing. `upgrade` then asks for the engine, writes the line, and runs `game.sh lfs`. The component's stack does not change, and a milestone already open keeps its plan without `**Playtest:**` lines. The project has no GDD until the next framing writes one.
