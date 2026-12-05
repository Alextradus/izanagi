---
name: task
description: Drive a small change in an Izanagi project, from the issue to the PR, without spec or plan. Framing in a few questions, tested implementation, review according to the risk level.
disable-model-invocation: true
argument-hint: "[issue number or description of the change]"
---

# Task

You drive a small change of the current project: an issue, a `task/<short name>` branch, a PR to the main branch. A small change fits in one slice and is tested at a single seam. You write neither spec nor plan. What goes beyond that size is a milestone.

You start the cited `izanagi:*` skills yourself with the Skill tool. In an Izanagi project, they take precedence over any other skill with the same role.

**Language.** Speak to the user, and write the issue, the journal, the commits and the PR, in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The journal line prefixes (`Correction:`) keep their English form.

**Settings.** Read `.izanagi/config.env` before any step. This skill names the settings by their label: the main branch (`branch`), the verification (`verification`), the manual test and its location (`manual_test`, `test_location`), the size of a slice (`slice_size`), the version file (`version_file`).

**State.** The change's state is in `.izanagi/state.env`, versioned on the `task/<short name>` branch. You never write it yourself: you go through `bash "${CLAUDE_PLUGIN_ROOT}/scripts/state.sh"`, which this skill shortens to `state.sh`. With `--commit`, the script commits that file alone. With `--commit --with <journal>`, it commits the journal's pending lines in the same commit, so a step makes one tracking commit (`chore(izanagi)`), not one for the state and one for the journal. Write the journal lines as you go, leave them uncommitted, and let the next `state.sh set … --commit --with .izanagi/journal/task-<short name>.md` carry them. Never commit the state alone when only the review round changed: `review` commits the round with its journal lines.

**Journal.** The framing, the dismissed findings and the test feedback go in `.izanagi/journal/task-<short name>.md`, versioned on the branch. The closing deletes it with the state.

**Corrections.** When the user corrects an instruction, takes back a piece of work or recalls a rule, add a line `Correction: <what they took back, in one sentence>` to the journal, and commit it with the next journal line. The closing question uses it.

**Risk level.** `${CLAUDE_PLUGIN_ROOT}/references/risk.md` describes the three levels. The level sets the review and the manual test.

## 1. Locate

Read `.izanagi/config.env`. If it is missing, point to `/izanagi:init`, or to `/izanagi:upgrade` if the project has a framework from before 0.4, and stop.

Run `state.sh get`:

- **The current branch carries a `task` flow.** Resume at the phase the state gives: `start` at section 3, `work` at section 4, `review` at section 5, `test` at section 6, `closing` at section 7.
- **It carries another flow.** Say which and stop: a change does not start on a milestone's or a fix's branch.
- **No state.** Check that the working tree is clean (`git status --porcelain`) and that the repository has a remote, then go back to the up-to-date main branch.

Then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/cve.sh" list` and handle its answer per "At the start of a flow" in `${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`.

End: you know whether you resume a change or start one, and you announce it in one line.

## 2. Issue and branch

1. **Issue.** If the argument gives a number, read the issue (`gh issue view <n>`). Otherwise, propose an issue title and body from the description, and create it with the user's agreement (`docs/agents/issue-tracker.md`).
2. **Short name.** Two to four lowercase words, separated by hyphens, taken from the issue title (`export-csv-dates`).
3. **Branch.** Create `task/<short name>` from the up-to-date main branch.
4. **State.** Run `state.sh start task <short name>`, then `state.sh set issue=<n> --commit`.

End: the branch exists, with its state committed.

## 3. Framing

Start `izanagi:grilling` on the change, for five questions at most. You look for four answers:

- **what the change does**, in one or two sentences the user confirms;
- **the seam**: the interface through which a test proves it, and its layer (`unit`, `integration` or `functional`, per the "Layers" section of the `tdd` skill);
- **the end criterion**: what the user will be able to do or see once the change is merged;
- **the risk level**, which you propose from `references/risk.md` and the user confirms.

**Guardrail.** Stop the framing if the planned change goes beyond the size of a slice or touches several seams. Say why, then:

1. run `state.sh clear --commit`;
2. go back to the main branch and delete the `task/<short name>` branch with `git branch -D`, since it is not merged;
3. propose `/izanagi:milestone`, and leave the issue open.

Otherwise, write the four answers in `.izanagi/journal/task-<short name>.md`, under the issue title, and do not commit it yet: the next state commit (section 4, step 1) carries it.

End: the user has confirmed the four answers, and the journal carries them.

## 4. Work

1. Run `state.sh set phase=work risk=<level> --commit --with .izanagi/journal/task-<short name>.md`. If you come back here after test feedback, keep the level the state already carries (`state.sh get risk`): the review may have raised it.
2. Write the implementer's brief: the title and number of the issue, the four framing answers, the seam and its layer, the instruction to do nothing else, and the absolute path of `${CLAUDE_PLUGIN_ROOT}/references/languages/index.md`.
3. Start an `izanagi:implementer` subagent with this brief. A plugin hook runs the verification again when it stops and sends it back to work if it fails.
4. Read its report. With the status "question" or "blocked", answer or ask the user, then start an implementer again with the answer. With the status "done with concerns", note the concerns in the journal.

