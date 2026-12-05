# Tool: Aseprite

Aseprite, for pixel art and sprite animations. Read together with `references/types/game.md`.

## Use

The sources are `.aseprite` files in `assets/src/`. The engine reads their PNG export, one `.png` file per source, in the folder the `tool:` line names.

The `tool:` line in `docs/agents/harness.md`: `- tool: aseprite | <version> | assets/src/sprites/*.aseprite -> assets/sprites/`.

## Export

Checked on 2026-12-04 on https://www.aseprite.org/docs/cli/.

```bash
aseprite --batch <file.aseprite> --save-as <out.png>
```

`--batch` runs without a window. `scripts/assets.sh export` runs this command for each source. An animation exported as a sprite sheet uses `--sheet <out.png> --data <out.json>` instead: the project then writes that export itself, since `assets.sh` only knows `--save-as`.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/aseprite.txt`: the sources and the PNG exports.

## MCP

Checked on 2026-12-04. No server is official. A search for `aseprite-mcp` on GitHub returns community servers (`diivi/aseprite-mcp` among the most starred) whose code was not read for this sheet. Read the source of a server before adding it, and pin its version.

## Install

Aseprite is paid. It is sold on https://www.aseprite.org/buy/ for Windows, macOS and Ubuntu, and on Steam. No winget, Homebrew or apt package is listed there. Its source is on https://github.com/aseprite/aseprite for those who compile it.

Buying it is a step only the user can do: `milestone` passes it to `mattpocock-skills:wizard`. Through Steam on Windows, the binary is `C:\Program Files (x86)\Steam\steamapps\common\Aseprite\Aseprite.exe`, which must be on the `PATH` as `aseprite`.
