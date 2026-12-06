---
name: fix
description: Drive a fix in an Izanagi project, from the diagnosis to the PR, with a red regression test before the fix. Only start it when the user asks with /izanagi:fix, or from izanagi:milestone for test feedback. Do not start it on your own because a bug is mentioned.
argument-hint: "[issue number or description of the bug]"
---

# Fix

You drive a fix of the current project: a diagnosis that proves the cause with a red test, the fix, a review, a PR. The branch is called `fix/<short name>`.

You start the cited `izanagi:*` skills yourself with the Skill tool. In an Izanagi project, they take precedence over any other skill with the same role.

**Language.** Speak to the user, and write the issue, the journal, the commits, the PR and the changelog, in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The journal line prefixes (`Correction:`, `Fix <name>:`) keep their English form.

**Settings.** Read `.izanagi/config.env` before any step. This skill names the settings by their label: the main branch (`branch`), the verification (`verification`), the manual test (`manual_test`), the version file (`version_file`).

**State.** You never write `.izanagi/state.env` yourself: you go through `bash "${CLAUDE_PLUGIN_ROOT}/scripts/state.sh"`, which this skill shortens to `state.sh`.

**Risk level.** `${CLAUDE_PLUGIN_ROOT}/references/risk.md` describes the three levels. You propose a level in section 4, normal by default, and the user confirms it. The review raises it to high if the diff touches a sensitive path.

## Two cases

A fix is born outside a milestone or inside a milestone. The whole skill depends on this case, which section 1 establishes.

| | Outside a milestone | In a milestone |
|---|---|---|
| Base | the main branch | the current branch, the milestone's or a slice's |
| State | its own: `flow=fix` | the milestone's, plus the `fix` key |
| Journal | `.izanagi/journal/fix-<short name>.md` | the milestone journal, or the slice journal `.izanagi/journal/<plan name>-t<N>.md` when the base is a slice branch (a milestone opened before 0.11 keeps its single journal) |
| Risk level | written in the state | noted in that journal |
| Version | the patch goes up | the version does not move |
| PR | to the main branch | to the base |

