---
name: milestone
description: Drive a milestone from framing to tag, starting at each phase the Izanagi skill that belongs to it.
disable-model-invocation: true
argument-hint: "[framing|plan|slices|review|test|closing|convergent]"
---

# Milestone

You drive a milestone of the current project through six phases, in order (sections 2 to 7). Section 8 is a procedure the phases call. Each phase starts its skills and ends on a checkable criterion; move to the next one only when it is met.

You start the cited `izanagi:*` skills yourself with the Skill tool. In an Izanagi project, they take precedence over any other skill with the same role: do not start a skill from another plugin in their place. Only the user can type the `/…` commands without a prefix: propose them at the indicated moment.

A milestone is delivered in **slices**: each has its branch, its review, its PR to the milestone branch and its test by the user. The milestone branch only receives reviewed and tested slices, then goes to the main branch in one PR.

**Language.** Speak to the user, and write the spec, the plan, the journal, the commits, the PRs, the issues and the changelog, in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. Journal line prefixes and plan labels keep the English form the skills look for.

**Settings.** The project's own values are in `.izanagi/config.env`, one per line (`key=value`). Read the file before any phase. This skill names each setting by its label:

| Label | Key |
|---|---|
| the spec | `spec` |
| the place of the decisions | `decisions` |
| the plans | `plans` |
| the main branch | `branch` |
| the verification | `verification` |
| the manual test, and its location | `manual_test`, `test_location` |
| the size of a slice | `slice_size` |
| the version file | `version_file` |
| the language | `language` |
| the vault | `vault` |

**State.** The milestone's state is in `.izanagi/state.env`, versioned on the milestone branch. You never write it yourself: you go through `bash "${CLAUDE_PLUGIN_ROOT}/scripts/state.sh"`, which this skill shortens to `state.sh`. With `--commit`, the script commits that file alone. With `--commit --with <path>`, it commits the journal's pending lines in the same commit: a phase change makes one `chore(izanagi)` commit, not one for the state and one for the journal. On the milestone branch, when the milestone journal `.izanagi/journal/<plan name>.md` exists, add `--with .izanagi/journal/<plan name>.md` to the `state.sh set … --commit` of the review, test and closing phases, and leave its lines uncommitted until then. On a slice branch the slice journal goes the same way. The state is not recommitted when only the review round changed: `review` commits the round with its journal lines. The main branch never carries a state.

**Vault.** If the `vault` key gives a path, follow `docs/agents/vault.md` throughout the milestone. The steps that cite the vault only apply in that case.

**Optional skills.** Four skills from another plugin help at some steps: `mattpocock-skills:wizard`, `mattpocock-skills:prototype`, `mattpocock-skills:research` and `mattpocock-skills:codebase-design`. Start them if they are in your list of skills. Otherwise, do the fallback the step gives, without mentioning their absence.

**Journal.** Each slice has its own journal, `.izanagi/journal/<plan name>-t<N>.md`, versioned on the slice branch: `izanagi:task-loop` writes it, and it reaches the milestone branch with the slice. Nobody writes the milestone journal `.izanagi/journal/<plan name>.md` during the slices phase. The milestone review, the closing, the vault and `izanagi:retro` read the milestone journal, then the slice journals in slice order. A milestone opened before 0.11 keeps its single journal until it closes. The briefs, the reports and the diffs are in the plan folder, `.izanagi/journal/<plan name>/`, which git ignores.

## 1. Locate the milestone

Read the state before acting:

- `.izanagi/config.env`. If it is missing and `docs/agents/jalon.md` exists, the framework is from before 0.4: ask the user to run `/izanagi:upgrade` and stop. If both are missing, ask them to run `/izanagi:init`;
- `state.sh get`, which prints the current branch's state or exits with 1 if there is none;
- `git remote -v`. Without a remote, PRs are impossible: before the slices phase, have the remote repository created. With `mattpocock-skills:wizard`, start it. Otherwise, propose `gh repo create <name> --private --source . --remote origin` and run it with the user's agreement. Then push the main branch first, `git push -u origin <main branch>`, before any other branch: the first branch pushed becomes the remote's default branch, and the PRs target the main branch. The push hook lets this first push of the main branch through, since the remote does not have it yet;
- the current branch and `git log` of the main branch;
- the milestone plan in the plans and its journals (the milestone journal and the slice journals), if they exist.
- the CVE alerts of the repository: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cve.sh" list`, handled per "At the start of a flow" in `${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`.

