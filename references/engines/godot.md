# Engine: Godot

Godot 4 in GDScript. Read together with `references/types/game.md`.

## Stack

The component has the stack `godot`, from `templates/godot/`. The Godot version is pinned in `.godot-version` at the component's root, one line such as `4.3`. `check.sh`, the CI and `doctor` read it and fail when the Godot binary on the `PATH` reports another version.

Godot with C# has no tested template. A C# project takes the stack `godot` and writes its build and its tests (`dotnet build`, a C# test framework such as GdUnit4) in the `# TO WRITE` section of `check.sh`.

## Verification

- Import: `godot --headless --path . --import` builds the `.godot/` import cache. The tests need it, so `check.sh` runs it first.
- Format and lint: gdtoolkit 4 (`gdformat --check`, then `gdlint`). `check.sh` installs it with uv from `tools/python/gdtoolkit.txt`, where gdtoolkit and each of its dependencies carry their hash, into a virtual environment kept in `~/.cache/izanagi/`. To change its version, edit `tools/python/gdtoolkit.in` and run the command written at the top of `gdtoolkit.txt`.
- Tests: GUT, copied into `addons/gut/` at a pinned version. Unit tests go in `test/unit/`, integration tests in `test/integration/`, functional tests in `test/functional/`. One layer runs with `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -gexit`.
- The functional layer runs the exported game binary with arguments outside play (`--version`, a level file), as `references/types/game.md` says.
- Godot can exit with 0 after a script error. `check.sh` fails on a non-zero exit code, and also when the output contains `SCRIPT ERROR` or `Parse Error`, and prints that line.
- No mutation testing, no dependency audit and no coverage measure: these tools do not exist for GDScript. `install.sh` writes `mutation=no`.

## Export

`godot --headless --path . --export-release "<preset>" <file>` builds one target. The presets live in `export_presets.cfg`, which is committed. The export templates of the same Godot version must be installed first (on Linux in `~/.local/share/godot/export_templates/<version>.stable/`). The `deliverable` job of `release.yml` runs one export per preset that matches a target system.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/godot.txt`. Scenes and resources (`.tscn`, `.tres`, `.gd`) are text and stay out of LFS, so Git can diff and merge them. The `.godot/` folder is a cache and stays out of Git.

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
