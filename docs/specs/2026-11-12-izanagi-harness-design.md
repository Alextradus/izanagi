# Izanagi, full harness: built-in skills, a state and hooks

Decisions taken on 2026-11-12 during an interview (grilling). They are the reference for versions 0.3, 0.4 and 0.5. The names of commands, files and keys are those of these versions.

## Goal

Izanagi drives all the work of a project, not only its setup and its milestones. It no longer has any skill prerequisite, it keeps a flow's state in the repository, and Claude Code hooks enforce the rules that the skills only described.

In 0.2, the plugin starts fourteen external skills without copying them, works out a milestone's phase from `git log` at each start, and has no flow for a fix or a small change.

## Decisions

### Scope

1. Izanagi stays generic on the stack and the application type, and specific to Claude Code. It uses Claude Code's hooks, subagents and skills without looking for an equivalent for another agent.
2. `init` sets up an `AGENTS.md` in addition to `CLAUDE.md`. `AGENTS.md` gives another agent the spec, the verification command and the review rules. It does not describe Izanagi's flows.

### Built-in skills

3. Izanagi contains the skills each milestone goes through. They are rewritten in French, reduced to what the flow uses, with the rules of `jalon` merged in: slices, "Tâche N" headings, convergent review, labels of `references/finding.md`. The plugin copies no skill as is.
4. Ten external skills are built in:

   | Source | Becomes in Izanagi |
   |---|---|
   | `superpowers:brainstorming` | skill `brainstorming`, without its visual companion or its server scripts |
   | `mattpocock-skills:grilling` | skill `grilling` |
   | `mattpocock-skills:domain-modeling` | skill `domain-modeling`, without an ADR format since the decisions go into the spec |
   | `superpowers:writing-plans` | skill `planning`, with the seams and slices in its format |
   | `superpowers:subagent-driven-development` | skill `task-loop` and implementer subagent |
   | `mattpocock-skills:tdd` | skill `tdd` |
   | `mattpocock-skills:code-review` | skill `review`, which carries the convergent review, and two reviewer subagents |
   | `mattpocock-skills:diagnosing-bugs` | skill `diagnosing` and diagnostician subagent |
   | `mattpocock-skills:resolving-merge-conflicts` | skill `merge-conflicts` |
   | `superpowers:finishing-a-development-branch` | merged into `jalon` (opening the PR, cleaning up the branches) |

5. Only `init`, `jalon` and `grilling` appear as user commands in 0.3. The other built-in skills are internal: the flows and the subagents load them.
6. A `NOTICE` file at the root credits the two sources, their authors and their MIT license (Matt Pocock, 2026; Jesse Vincent, 2025).
7. Five skills stay optional: `codebase-design`, `prototype`, `research`, `wizard` and `retro`. A flow proposes an optional skill if it is installed and carries on without it otherwise. `init` checks that they are present, gives the install command of the missing ones and waits for the user's approval before running it.
8. The `CLAUDE.md` set up says that, in this project, Izanagi's skills take precedence over any other skill with the same role. `doctor` reports Superpowers and Matt Pocock's skills when they are active in an Izanagi project, without uninstalling anything.

### Subagents

9. The plugin defines four subagents in `agents/`:
   - the implementer follows `tdd` and hands in its task with the green verification;
   - the Standards reviewer reads the diff against `docs/CODING_STANDARDS.md` and `CLAUDE.md`;
   - the Spec reviewer reads the diff against the Spec axis that the phase provides;
   - the diagnostician follows `diagnosing` and hands in a cause proven by a red test.
10. The two reviewers are read-only. They return their findings in the form of `references/finding.md`.

### State and settings

11. `.izanagi/config.env` holds the project's settings as `key=value`, one per line, which bash reads without a tool. It replaces `docs/agents/jalon.md`. `docs/agents/harness.md` stays in prose.
12. `config.env` holds an `IZANAGI_VERSION` key, the version of the plugin that set up or migrated the framework.
13. `.izanagi/state.env` holds the state of the current branch's flow: flow, name, phase, slice, review round. It is versioned. Only a script of the plugin writes it, never the model by hand.
14. Each flow branch carries its `state.env`. The main branch carries none: the last commit of a flow deletes it before the merge.
15. If `state.env` and git contradict each other, git wins and `doctor` reports the gap.
16. The task journal goes in `.izanagi/journal/<flow>.md`. For a new project, the spec goes in `docs/specs/` and the plans in `docs/plans/`. These paths are keys of `config.env`.

### Hooks