Deduce the phase from git, the first line that applies:

| Observation | Phase |
|---|---|
| the argument names a phase | that one |
| the argument is `convergent` | the convergent review alone on the current branch, see below |
| the spec does not exist, or its decisions have nothing on this milestone | framing |
| decisions present, no plan | plan |
| plan with a slice not merged into the milestone branch | slices, at the step where the first unmerged slice stands. In `group`, with slice issues (section 1), the slice is the one section 1 picks, not the first unmerged one |
| all slices merged, no PR to the main branch | milestone review |
| PR to the main branch open, no acceptance from the user | test |
| the user accepted the milestone | closing |

Then compare with the state:

- **The state carries a `fix` key.** You are on the `fix/<name>` branch of a fix born from this milestone. Do not touch the state: start `izanagi:fix`, which resumes the fix, then come back to the milestone.
- **State and git agree.** Resume at the phase, the slice and the round the state gives.
- **They contradict each other.** Git wins. State the gap in one line, then fix the state with `state.sh set … --commit`. `set` changes neither the flow nor the name: if they are wrong, run `state.sh clear --commit`, then `state.sh start` as for a branch without a state.
- **A milestone branch has no state**, because the milestone started before 0.4. Create it from git: `state.sh start milestone <short name>`, then `state.sh set plan=<plan path> phase=<phase> slice=<N> --commit`.
- **No state on the main branch.** That is expected: framing and planning happen before the milestone branch.

Announce the phase and the observation in one line, then go on.

**In `group`.** These steps only apply when `team=group` in `.izanagi/config.env`; a missing key is `solo`, and `solo` gets none of them, no question and no `gh` call. `slices.sh` stands for `bash "${CLAUDE_PLUGIN_ROOT}/scripts/slices.sh"`; the milestone name it takes is the milestone's short name.