**Without code.** A low-level change that only touches documentation or configuration is done without a subagent: do it yourself, run the verification, commit.

Then run the full verification, `<verification> --full`, before the review. Keep its output for the PR body.

End: the change is committed on the branch, the full verification green.

## 5. Review

1. Run `state.sh set phase=review round=0 --commit --with .izanagi/journal/task-<short name>.md`.
2. Compute the retained level with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <main branch> <declared level>`. A sensitive path can raise the diff to `high`. `review` computes this level again in turn, which costs nothing.
3. Only at the `high` level retained in step 2, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/mutation.sh" <project> <main branch>` and keep its output, which is the mutation report. The script never makes the review fail.
4. Start `izanagi:review`, with the mutation report if it exists, the main branch as base, the issue and the journal's framing as the Spec axis, the journal, and the risk level.

`review` computes the retained level. It goes up to high if the diff touches a sensitive path of the project. Apply the level it announces from then on.

End: the review is over, and at the high level the user has read the diff.

## 6. PR and test

1. **Version.** Bump the patch in the version file (`${CLAUDE_PLUGIN_ROOT}/references/versions.md`): read the version on the up-to-date main branch just before, and commit (`chore: <version>`). If the branch's version is already ahead of the main branch, you bumped it on an earlier pass: do not bump it again.
2. **PR.** Push the branch. If the PR does not exist (`gh pr view` fails), open it: `gh pr create --base <main branch>`, body passed through `--body-file`. The body follows the four headings of the project's `.github/pull_request_template.md`: the first says what the change does, the second points to the issue, the third says how to try it and pastes the full verification output, the fourth gives the retained level. It ends with `Closes #<n>`. If it exists, update its body with `gh pr edit --body-file`.
3. Run `state.sh set phase=test --commit --with .izanagi/journal/task-<short name>.md` and push.
4. **Manual test.** The user tries the change with the manual test, from the branch. If the review retained the low level (`state.sh get risk`), there is no manual test: go to the closing.

Handle test feedback according to its nature:

- **Broken behaviour**: run `state.sh set phase=work --commit --with .izanagi/journal/task-<short name>.md`, then an `izanagi:implementer` subagent writes a red regression test, then the fix, on the same branch. If the cause is not obvious, first start the `izanagi:diagnostician` subagent. Then redo the review of section 5 on the added diff only, run `state.sh set phase=test --commit --with .izanagi/journal/task-<short name>.md` again, then push.
- **New expectation**: if it fits in the change, resume at section 4, then redo the review of section 5 on the added diff only. Otherwise, propose another issue.

Note each piece of feedback in the journal: the next state commit carries it.

End: the PR is open and the user accepts the change.

## 7. Closing

1. Run `state.sh set phase=closing --commit --with .izanagi/journal/task-<short name>.md`.
2. **Lesson.** If the state's review round is 2 or more, or if `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refusals.sh" task/<short name>` prints a line, ask the user: "a lesson to keep?", citing what was costly. On a yes, start `izanagi:retro` with the Skill tool for that lesson only: it writes it and commits it on the branch. Otherwise, ask nothing.
3. Run `state.sh clear`, without `--commit`, and delete the journal with `git rm -f --ignore-unmatch`, which works even if a journal line is not committed or if the journal does not exist. Then run `git add -u -- .izanagi`, which stages the deletion of the state. Check that `git ls-files .izanagi` lists neither `state.env` nor the journal, then make a single commit `chore(izanagi): end of task <short name>` and push.
4. Read the version of the up-to-date main branch again (`references/versions.md`): if another PR took the same patch, bump it again before merging.
5. Merge the PR into the main branch, with the user's agreement, once its CI is finished and green on the commit of step 3 ("Waiting for the CI", outside steps).
6. Go back to the up-to-date main branch, then delete the `task/<short name>` branch, locally and on the remote.

`task` never publishes. It sets no tag and does not write in `CHANGELOG.md`. The change goes into the next version published by `izanagi:milestone`, or by `izanagi:fix` for a fix.

End: the PR is merged, the issue closed, the main branch without state or journal, the change's branch deleted.

## Outside steps

- **Conflict.** A rebase or a merge in conflict goes through `izanagi:merge-conflicts`.
- **Waiting for the CI.** Before proposing to merge a PR, wait for its CI to finish: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wait-ci.sh" <PR number>`. The script waits for the checks of the last commit to appear, then to finish. Code 0: propose the merge. Code 1: do not propose it, show the red checks, fix on the PR's branch, push, then wait again. Code 3 (no check) or 4 (timeout): show the output to the user and only merge if they ask. "no checks reported" right after a push does not mean the CI is green.
- **Push refused.** A plugin hook refuses a `git push` aimed at the main branch. Do not work around it.
- **Abandon.** If the user gives up the change, leave neither state nor branch: run `state.sh clear --commit`, close the PR if it exists (`gh pr close`), go back to the main branch and delete the `task/<short name>` branch, locally with `git branch -D`, since it is not merged, and on the remote. Leave the issue open, unless they ask to close it.
- **Bug found along the way**, unrelated to the change: do not fix it here. Propose `/izanagi:fix` after the closing, or open an issue with the user's agreement.