**Tracking commits.** A step makes one `chore(izanagi)` commit. Outside a milestone, write the journal lines as you go, leave them uncommitted, and let the next `state.sh set … --commit --with .izanagi/journal/fix-<short name>.md` carry them, with the state. The state is never committed alone for a change of review round: `review` commits the round with its journal lines. In a milestone, the journal lines go in the next commit that touches the journal (`state.sh set fix= --commit --with <journal>` at the end, or the review's round).

**Corrections.** When the user corrects an instruction, takes back a piece of work or recalls a rule, add a line `Correction: <what they took back, in one sentence>` to the table's journal, and commit it with the next journal line. The retrospective and the closing question use it.

## 1. Locate

Read `.izanagi/config.env`. If it is missing, point to `/izanagi:init`, or to `/izanagi:upgrade` if the project has a framework from before 0.4, and stop.

Run `state.sh get`, the first line that applies:

| Observation | Next |
|---|---|
| the state says `flow=fix` | resume this fix outside a milestone, at its phase: `diagnosis` at section 3, `work` at section 4, `review` at section 5, `test` at section 6, `closing` at section 7 |
| the state carries a `fix` key | resume this milestone fix. Read the milestone journal and `git log <base>..HEAD` to know where it stands |
| the state says `flow=milestone` | a fix **in a milestone** starts. The base is the current branch |
| the state says `flow=task` | say so and stop: test feedback on a small change is handled in `/izanagi:task` |
| no state | a fix **outside a milestone** starts. Check that the working tree is clean and that the repository has a remote, then go back to the up-to-date main branch, which is the base |

Outside a milestone, then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cve.sh" list` and handle its answer per "At the start of a flow" in `${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`. In a milestone, the milestone already did it.

End: you announce in one line the case, the base and whether you resume or start.

## 2. Branch and state

1. **Bug.** If the argument gives an issue number, read it (`gh issue view <n>`). Otherwise, have the user say the action that shows the bug, what they expected and what they saw. Outside a milestone, propose to create the issue, and create it with their agreement (`docs/agents/issue-tracker.md`).
2. **Short name.** Two to four lowercase words, separated by hyphens (`export-empty-date`).
3. **Branch.** Create `fix/<short name>` from the base.
4. **State.**
   - Outside a milestone: `state.sh start fix <short name>`, then `state.sh set issue=<n> --commit` if an issue exists, otherwise `state.sh set phase=diagnosis --commit`. The state starts at the `diagnosis` phase.
   - In a milestone: `state.sh set fix=<short name> --commit`. The state stays the milestone's: touch neither its phase nor its slice.

End: the branch exists, with its state committed.

## 3. Diagnosis

Start the `izanagi:diagnostician` subagent, with the action, the expected, the observed and the issue. It returns the cause and a red regression test, committed on the branch.

Read its report:

- **Cause proven.** Write in the journal the action that showed the bug and the cause in one sentence, then leave it for the next tracking commit. Outside a milestone, that commit creates the fix's journal.
- **No cause.** Present to the user what the diagnosis ruled out, and ask them what is missing to reproduce the bug.
- **The behaviour was never framed.** It is not a bug. Stop the fix:
  1. remove the state: `state.sh clear --commit` outside a milestone, `state.sh set fix= --commit` in a milestone;
  2. go back to the base and delete the `fix/<short name>` branch with `git branch -D`, since it is not merged;
  3. outside a milestone, propose `/izanagi:task`. In a milestone, hand back to `izanagi:milestone`, which runs a short round of `izanagi:grilling` and writes the decision.

End: the cause is proven by a committed red test.

## 4. Fix

1. Propose the risk level from `references/risk.md`, normal by default, and have the user confirm it. If you come back here after a test that still shows the bug, keep the level already confirmed, without asking again. Outside a milestone, run `state.sh set phase=work risk=<level> --commit --with .izanagi/journal/fix-<short name>.md`, on resume too, so the state says the current phase. In a milestone, write nothing in the state, which is the milestone's: add the line `Fix <short name>: level <level>` to the journal of the table above, once per fix; the next tracking commit carries it.
2. Start an `izanagi:implementer` subagent. Its brief: the diagnosis report, the regression test to make pass, the instruction to fix only this cause, and the absolute path of `${CLAUDE_PLUGIN_ROOT}/references/languages/index.md`. A plugin hook runs the verification again when it stops.
3. Read its report. With the status "question" or "blocked", answer or ask the user, then start an implementer again with the answer.

Then run the full verification, `<verification> --full`, before the review. Keep its output for the PR body.

End: the regression test passes, the full verification is green, the fix is committed.

## 5. Review

Outside a milestone, run `state.sh set phase=review round=0 --commit --with .izanagi/journal/fix-<short name>.md`. In a milestone, do not change the phase.

First compute the retained level with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <base> <declared level>`. A sensitive path can raise the diff to `high`. `review` computes this level again in turn, which costs nothing.

Only at the `high` level, then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/mutation.sh" <project> <base>` and keep its output, which is the mutation report. The base is the main branch, or the milestone branch for a fix born from a milestone. The script never makes the review fail.

Start `izanagi:review`, with the mutation report if it exists, the base as base, the diagnosis report and the issue as the Spec axis, the journal, and the risk level. Apply from then on the level `review` announces.

In a milestone, `review` writes neither the round nor the level into the state: it sees the `fix` key and leaves the milestone's state as it is. It notes the number of rounds and the retained level in the milestone journal.

End: the review is over, and at the high level the user has read the diff.

## 6. PR and test

1. **Version.** Outside a milestone, bump the patch in the version file (`${CLAUDE_PLUGIN_ROOT}/references/versions.md`) and commit. If the branch's version is already ahead of the main branch, you bumped it on an earlier pass: do not bump it again. In a milestone, do not touch the version.
2. **PR.** Push the branch. If the PR already exists (`gh pr view` succeeds), update its body with `gh pr edit --body-file`. Otherwise, open it: `gh pr create --base <base>`, body passed through `--body-file`. The body follows the four headings of the project's `.github/pull_request_template.md`: the first says the action that showed the bug and the fix, the second says the cause, the third pastes the full verification output, the fourth gives the retained level. It ends with `Closes #<n>` if an issue exists. In a milestone, the PR's base is the milestone branch, where this line closes nothing: step 4 of "In a milestone" closes the issue.
3. Outside a milestone, run `state.sh set phase=test --commit --with .izanagi/journal/fix-<short name>.md` and push.
4. **Test.** The user repeats the action that showed the bug, from the branch. If the review retained the low level, there is no test: go to the closing.

If the bug is still there, resume at section 3 with what the user saw.

End: the PR is open and the user confirms the bug is gone.

## 7. Closing

**Outside a milestone.**

1. Run `state.sh set phase=closing --commit --with .izanagi/journal/fix-<short name>.md`.
2. **Lesson.** If the state's review round is 2 or more, or if `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refusals.sh" fix/<short name>` prints a line, ask the user: "a lesson to keep?", citing what was costly. On a yes, start `izanagi:retro` with the Skill tool for that lesson only: it writes it and commits it on the branch. Otherwise, ask nothing.
3. **Publishing.** Ask the user: "publish this fix?". On a no, change nothing. The fix has no tag, and step 8 is skipped, as is the changelog writing that follows. On a yes, first pass the CVE gate: run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cve.sh" check` and follow "The gate" of `${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`, since no tag goes out while it stops the flow. Then write the patch's section in `CHANGELOG.md`: `## [X.Y.Z] - <today's date>`, with the version section 6 bumped, one line under the Fixed category (`### Fixed` in English, its translation in the language of the `language` key, `### Corrigé` in French), which says what the project's user no longer sees. If `CHANGELOG.md` does not exist, create it with its header as `izanagi:milestone` does. Commit the section (`docs: changelog <version>`). `release.yml` fails without it, and it must be on the merge commit before the tag.
4. Run `state.sh clear`, without `--commit`, and delete the journal with `git rm -f --ignore-unmatch`, which works even if a journal line is not committed or if the journal does not exist. Then run `git add -u -- .izanagi`, which stages the deletion of the state. Check that `git ls-files .izanagi` lists neither `state.env` nor the journal, then make a single commit `chore(izanagi): end of fix <short name>` and push.
5. Read the version of the up-to-date main branch again (`references/versions.md`): if another PR took the same patch, bump it again before merging, and carry the number into the changelog section's title if you wrote it.
6. Merge the PR into the main branch, with the user's agreement, once its CI is finished and green on the commit of step 4 ("Waiting for the CI", outside steps).
7. Go back to the up-to-date main branch, then delete the `fix/<short name>` branch, locally and on the remote.
8. If the user wanted to publish, set the tag `vX.Y.Z` on the merge commit once `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cve.sh" check` passes again, since an alert may have come in since step 3 ("The gate" of `${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`), then ask for their agreement before pushing it. After the push, say that `release.yml` publishes the release. If the `Deployment` line of `docs/agents/harness.md` carries a command (and not "to define"), propose `gh workflow run deploy.yml -f tag=vX.Y.Z` and only run it with the user's agreement.

**In a milestone.**

1. Add the line `Fix <short name>: <cause in one sentence>` to the journal of the table above. Do not ask the lesson question: the milestone retrospective will read this journal.
2. Run `state.sh set fix= --commit --with <the journal of the table above>`, which removes the key and commits the pending journal lines in the same commit. Check with `git diff <base> -- .izanagi/state.env` that the state no longer differs from the base's except by its date, then push.
3. Merge the PR into the base, with the user's agreement, once its CI is finished and green ("Waiting for the CI", outside steps).
4. If an issue exists, close it: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/slices.sh" close <n> <PR number>`, which closes it with the comment `Merged in #<PR number>.`. GitHub only closes an issue named by `Closes #<n>` on a merge into the default branch, and the base here is the milestone branch.
5. Go back to the up-to-date base, then delete the `fix/<short name>` branch, locally and on the remote.
6. Hand back to the `izanagi:milestone` phase that started the fix.

End: the PR is merged, the fix branch deleted, and the base carries neither a fix state nor a `fix` key.

## Outside steps

- **Conflict.** A rebase or a merge in conflict goes through `izanagi:merge-conflicts`.
- **Waiting for the CI.** Before proposing to merge a PR, wait for its CI to finish: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wait-ci.sh" <PR number>`. The script waits for the checks of the last commit to appear, then to finish. Code 0: propose the merge. Code 1: do not propose it, show the red checks, fix on the PR's branch, push, then wait again. Code 3 (no check) or 4 (timeout): show the output to the user and only merge if they ask. "no checks reported" right after a push does not mean the CI is green.
- **Push refused.** A plugin hook refuses a `git push` aimed at the main branch. Do not work around it.
- **Abandon.** If the user gives up the fix, leave neither state nor branch. Outside a milestone: `state.sh clear --commit`. In a milestone: `state.sh set fix= --commit`. Then close the PR if it exists (`gh pr close`), go back to the base and delete the `fix/<short name>` branch, locally with `git branch -D`, since it is not merged, and on the remote. In a milestone, note the abandon in that journal.
- **Second bug found along the way.** Do not fix it in this branch. Open an issue with the user's agreement, or note it in that journal.
