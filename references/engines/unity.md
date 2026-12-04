# Engine: Unity

Unity, in C#. Izanagi has no tested template for it: this sheet gives the commands the project writes in the `# TO WRITE` section of `check.sh` and in `release.yml`. Read together with `references/types/game.md`.

## Stack

The component has the stack `unity`. `install.sh` writes its `check.sh` section as `# TO WRITE`, and that section fails until the project writes it. The editor version is in `ProjectSettings/ProjectVersion.txt`, which Unity writes.

## Verification

- Tests: the Unity Test Framework, from the command line. EditMode tests: `Unity -batchmode -nographics -projectPath . -runTests -testPlatform EditMode -testResults results-editmode.xml`. PlayMode tests: the same with `-testPlatform PlayMode`. Do not add `-quit` with `-runTests`: the editor quits by itself when the tests end. A non-zero exit code means a failed test.
- Unit: EditMode tests on plain C# classes. Integration: PlayMode tests that load a scene and advance frames. Functional: the built player run with arguments outside play, as `references/types/game.md` says.
- The CI needs a Unity licence. With GameCI (https://game.ci/docs/github/activation), the repository secrets are `UNITY_LICENSE`, `UNITY_EMAIL` and `UNITY_PASSWORD`.

## Export

`Unity -batchmode -nographics -quit -projectPath . -executeMethod <BuildScript.Method>` runs a build method the project writes in an `Editor/` folder. GameCI's `game-ci/unity-builder` action wraps it. The `deliverable` job of `release.yml` stays to write.

## Git LFS

The extensions to put in Git LFS are in `templates/game/lfs/unity.txt`. Set Unity to text serialization (Project Settings, Editor, Asset Serialization: Force Text): scenes, prefabs and `.meta` files are then text and stay out of LFS.

## MCP

Checked on 2026-12-04.

- The Unity CLI server (https://docs.unity.com/en-us/unity-cli/replace-mcp-server-unity-cli.md), official. It replaces the MCP server of the AI Assistant package, which Unity deprecated. Install the Unity CLI, run `unity pipeline install`, then `unity mcp configure <client>`.
- `IvanMurzak/Unity-MCP` (https://github.com/IvanMurzak/Unity-MCP), community. An editor package that exposes editor operations to an agent.

## Prerequisites

- The Unity editor of the version in `ProjectVersion.txt`, through Unity Hub, and a Unity account with a licence.
- In the CI, the editor image weighs several gigabytes and each run activates a licence: a run takes several minutes before the first test. Weigh this before running it on every push and on two systems.

## CODING_STANDARDS.md sections

- **Editor code in the player.** A script uses `UnityEditor` outside an `Editor/` folder or an `#if UNITY_EDITOR` block, and the build fails.
- **Lookup by name each frame.** `GameObject.Find` or `GetComponent` in `Update` instead of a reference cached in `Awake`.
