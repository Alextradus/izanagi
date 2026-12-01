---
name: status
description: List the open Izanagi flows of a project (milestones, small changes, fixes), with the phase, the slice and the review round of each. Run it when the user asks where the project stands or what is in progress.
---

# Status

You show the open flows of the current project. A flow is a `milestone/*`, `task/*` or `fix/*` branch, and its state is in that branch's `.izanagi/state.env`.

**Language.** Speak to the user in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing.

1. Run `git fetch --prune`, to see the remote branches as they are. Without a remote, skip this step.
2. Run:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/status.sh"
   ```

3. Return its output as is, in a code block. A line has this shape: `<branch>  <flow> « <name> », phase <phase>, tranche <n>, tour <n>, risque <level>  (<update date>)`. A slice branch is indented under its milestone, like the `fix/<name>` branch of a fix born from that milestone, shown as `correctif « <name> »`. `*` marks the current branch. `sans état` means a flow branch without `state.env`: a framing branch `milestone/<name>-framing`, which never carries one, or a milestone started before 0.4.
4. If the current branch carries a flow, propose in one line the command that resumes it: `/izanagi:milestone` for a milestone, `/izanagi:task` for a `task` flow, `/izanagi:fix` for a `fix` flow or a milestone fix.

If the script exits with `status.sh : pas un projet Izanagi`, say so and point to `/izanagi:init`, or to `/izanagi:upgrade` if the project has a framework from before 0.4.
