# Tool: Blender

Blender, for 3D models and their animations. Read together with `references/types/game.md`.

## Use

The sources are `.blend` files in `assets/src/`. The engine reads their glTF export, one binary `.glb` file per source, in the folder the `tool:` line names. Godot, Bevy and Unity import `.glb`.

The `tool:` line in `docs/agents/harness.md`: `- tool: blender | <version> | assets/src/models/*.blend -> assets/models/`.

## Export

Checked on 2026-12-04 in the Blender 5.3 manual (https://docs.blender.org/manual/en/latest/advanced/command_line/arguments.html) and its Python API (https://docs.blender.org/api/current/bpy.ops.export_scene.html).

```bash
blender --background <file.blend> --python-exit-code 1 \
  --python-expr "import bpy; bpy.ops.export_scene.gltf(filepath='<out.glb>', export_format='GLB')"
```

`--background` runs without a window. `--python-exit-code 1` makes Blender exit with 1 when the expression raises an error; without it, a failed export exits with 0. `scripts/assets.sh export` runs this command for each source. `blender --version` prints `Blender <version>` on its first line.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/blender.txt`. A `.blend` file keeps compressed binary data, so Git can neither diff nor merge it.

## MCP

Checked on 2026-12-04. No server is official.

- `ahujasid/mcp-for-blender` (https://github.com/ahujasid/mcp-for-blender), community, formerly `blender-mcp`. Install: `claude mcp add blender uvx mcp-for-blender`, then the Blender addon with `uvx mcp-for-blender install-addon`, enabled in the preferences. The addon runs Python sent by the agent inside Blender, with access to the files of the machine.

Read the source of a server before adding it, and pin its version (`uvx mcp-for-blender@<version>`).

## Install

- Windows: `winget install -e --id BlenderFoundation.Blender`.
- macOS: `brew install --cask blender`.
- Linux: `sudo snap install blender --classic`, or the archive from https://www.blender.org/download/.

Blender is free. A version pinned in the `tool:` line is installed from the archive of that version (https://download.blender.org/release/) when the package manager gives a newer one.