17. The plugin installs three hooks, written in bash:
    - `SessionStart` injects into the context the state read in `state.env` and warns when `IZANAGI_VERSION` lags behind the plugin. It blocks nothing.
    - `PreToolUse` refuses a direct `git push` to the main branch.
    - `SubagentStop` refuses that an implementer hands in its task when the verification fails.
18. The `PreToolUse` and `SubagentStop` hooks block by default. One `config.env` key per hook turns it into a warning.
19. No hook runs the verification on the main session's `Stop`.

### Flows

20. The commands are `init`, `jalon`, `task`, `fix`, `upgrade`, `status` and `doctor`. `jalon` keeps its name, already written in the set-up projects.
21. `task` drives a small change: existing or created issue, `task/<name>` branch from the main branch, framing in a few questions, `tdd` at the agreed seams, review according to the risk level, PR to the main branch. It writes neither a spec nor a plan. If the planned diff goes beyond the size of a slice or touches several seams, `task` stops and suggests `jalon`.
22. `fix` drives a fix: diagnosis, red regression test, fix, review according to the risk level, PR. The `fix/<name>` branch starts from the main branch, or from the milestone branch when the bug comes from the current milestone. A milestone's test feedback goes through `fix`.
23. `upgrade` compares `IZANAGI_VERSION` with the plugin's version and applies the migrations one by one, each in its commit, on a `task/izanagi-upgrade` branch with a PR. It shows each gap with the template and only overwrites a changed file with the user's approval. It leaves the spec and the plans of an existing project where they are and only moves the journal. The "0.1 project" case leaves `init`, which only keeps the initial setup.
24. `status` lists the open flows by reading the `state.env` of the `jalon/*`, `task/*` and `fix/*` branches.
25. `doctor` checks the machine (stack tools, Git Bash, logged-in `gh`, WSL if `linux` is a target, git's `pre-push` hook enabled, setting of the `hook_push` and `hook_verification` keys) and the project (verification contract, gaps with the template, consistency of `state.env` with git, duplicate skills of decision 8). It does not know whether Claude Code loaded the plugin's hooks: the skill points to `/hooks` to see it.

### Risk levels

26. A slice, a task or a fix carries a risk level. The plan sets each slice's. `task` and `fix` propose one at the start. The user can change it at any time.

    | Level | Example | Review | Manual test |
    |---|---|---|---|
    | low | documentation, renaming, configuration | one reviewer, one round | no |
    | normal | new behaviour | two reviewers, three rounds at most | yes |
    | high | data, security, migration, public API | two reviewers, three rounds at most, then the user rereads the diff | yes |

27. `config.env` can declare sensitive paths. A diff that touches a sensitive path takes the high level.

### Delivery

28. The work ships in three versions, each usable on its own:
    - 0.3 contains the built-in skills, the four subagents and the `NOTICE`, and removes the skill prerequisites. `jalon` keeps its behaviour.
    - 0.4 contains `config.env`, `state.env`, the three hooks, `status`, `doctor`, `upgrade` and `AGENTS.md`.
    - 0.5 contains the risk levels, `task` and `fix`.
29. 1.0 ships after a project driven end to end on 0.5.
30. Each version has its plan in `docs/plans/`. Izanagi keeps its way of working: no milestone, one PR per version, reviewed by the convergent review, validated by hand in a sandbox.

### Decisions added on 2026-11-12, after 0.3

These decisions clarify or correct earlier decisions, which stay written as they were taken.

31. Decision 7 announced five optional skills checked by `init`. `init` checks four: `codebase-design`, `prototype`, `research` and `wizard`, all from the `mattpocock-skills` plugin. `/retro` is a personal skill of the user, without an install command. `jalon` proposes it at closing if the user has it.
32. A flow's journal is versioned, like `state.env` (clarifies decision 16). It lives on the flow's branch, and the last commit of the flow deletes it with `state.env`, after the vault's end-of-milestone step. The plan's folder (`.izanagi/journal/<plan>/`), which receives the briefs, the reports and the diffs, stays outside git.
33. At a milestone's closing, `jalon` deletes the milestone branch in addition to the slice branches, locally and on the remote, once the PR is merged and the tag pushed (clarifies decision 4).
34. The keys of `config.env` and `state.env` are lowercase, like those of `install.sh`'s values file (`branche`, `verification`). The version key is written `izanagi_version` (corrects decision 12). `config.env` takes over the keys that `docs/agents/jalon.md` held, plus `izanagi_version` and one key per hook.
35. The `SubagentStop` hook lets through an implementer that returns the "blocked" or "question" status, because it has no green verification to show. It stops blocking after two refusals for the same subagent and warns the user instead (clarifies decision 17).
36. A milestone's closing no longer pushes a commit to the main branch, which the `PreToolUse` hook refuses. The minor version goes up on the milestone branch before the merge, and the tag is set on the merge commit.
37. For the same reason, a milestone's framing and plan are written on a `jalon/<short name>-cadrage` branch, merged into the main branch by a PR before the milestone branch is created. A milestone's slices do not touch the version: only the closing raises it.

### Decisions added on 2026-11-13, before 0.5

38. `state.env` receives three keys: `risque` (`faible`, `normal` or `eleve`, written without an accent because a script compares it), `issue` (the issue number of a `task` or `fix` flow) and `correctif` (clarifies decision 13).
39. At the low level, the single reviewer of decision 26 is the Standards reviewer. An Important finding is fixed without a second round.
40. The sensitive paths of decision 27 are a `chemins_sensibles` key of `config.env`, a list of patterns separated by commas. A script, `scripts/risk.sh`, computes the level kept for a diff: the declared level, or high if the diff touches a sensitive path. The model does not decide on its own that a path is sensitive.
41. A `task` flow goes through the `debut`, `travail`, `revue`, `test` and `cloture` phases. A `fix` flow outside a milestone starts with the `diagnostic` phase instead of `debut`. The journal of a flow outside a milestone is `.izanagi/journal/<flow>-<name>.md`.
42. A fix born from a milestone (decision 22) lives on a `fix/<name>` branch started from the milestone branch or from a slice. This branch keeps the milestone's `state.env`, like a slice branch, and adds the `correctif` key to it, which the fix removes before its merge. It has no state or phase of its own, and the version does not move.

### Decisions added on 2026-11-24, for 0.8.2

141. The milestone review takes the highest level of its slices and of its fixes, with `normal` at least. It looks for the gaps with the spec over the whole milestone: a milestone whose slices were all at the low level keeps the Spec reviewer (clarifies decision 26).
142. At the low level, an Important finding in the single round raises the kept level to `normal`. The review continues with the Standards and Spec reviewers and the limit of three rounds, the first one included. In round 2, the Spec reviewer reads the whole diff, which it has not seen yet. The calling phase then applies the normal level, manual test included (replaces decision 39 on this point). Before, the fix went out without a review or a manual test.

### Decisions validated on 2026-12-10, for 1.0

The model took decisions 38, 40 and 41 while writing the 0.5 plan, and 0.5.0 applied them before anyone validated them (#13). The user validated all three on 2026-12-10, as the code applies them. Since 0.10, the code uses English names:

- the `state.env` keys of decision 38 are `risk` (`low`, `normal` or `high`), `issue` and `fix`;
- the `config.env` key of decision 40 is `sensitive_paths`;
- the phases of decision 41 are `start`, `work`, `review`, `test` and `closing` for a `task`, and a `fix` outside a milestone starts with `diagnosis`.

The four decisions below record what the 0.5 code did beyond its plan (#7). The user validated them on the same day.

260. `fix` does not carry `disable-model-invocation`. That field would stop `milestone` from starting `fix` for test feedback. The skill's description tells the model to start it only when the user asks with `/izanagi:fix` or from `milestone`, and never just because a bug is mentioned.
261. A milestone fix does not write its review round or its level into `state.env`, which belongs to the milestone (decision 42). `review` notes them in the milestone journal, so `status` does not show them.
262. `fix` proposes the risk level after the diagnosis, not at the start: the cause helps choose the level, and the diagnosis runs without one (clarifies decision 26 for `fix`).
263. When the user gives up a `task` or a `fix`, the flow leaves neither state nor branch. It clears the state (for a milestone fix, it removes only the `fix` key), closes the PR if one exists and deletes the branch, locally and on the remote. The issue stays open unless the user asks to close it.

## Out of scope

- A project's release and deployment. The release stays in `jalon`'s closing.
- Harness evals, that is scenarios replayed on a reference project. Both topics are planned for a V2.
- The PR template, which stays on the roadmap.

## Costs

- Izanagi no longer receives the improvements of the source skills. An upstream fix is carried over by hand.
- The plugin goes from two skills to eleven, all to maintain and review.
- A versioned `state.env` adds a commit at each phase change.
- A project set up in 0.2 must go through `upgrade` in 0.4: without it, it keeps `docs/agents/jalon.md`, which the flows no longer read.
