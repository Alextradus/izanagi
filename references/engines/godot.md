# Engine: Godot

Godot 4 in GDScript. Read together with `references/types/game.md`.

## Stack

The component has the stack `godot`, from `templates/godot/`. The Godot version is pinned in `.godot-version` at the component's root, one line such as `4.3`. `check.sh`, the CI and `doctor` read it and fail when the Godot binary on the `PATH` reports another version.

Godot with C# has no tested template. A C# project takes the stack `godot` and writes its build and its tests (`dotnet build`, a C# test framework such as GdUnit4) in the `# TO WRITE` section of `check.sh`.

## Verification

- Import: `godot --headless --path . --import` builds the `.godot/` import cache. The tests need it, so `check.sh` runs it first.
- Format and lint: gdtoolkit 4 (`gdformat --check`, then `gdlint`). `check.sh` installs it with uv from `tools/python/gdtoolkit.txt`, where gdtoolkit and each of its dependencies carry their hash, into a virtual environment kept in `~/.cache/izanagi/`. To change its version, edit `tools/python/gdtoolkit.in` and run the command written at the top of `gdtoolkit.txt`.
- Tests: GUT, copied into `addons/gut/` at the version of the table below for the project's Godot version. Unit tests go in `test/unit/`, integration tests in `test/integration/`, functional tests in `test/functional/`. One layer runs with `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -gexit`.
- The functional layer runs the exported game binary with arguments outside play (`--version`, a level file), as `references/types/game.md` says.
- Godot can exit with 0 after a script error. `check.sh` fails on a non-zero exit code, and also when the output contains `SCRIPT ERROR` or `Parse Error`, and prints that line.
- No mutation testing, no dependency audit and no coverage measure: these tools do not exist for GDScript. `install.sh` writes `mutation=no`, and when no other component has a dependency audit, `ci.yml` and `security.yml` have no `audit` job.

### GUT versions

Each GUT version runs on some Godot versions only: GUT 9.7.1 does not run on Godot 4.3. `scripts/game.sh gut <Godot version>` prints the GUT version of this table for the minor version of `.godot-version`, and fails on a version the table does not have. Read on 2026-12-06 in the "Version Links" table of the GUT README (https://github.com/bitwes/Gut#version-links).

| Godot | GUT |
| --- | --- |
| 4.0 | 9.0.1 |
| 4.1 | 9.1.1 |
| 4.2 | 9.3.0 |
| 4.3 | 9.4.0 |
| 4.4 | 9.4.0 |
| 4.5 | 9.5.0 |
| 4.6 | 9.6.1 |
| 4.7 | 9.7.1 |

The archive of a version is `https://github.com/bitwes/Gut/archive/refs/tags/v<GUT>.zip`, and its `addons/gut/` folder goes into the project's `addons/gut/`. When the project moves to another Godot minor version, take the GUT version of the new line.

## Export

`godot --headless --path . --export-release "<preset>" <file>` builds one target. The presets live in `export_presets.cfg`, which is committed. `install.sh` writes one at the component's root, with a preset `Linux` and a preset `Windows` for the target systems among those two, so that the first `v*` tag exports. Both export every resource except `test/*` and `addons/gut/*`, and the Windows preset sets `application/modify_resources=false`: without the rcedit tool, Godot refuses to export a preset that changes the icon or the version information. Change the presets in the editor afterwards. A macOS preset needs a bundle identifier and a signing choice: make it in the editor. The export templates of the same Godot version must be installed first (on Linux in `~/.local/share/godot/export_templates/<version>.stable/`). The `deliverable` job of `release.yml` runs one export per preset that matches a target system.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/godot.txt`. Its line `!**/addons/**` keeps the addons out: GUT's fonts and images stay plain files. Scenes and resources (`.tscn`, `.tres`, `.gd`) are text and stay out of LFS, so Git can diff and merge them. The `.godot/` folder is a cache and stays out of Git.

## MCP

Checked on 2026-12-04. No server is official.

- `Coding-Solo/godot-mcp` (https://github.com/Coding-Solo/godot-mcp), community. Starts the editor, runs the project and reads its debug output. Install: `npx @coding-solo/godot-mcp`, with the Godot path in its settings.
- `IvanMurzak/Godot-MCP` (https://github.com/IvanMurzak/Godot-MCP), community. An editor addon in C# that exposes editor operations (scenes, nodes, scripts) to an agent. It needs Godot's .NET build.
- `hi-godot/godot-ai` (https://github.com/hi-godot/godot-ai), community. An addon copied into `addons/`, plus a server.

An addon server runs code in the editor and can write to the project. Read its source before adding it, and pin its version.

## Prerequisites

- The Godot editor of the version in `.godot-version`, on the `PATH` as `godot`. On Windows with a Linux target, also in WSL.
- `uv`, to install gdtoolkit.
- The export templates of the same version, for the export.

## CODING_STANDARDS.md sections

- **Editor script that changes the scene.** A `@tool` script runs in the editor and changes nodes or saves the scene without being asked.
- **Signal connected twice.** A `connect` in `_ready` runs again when the node re-enters the tree, and the handler runs twice per event.
- **Node path by string.** `get_node("../Player")` or `$"../Player"` breaks as soon as the scene tree changes. An exported variable or a group keeps working.
