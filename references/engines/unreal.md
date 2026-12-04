# Engine: Unreal

Unreal Engine 5, in C++ and Blueprints. Izanagi has no tested template for it: this sheet gives the commands the project writes in the `# TO WRITE` section of `check.sh` and in `release.yml`. Read together with `references/types/game.md`.

## Stack

The component has the stack `unreal`. `install.sh` writes its `check.sh` section as `# TO WRITE`, and that section fails until the project writes it. The engine version is in the `EngineAssociation` field of the `.uproject` file.

## Verification

- Tests: the automation tests, from the command line. `UnrealEditor-Cmd <Project>.uproject -ExecCmds="Automation RunTests <Project>;Quit" -unattended -nullrhi -nopause -testexit="Automation Test Queue Empty" -log`. `-nullrhi` runs without a GPU.
- Unit and integration: automation tests in C++ (`IMPLEMENT_SIMPLE_AUTOMATION_TEST`). Functional: the packaged game run with arguments outside play, as `references/types/game.md` says.
- Blueprints are binary: no linter reads them, and a review only sees that they changed.

## Export

`RunUAT BuildCookRun -project=<path>.uproject -platform=Win64 -clientconfig=Shipping -build -cook -stage -pak -archive -archivedirectory=<dir> -unattended` builds, cooks and packages the game (`RunUAT.bat` on Windows, `RunUAT.sh` on Linux). The `deliverable` job of `release.yml` stays to write.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/unreal.txt`. `.uasset` and `.umap` files are binary and cannot be merged: two people who change the same asset lose one of the changes. The team locks them with `git lfs lock` before an edit.

## MCP

Checked on 2026-12-04. No server is official.

- `runreal/unreal-mcp` (https://github.com/runreal/unreal-mcp), community. Drives the editor through Unreal's Python remote execution. Unreal 5.4 and later, and Node for `npx`.
- `ChiR24/Unreal_mcp` (https://github.com/ChiR24/unreal_mcp), community. Drives the editor through the Remote Control API.

## Prerequisites

- The Unreal Engine of the `.uproject` version, through the Epic Games Launcher or built from source, and Visual Studio with the C++ game workload on Windows.
- In the CI, the engine weighs over 100 gigabytes, and its licence forbids publishing it in a public image. GitHub's hosted runners cannot hold it: the CI needs a self-hosted runner with the engine installed.

## CODING_STANDARDS.md sections

- **Raw pointer to a `UObject`.** A `UObject*` member without `UPROPERTY()` or `TObjectPtr`: the garbage collector does not see it and frees the object.
- **Tick for a rare event.** An actor ticks every frame to watch for an event that a delegate or a timer could signal.
