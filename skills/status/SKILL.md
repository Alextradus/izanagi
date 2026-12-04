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

3. Return its output as is, in a code block. A line has this shape: `<branch>  <flow> "<name>", phase <phase>, slice <n>, round <n>, risk <level>  (<update date>)`. A slice branch is indented under its milestone, like the `fix/<name>` branch of a fix born from that milestone, shown as `fix "<name>"`. `*` marks the current branch. `no state` means a flow branch without `state.env`: a framing branch `milestone/<name>-framing`, which never carries one, or a milestone started before 0.4.
   In `group` (`team=group` in `.izanagi/config.env`, a missing key is `solo`), `status.sh` also prints, under each milestone line and indented by four spaces, one line per slice issue of the milestone, for a milestone whose plan has `**Issue:**` lines (a milestone opened before the project switched to `group` shows none, and `status.sh` calls no `gh` for it): `#<issue> <open|closed> <assignee or -><, PR #<n> if the slice has an open PR to the milestone branch>  <title>`. When all the slice issues are closed, the last line is `all slices merged: milestone review by <owner>`: say that the milestone review is the owner's. If the line `slice issues unavailable (gh)` shows, a `gh` call really failed or `gh` is not logged in: say so, and point to `/izanagi:doctor`. In `solo`, none of these lines exist.
4. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/status.sh" --cve`, which prints one line, and give it after the block: `CVE alerts: <n> blocking, <m> watched`. When an alert is blocking, say that it stops the closing of a milestone and the tag of a fix, and that the flows propose its fix or its dismissal (`${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`). On `CVE alerts: unreadable (<reason>)`, give the reason and point to `/izanagi:doctor`.
5. If the current branch carries a flow, propose in one line the command that resumes it: `/izanagi:milestone` for a milestone, `/izanagi:task` for a `task` flow, `/izanagi:fix` for a `fix` flow or a milestone fix.

If the script exits with `status.sh: not an Izanagi project`, say so and point to `/izanagi:init`, or to `/izanagi:upgrade` if the project has a framework from before 0.4.