- Read your login once with `slices.sh whoami`. Logins compare without case.
- **Slice issues.** A milestone has slice issues if and only if its plan has `**Issue:**` lines (`git show <milestone branch>:<plan path>`, the path being the state's `plan` key). A milestone opened before the project switched to `group` has none: skip every issue step of this skill for it (no `slices.sh list`, no `slices.sh close`), and take its slices in the plan's order, as in `solo`.
- **Picking the slice.** In `group`, a milestone with slice issues always picks its slice the same way, with or without local state, owner or contributor, unless you are on your own slice branch, which resumes (section 4, step 1): otherwise run `slices.sh list <name>` and propose the first open slice assigned to the user whose `Depends on` slices, read in the plan, are all closed. Never propose a slice assigned to someone else, and never take the next slice in the plan's order. If the user asks for a slice assigned to someone else, say who carries it and offer `slices.sh assign <issue> <login>`, and run it only with their agreement. If no slice is assigned to the user and open, say so.
- **Without local state**, on a contributor's clone with no milestone branch checked out, run `status.sh` (see `izanagi:status`). The remote milestones are its `milestone "<name>"` lines without a `slice` field, leaving out the branches whose name ends in `-t<N>`: a slice branch that was restored from the milestone has no `slice` field either. Ask the user which one they take, check it out with `git switch milestone/<name>`, read its state, then pick the slice as above.
- **Owner.** The milestone's `owner` key in the state is the person who opened it. The owner carries the framing, the plan, the milestone review, the test, the closing, the tag and the retrospective. When the state's `owner` differs from your login, at one of those phases, say that the owner carries it and stop: other people take slices only. If the state has no `owner` (a milestone opened before 0.11), ask the user whether they own the milestone. If yes, answer it on the milestone branch before any slice branch is created: check it out, run `state.sh set owner=<login> --commit` and push, so that the restore before a merge keeps it. If no, they take slices only.

**Convergent review alone.** For a PR outside any milestone, start `izanagi:review` with the main branch as base, and the issue or the PR description as the Spec axis. `convergent` starts the same review as `/izanagi:review`. Its "Outside a milestone" section says what to do in a repository without `.izanagi/config.env`. End: the review converges and the PR is opened or updated.

## 2. Framing

If the spec does not exist yet, first start `izanagi:brainstorming`: it writes it at the path of the `spec` key. Then start `izanagi:grilling` and `izanagi:domain-modeling` together: the first runs the interview, the second says what to write during it. The writing is split this way:

- **Glossary**: `CONTEXT.md` at the root. Each settled term goes in at once, without implementation detail.
- **Decisions**: in the place of the decisions, dated, and carried into the section of the spec concerned. They replace ADRs: the repository has no `docs/adr/`. A notable decision also gets its note in the vault.

**Tools of a game.** In a game (`type` is `game` in `harness.md`), once the spec is approved, read the art and sound section of the GDD and the tool sheets of the plugin (`${CLAUDE_PLUGIN_ROOT}/references/tools/`). Propose the tools the milestone needs and, for each tool the user accepts:

1. Write its line in the `## Tools` section of `docs/agents/harness.md`, `- tool: <name> | <version> | <sources> -> <exports>`, with the sources in `assets/src/` (`- tool: aseprite | 1.3 | assets/src/sprites/*.aseprite -> assets/sprites/`). Remove `No tool yet.` with the first line.
2. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/game.sh" lfs .`: it adds the tool's Git LFS lines to `.gitattributes`.
3. Give the install command of the sheet for the current system, and run it only with the user's agreement. Nothing is installed without it.
4. Pass to `mattpocock-skills:wizard` what only the user can do: buying a licence (Aseprite), creating an account.

`bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" .` then checks each tool and its version. A tool already in `## Tools` is not proposed again; a later milestone adds a tool the same way.

**MCP servers of a game.** Then read the `## MCP` section of the engine sheet (`${CLAUDE_PLUGIN_ROOT}/references/engines/<engine>.md`) and of the sheet of each tool in `## Tools`, and propose their servers: what each lets an agent do, whether it is official or community, and what it can touch (an editor addon runs code in the editor and writes to the project). The user decides, server by server:

- A server the whole team uses goes in the project's `.mcp.json`, with a pinned version in its command (`npx @coding-solo/godot-mcp@<version>`, `uvx mcp-for-blender@<version>`). Write it only with the user's agreement, and commit it with the framing.
- A server only this user wants stays in their local configuration (`claude mcp add` without `--scope project`), outside the repository.

No verification step depends on an MCP server: `check.sh`, the CI and the flows never call one, so a project without its servers still passes its checks. A server already in `.mcp.json` is not proposed again. `doctor.sh` checks that the command of each server of `.mcp.json` exists.

The framing is written on a `milestone/<short name>-framing` branch, because the main branch receives no direct push. Open a PR to the main branch with the spec, `CONTEXT.md` and, in a game, the GDD, and merge it with the user's agreement. If the plan follows in the same session, the same branch and the same PR also carry the plan.

End of phase: the frontier is empty, the user confirms the agreement, each decision is in the spec, and the spec and `CONTEXT.md` (if it received a term) are committed (`docs:`).

Go on to the plan in the same context window: the plan needs the framing's reasoning as it is, not a summary.

## 3. Plan

Start `izanagi:planning`. It writes the plan in the plans, has the seams and the slicing approved, and writes no version number.

A plan written before 0.3 keeps its shape. If it has no slices, it forms a single slice, and the tests each task names stand in for seams.

**In `group`, before the plan's PR is merged** (step 1 below), the owner has the slices assigned and the issues created:

1. Run `slices.sh collaborators` and propose an assignment of the slices to these logins. The user approves it or changes it.
2. Run `slices.sh setup <short name>`: it creates the `slice` label and the GitHub milestone if they are missing.
3. For each slice, write a body file with the slice's `Try it`, `Risk` and `Depends on` lines and the plan's path. Run `slices.sh create <short name> <N> <login> "<short name>: slice <N>, <behaviour delivered>" <body file>`; it prints the issue number. Write `slice` in the project's language.
4. Write `**Issue:** #<number>` under each slice's heading in the plan and commit it. Then go on with step 1 below: the milestone branch is created after the merge, so it carries the plan with its issue numbers.

When the owner changes the plan after the issues exist, bring them in step: a new slice gets `slices.sh create`, assigned with the user's agreement; a removed slice has its issue closed with `slices.sh drop <issue>`, which comments `Removed from the plan.`; a changed slice gets `slices.sh edit <issue> <body file>`. Commit the `**Issue:**` lines of the new slices.

Once the plan is approved:

1. Commit the plan on the framing branch and have its PR merged.
2. Create the milestone branch `milestone/<short name>` from the up-to-date main branch.
3. Run `state.sh start milestone <short name>`, then `state.sh set plan=<plan path> phase=slices --commit`.
4. Push the milestone branch.

End of phase: seams (with a layer at each seam) and slices approved, plan merged into the main branch, milestone branch created with its state and pushed.

## 4. Slices

Handle the slices in the plan's order, except in `group` for a milestone with slice issues, where section 1 picks them ("Picking the slice"). The milestone branch keeps `phase=slices` and no slice field during this phase: each slice branch writes its own `slice`, `round` and `risk`. Read your login once at the start of the phase, with `gh api user --jq .login`. For each slice:

1. **Branch**: first run `git fetch`. If it fails, warn and go on. Look for the branch `<milestone branch>-tN` on the remote (`git branch -r --list "origin/<milestone branch>-tN"`) and for an open PR with that head (`gh pr list --head <milestone branch>-tN --json number,author`). The branch or the PR is the user's own when its author's login equals the user's, compared without case: the author of a PR is `author.login`, the author of a branch with no PR is `gh api repos/{owner}/{repo}/commits/<branch> --jq .author.login`. If it is the user's own, check it out and resume it without asking: it is the same person on another machine. Keep the `slice` and the `round` of its state. If it is another person's, say whose it is and ask the user before going on. If `gh` gives no login, say so and ask the user instead of resuming. If neither exists, create `<milestone branch>-tN` from the up-to-date milestone branch. For a new slice only, run `state.sh set slice=<N> round=0`, without `--commit`: the slice review's first round commits it with the journal. In `group`, with slice issues, the slice is the one section 1 picks ("Picking the slice"), not the next one in the plan's order; the issue number is the `**Issue:** #N` line under its heading in the plan.
2. **Tasks**: start `izanagi:task-loop` on the slice's tasks. It hands back after the last task, with the verification green on the slice branch.
3. **Review**: start `izanagi:review`, with the milestone branch as base, the plan's slice as the Spec axis, the journal, and the slice's risk level. The plan gives this level on the slice's `**Risk:**` line (`**Risque :**` in a plan from before 0.10, `${CLAUDE_PLUGIN_ROOT}/references/risk.md`). A slice without that line, in a plan from before 0.5, is at the normal level. A plan from before 0.10 writes `faible` or `élevé`: pass `low` or `high` to `review` and the scripts.
4. **Slice PR**: `gh pr create --base <milestone branch>`, body passed through `--body-file` (`docs/agents/issue-tracker.md`). The body follows the four headings of the project's `.github/pull_request_template.md`: the first says what the slice does, the second points to the decision, the third gives how to try it (commands and actions) and pastes the verification output, the fourth gives the slice's level. In a game, when the slice has a `**Playtest:**` line in the plan, copy it under the third heading.
5. **Targeted test**: first, if the slice has a `**Test data:**` line in the plan, check that the data exists (`test -e <path>`), before the user runs anything. If it is missing, say where the plan says it comes from, ask the user to provide it or to choose another, and note it in the slice journal (`Test data: missing, <what was done>`). Never start the targeted test on a path that does not exist, and never create a stand-in without the user's agreement. Then the user tries the slice with the manual test, from the slice branch. In a game, when the slice has a `**Playtest:**` line, go through it with the user, action by action: each expected feedback is seen or heard, or it is a test feedback. Handle their feedback per section 8. A slice whose review retained the low level has no targeted test: go to the merge.
6. **Merge**: on the slice branch, add the line `Slice N: merged, <k> review rounds, level <retained level>` to the slice journal (for a milestone opened before 0.11, to its single journal `.izanagi/journal/<plan name>.md`), without committing it. Run `state.sh restore <milestone branch> --with <the slice journal>` (it reads `origin/<milestone branch>` when the local branch does not exist): one commit holds the restored state and the line, so that the slice PR does not change `.izanagi/state.env`. Push. With the user's agreement, merge the PR into the milestone branch, once its CI is finished and green ("Waiting for the CI", outside phases). Write nothing on the milestone branch after the merge: the journal line and the state were already in the slice. Add the slice to the milestone's note in the vault. In `group`, for a milestone with slice issues, once the merge is done, run `slices.sh close <issue> <PR number>`: `Closes #N` only acts on a merge into the main branch, so the issue is closed by hand, with the comment `Merged in #<PR number>.`.

End of phase: all slices merged into the milestone branch, the verification green on that branch.

## 5. Milestone review

In `group`, only the owner carries this phase (section 1): for anyone else, say so and stop. The slices have already passed their review. This one looks for what they could not see one by one: the gaps to the spec across the whole milestone and the defects between slices.

1. On the milestone branch, run `state.sh set phase=review round=0 --commit`, with `--with` the milestone journal when it exists.
2. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/mutation.sh" <project> <main branch>` and keep its output, which is the mutation report. The script never makes the review fail. Then start `izanagi:review`, with the mutation report, the main branch as base, the spec sections specific to the milestone as the Spec axis (in a game, with the GDD sections named on the spec's `**GDD:**` line), the journals (the milestone journal, then the slice journals in slice order), and the highest risk level among the journals' `Slice N: merged` and `Fix <name>: level` lines (`Tranche N : fusionnée` and `Correctif <nom> : niveau` in a journal from before 0.10). If one of these lines has no level, take the highest of the plan's `**Risk:**` lines. Pass this level with `normal` at minimum: the milestone review looks for gaps to the spec, and it needs the Spec reviewer even if every slice was at the low level.
3. **Major version and audit.** Ask the user once whether this milestone gives a new major version, and write the line `Major version: yes` or `Major version: no` in the milestone journal, in English whatever the language, since section 7 reads it. On resume, a journal that already has the line is not asked again. Then propose `/izanagi:audit` (`${CLAUDE_PLUGIN_ROOT}/skills/audit/SKILL.md`):
   - as the recommended choice, with the whole project as scope, when the `Deployment` line of `docs/agents/harness.md` carries a command (not "to define"), when `git tag -l 'v*'` prints nothing (first release), or when the journal says `Major version: yes`. Say which of these applies. On a refusal, note `Audit: declined, <the user's reason>` in the journal;
   - otherwise with `--since <main branch>` as scope, the milestone's changes. On a refusal, note `Audit: declined`.

   The audit never blocks the milestone. Each confirmed finding goes through section 8 as broken behaviour, before the verification.

   Next to the audit proposal, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cve.sh" check`, so that a blocking alert shows before the PR and not at the closing only. On code 1, show the blocking alerts and propose their ways out as "The gate" of `${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md` says. The review goes on, since the gate itself is at the closing.
4. Run the verification on the milestone branch. It must pass before the PR.
5. Push the milestone branch, then open the PR: `gh pr create --base <main branch>`, body passed through `--body-file`. The body follows the four headings of the project's `.github/pull_request_template.md`: the first summarises the milestone slice by slice, the second points to the spec, the third says how to try it and pastes the verification output, the fourth gives the retained level.
6. Run `state.sh set phase=test --commit`, with `--with` the milestone journal, and push.

End of phase: PR to the main branch open, review converged, audit run or its refusal noted, vault up to date.

## 6. Milestone test

In `group`, only the owner carries this phase (section 1): for anyone else, say so and stop. The user tests the whole milestone with the manual test, first of all the interactions between slices. Handle their feedback per section 8.

End of phase: the user explicitly accepts the milestone.

## 7. Closing

In `group`, only the owner carries the closing, the tag and the retrospective (section 1): for anyone else, say so and stop. Once the acceptance is received, everything that changes a file happens on the milestone branch, before the merge. The main branch only receives the PR's merge and the tag.

1. Run `state.sh set phase=closing --commit`, with `--with` the milestone journal. In a game, then read the GDD (`gdd` key of `.izanagi/config.env`) with the user: it must describe the game as merged, including what the test feedback changed. Commit its changes on the milestone branch (`docs: gdd`). Then pass the CVE gate: run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cve.sh" check` and follow "The gate" of `${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`. No step of the closing runs while it stops the flow.
2. Bump the version and commit (`${CLAUDE_PLUGIN_ROOT}/references/versions.md`): the next major, with minor and patch at zero (0.11.0 gives 1.0.0, 1.4.0 gives 2.0.0), when the milestone journal has the line `Major version: yes`; the next minor otherwise.
3. Write the version section in `CHANGELOG.md`. Title: `## [X.Y.Z] - <today's date>`, where `X.Y.Z` is the version step 2 just bumped. Write the categories and the lines in the language of the `language` key: `### Added`, `### Changed`, `### Fixed` and `### Removed` in English, their translation in another language (`### Ajouté`, `### Modifié`, `### Corrigé`, `### Retiré` in French). Take the material from the PRs merged into the main branch since the last tag (`gh pr list --state merged --limit 1000 --base <main branch> --search "merged:>=<tag date>"`, the tag date coming from `git log -1 --format=%cs <last tag>`). Leave out those the tag already contains, merged the same day before it. If there is no tag yet, first release, take all merged PRs. Also take the slice PRs, which target the milestone branch (`gh pr list --state merged --limit 1000 --base <milestone branch>`). Write one line per change visible to the project's user, under the category that fits it, without copying a commit title. Leave out empty categories. If `CHANGELOG.md` does not exist, create it with its header (`# Changelog`, or its translation, then a sentence saying the file follows Keep a Changelog). Show the section to the user, fix it per their remarks, then commit it on the milestone branch (`docs: changelog <version>`). `release.yml` fails without this section, and it must be on the merge commit before the tag.
4. Read `CONTEXT.md` again: each term the milestone introduced is in it, defined by its meaning for the user. Commit if it changes.
5. Do the vault's end of milestone (`docs/agents/vault.md`), which reads the milestone journal, then the slice journals.
6. Start `izanagi:retro` with the Skill tool, on the milestone branch. It reads the milestone journal and the slice journals, the reports of the plan folder, the hooks' refusals and the branch's git history, proposes rules to the user and commits those they accept on the milestone branch. Push the branch.
7. Run `state.sh clear`, without `--commit`, and delete the journals (every `.izanagi/journal/<plan name>*.md`: the milestone journal and the slice journals) with `git rm -f --ignore-unmatch`, which works even if a journal line is not committed or if a journal does not exist. Then run `git add -u -- .izanagi`: `clear` deletes `state.env` without removing it from the index, and without this command the state would go into the merge. The `-u` option only takes tracked files: another milestone's untracked journal stays out of the commit. Check that `git ls-files .izanagi` lists neither `state.env` nor the journal, then make a single commit `chore(izanagi): end of milestone <short name>` and push the milestone branch.
8. Merge the PR into the main branch, with the user's agreement, once its CI is finished and green on the commit of step 7 ("Waiting for the CI", outside phases).
9. Go back to the up-to-date main branch. Set the tag `vX.Y.Z` on the merge commit, then ask the user for their agreement before pushing it. After the push, say that `release.yml` publishes the release. `release.yml` builds the deliverable of the project's type and attaches the notes taken from `CHANGELOG.md`. If the `Deployment` line of `docs/agents/harness.md` carries a command (and not "to define"), propose `gh workflow run deploy.yml -f tag=vX.Y.Z` and only run it with the user's agreement.
10. Delete the plan folder, the slice branches and the milestone branch, locally and on the remote.
11. If a `## For the plugin` section of `docs/standards/` has at least one rule, tell the user in one line, and propose `/izanagi:contribute <language>`. Do not start it yourself: only the user starts it.

End of phase: tag pushed, vault closed, retrospective done, the main branch without state or journal, milestone branches deleted.

## 8. Test feedback

Applies to the targeted test of a slice as well as to the milestone test. Handle each piece of feedback according to its nature:

- **Broken behaviour**: start `izanagi:fix` from the tested branch, with the action, the expected and the observed. It creates a `fix/<name>` branch from that branch, adds the `fix` key to the milestone's state, proves the cause with a red test, fixes, has it reviewed and opens a PR to the tested branch. It hands back to you once the PR is merged. If it concludes the behaviour was never framed, it deletes its branch and hands back: then handle the feedback as an unframed expectation.
- **Unframed expectation**: a short round of `izanagi:grilling`, the decision in the place of the decisions, then the change by an `izanagi:implementer` subagent on the tested branch.
- **Any feedback**: the Manual test section of the milestone's note in the vault.

## Outside phases

- **Conflict.** A rebase or a merge in conflict goes through `izanagi:merge-conflicts`.
- **Waiting for the CI.** Before proposing to merge a PR, wait for its CI to finish: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wait-ci.sh" <PR number>`. The script waits for the checks of the last commit to appear, then to finish. Code 0: propose the merge. Code 1: do not propose it, show the red checks, fix on the PR's branch, push, then wait again. Code 3 (no check) or 4 (timeout): show the output to the user and only merge if they ask. "no checks reported" right after a push does not mean the CI is green.
- **Push refused.** A plugin hook refuses a `git push` aimed at the main branch. Do not work around it: go through a branch and a PR. Only the user changes `hook_push` in `.izanagi/config.env`.
- **Human step** (registry token, CI secret, account setting): with `mattpocock-skills:wizard`, start it. Otherwise, write the numbered steps for the user, with the address of each screen and the command that checks the result, and wait until they confirm each.
- **User commands**, to remind them of at the right moment if they have them: `/wait-what` when one of your explanations does not land, `/handoff` to carry work into another folder or tool, `/triage` for the issues they opened themselves.
