# Tools: level editors and audio

Level editors (LDtk, Tiled) and audio tools. Read together with `references/types/game.md`.

## Use

LDtk (https://ldtk.io) and Tiled (https://www.mapeditor.org) draw 2D levels on tile grids. They save text files (`.ldtk` in JSON, `.tmx` in XML or `.tmj` in JSON) that Git can diff and merge, and that the engine reads through an importer. Audio tools (Audacity, a sound effect generator) produce the sounds and music the game plays.

The `tool:` line in `docs/agents/harness.md` names the tool: `- tool: level-and-audio | <version> | <sources> -> <exports>`, or one line per tool with its own name. `scripts/assets.sh` does not export these tools.

## Export

Checked on 2026-12-04.

- Tiled: `--export-map` and `--export-tileset` export from the command line (https://doc.mapeditor.org/en/stable/manual/export/). On Linux without a screen, Tiled runs through `xvfb-run tiled --export-map …`.
- LDtk: its documentation (https://ldtk.io/docs/) describes no command-line export. The engine reads the `.ldtk` file the editor saves.
- Audio: the exported `.wav` or `.ogg` files are the files the game plays. The project file of the audio tool (`.aup3` for Audacity) is the source.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/level-and-audio.txt`: the audio files and the Audacity projects. The level files are text and stay out of LFS.

## MCP

Not checked on 2026-12-04. Read the source of a server before adding it, and pin its version.

## Install

- Tiled: from https://www.mapeditor.org, for Windows, macOS and Linux.
- LDtk: from https://ldtk.io, for Windows, macOS and Linux.
- Audacity: from https://www.audacityteam.org/download/.

These pages give the download for each system; no package id was checked for this sheet.
