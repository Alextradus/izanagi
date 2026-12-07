---
name: review
description: Convergent review of a branch or a pull request, with or without the Izanagi framework. Start it with /izanagi:review, or from a flow. Two reviewers in parallel, one on the project's rules, the other on the spec, then fix rounds until a round with no Important finding, three rounds at most. The diff's risk level sets the number of reviewers and rounds. Started for a slice, a milestone, a small change, a fix or a PR outside any milestone.
argument-hint: "[<pull request number> | <base>]"
---

# Review

`/izanagi:review` runs in any git repository, with or without the Izanagi framework. The flows (`task`, `fix`, `milestone`, `task-loop`) also start it, and they give you the inputs below.

You run the review of a diff on two axes:

- **Standards**: does the code follow the project's written rules?
- **Spec**: does the code do what the spec asked, no less and no more?

A change can pass one axis and fail the other. Code can follow every rule and build the wrong thing, or do what was asked and break the project's conventions. Each axis has its own reviewer, so one does not hide the other.

The review converges in few rounds: the first round reads the whole diff, the next ones only read the fixes.

**Language.** Speak to the user, and write the journal lines and the issues, in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The finding labels (Important, Nit, Pre-existing, Judgment) stay as `finding.md` writes them.

## Inputs

The phase that calls you provides:

- the **base**: the branch or the commit the diff starts from;
- for a slice review, the **slice number** N and the **milestone branch**: the remote check needs them;
- the **Spec axis**: a text or a path (a slice of the plan, sections of the spec, an issue, a PR description);
- the **journal**, if it exists: for a slice, the milestone journal then the slice journal `.izanagi/journal/<plan name>-t<N>.md`, where review writes its lines;
- the **mutation report**, optional: the output of `mutation.sh`, which the phase ran before the review;
- the declared **risk level**: `low`, `normal` or `high`. Without a given level, take `normal`. A plan from before 0.10 writes `faible` or `élevé`: pass `low` or `high` to the scripts.

Read `.izanagi/config.env`: the `verification` key gives the verification, the `branch` key the main branch.

**Remote check before a slice review.** Run `git fetch` first. If it fails, warn and go on. Look for the remote branch `<milestone branch>-tN` and for an open PR with that head (`gh pr list --head <branch> --json number,author`). Read your login once, with `gh api user --jq .login`. The branch or the PR is yours when its author's login equals yours, compared without case: the author of a PR is `author.login`, the author of a branch with no PR is `gh api repos/{owner}/{repo}/commits/<branch> --jq .author.login`. If it is yours, resume it without asking: it is you on another machine. If it is another person's, say whose it is and ask the user before going on. If `gh` gives no login, say so and ask the user instead of resuming.

**Outside a milestone.** For a PR outside any milestone, the base is the main branch and the Spec axis is the issue or the PR description (see the Spec axis rule of "Arguments" when none exists). In a repository without `.izanagi/config.env`, take the repository's default branch and the verification that `CLAUDE.md` or `README.md` names, otherwise ask the user for it. In a repository without `.izanagi/config.env`, it writes nothing in the working tree, only under `.git/`. The number of rounds and the level go in the pull request description, or in your last message when there is no pull request.

## Arguments

Read them first, before section 1. This section applies when the user starts `/izanagi:review`. A flow that starts you gives the base and the Spec axis itself, so skip it.

- **No argument.** Review the current branch against the main branch: the `branch` key of `.izanagi/config.env`, otherwise the remote's default branch (`git symbolic-ref refs/remotes/origin/HEAD`, which prints `refs/remotes/origin/HEAD` pointing at `origin/<branch>`), otherwise ask the user.
- **A base.** Review the current branch against that base. Git must know it (`git rev-parse <base>`); otherwise say so and ask again.
- **A pull request number.** An argument made only of digits is a pull request number. Anything else is a base. The review needs `gh` logged in for a number: without it, say so and ask for the base instead. First decide the mode. Run `gh pr view <number> --json isCrossRepository,maintainerCanModify,headRefName` and `gh repo view --json viewerPermission`. The user can push to the pull request's branch when the pull request is not cross-repository, or when `maintainerCanModify` is true, and `viewerPermission` is `WRITE`, `MAINTAIN` or `ADMIN`. Otherwise run in findings-only mode (below).

**Full mode.** The current branch must be the head branch of that pull request (`headRefName`). If it is not, tell the user which branch they are on, and propose `gh pr checkout <number>`. Run it with their agreement. A review applies fixes, so it needs the branch checked out. If the working tree is dirty and the checkout fails, say so and stop: do not stash. Record the starting branch, and offer to return to it (`git switch <starting branch>`) in your last message.

**Findings-only mode.** The user cannot push to the pull request's branch (a fork without maintainer edits). Run the review without fix rounds. Do not check out the branch. Write the diff of section 1 from `gh pr diff <number>` instead of `git diff`, run one round, and skip sections 4 to 6: no fix, no issue, no commit. Write nothing to the pull request. Put the findings in your last message, and the number of rounds and the level with them.

**Spec axis.** The Spec axis is the pull request's description and the issues it closes. When no Spec axis was given and there is no pull request or issue (this also holds in an Izanagi project, where the milestone or the flows normally give it), ask the user what the change is meant to do, in one or two sentences, and take the answer as the Spec axis.

## 1. Prepare the diff

Check that the base exists (`git rev-parse <base>`) and that the diff is not empty. A wrong reference must fail here, not in two subagents.

The reviewers have no tool to run git. Write the diff to a file for them:

```bash
{ git log --oneline <base>..HEAD; git diff --stat <base>...HEAD; git diff <base>...HEAD; } > <file>
```

The three dots compare to the common ancestor. For a milestone, the file goes in the plan's folder, `.izanagi/journal/<plan name without extension>/`. Outside a milestone, it goes in `.izanagi/journal/outside-milestone/`. Git ignores both folders (`.izanagi/.gitignore`). In a repository without `.izanagi/`, write the file in `.git/izanagi-review/`, which git never tracks. The reviewers thus read the diff inside the repository.

**Mutation report.** If the phase provides one, write it next to the diff, in the same folder, as `mutation.txt`. The report lists the `survivor` lines, the `not mutated` lines and a final count. On TypeScript, Stryker runs the whole Vitest configuration. The functional layer can also kill mutants, so the number of survivors can be lower than the unit and integration layers alone would give.

## 2. Risk level

`${CLAUDE_PLUGIN_ROOT}/references/risk.md` describes the levels. In an Izanagi project, compute the retained level:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <base> <declared level>
```

The script returns the declared level, or `high` if the diff touches a sensitive path of the project, which it then names on its error output. Announce in one line the retained level and the paths that raised it. In a repository without `.izanagi/config.env`, propose the `normal` level and tell the user they can change it, then keep the level they choose. At the `high` level, the Security reviewer needs a type sheet and domains: ask for them as step 3 of section 1 of `skills/audit/SKILL.md` does (read it from `${CLAUDE_PLUGIN_ROOT}/skills/audit/SKILL.md`), with `supply-chain` proposed as the default domain.

The retained level sets what follows:

| Level | Reviewers | Rounds | After the review |
|---|---|---|---|
| `low` | `izanagi:reviewer-standards` only | one, unless Important (section 6) | nothing |
| `normal` | Standards and Spec | three at most | nothing |
| `high` | Standards, Spec and Security | three at most | the user reads the diff |

If the user changes the level during the review, apply the new level from the current round on.

## 3. First round

Start the `izanagi:reviewer-standards` and `izanagi:reviewer-spec` subagents in parallel. At the `high` level, also start `izanagi:reviewer-security`, in parallel with the other two. At the `low` level, start `izanagi:reviewer-standards` alone, and skip what this skill says about the Spec reviewer. Pass each one:

- the path of the diff file;
- to `izanagi:reviewer-standards` only, and in the first round only, the path of `mutation.txt` if it exists;
- the absolute path of `${CLAUDE_PLUGIN_ROOT}/references/finding.md`, which sets the shape and the labels of its findings;
- the dismissed findings noted in the journal for this milestone, so it does not bring them back;
- the minor findings the task reviews left in the journal, to confirm with a label or to dismiss.

The Spec reviewer also receives the Spec axis. The Standards reviewer reads `docs/CODING_STANDARDS.md`, `CLAUDE.md` and `docs/standards/` itself, and also receives the absolute path of `${CLAUDE_PLUGIN_ROOT}/references/languages/index.md`, which leads it to each language's general rules. The Security reviewer also receives the absolute paths of `${CLAUDE_PLUGIN_ROOT}/references/security/evidence.md`, of `${CLAUDE_PLUGIN_ROOT}/references/types/<type>.md`, where `<type>` is the application type given by `docs/agents/harness.md`, and of `${CLAUDE_PLUGIN_ROOT}/references/security/domains/<name>.md` for each name of the `**Security domains**` line of `harness.md`. For a project with several types, pass it each sheet. A `harness.md` without that line gives `supply-chain` only. In a repository without `.izanagi/config.env`, use the type and the domains the user gave in section 2.

Do not merge the reports and do not re-rank one against the other.

## 3b. Verify the security findings

At the `high` level, once `izanagi:reviewer-security` has answered, start one `izanagi:security-verifier` subagent per Important finding of its report, all in parallel, and announce it in one line (`<n> security verifiers started`). Pass each one:

- the finding alone, with its file and line and its `Class`, `Trace`, `Principal`, `Boundary` and `Result` lines, copied word for word, without the rest of the report;
- the same paths as the Security reviewer: `evidence.md`, the type sheets and the domain files;
- the path of the diff file.

Each verifier returns a verdict. Section 4 handles the finding according to it:

- `confirmed`: the finding stays Important, with the verifier's record, whose wording replaces the reviewer's;
- `to validate`: the finding becomes a Judgment that names the missing fact and the check of the verifier's record;
- `rejected`: the finding is dismissed. Note it in the journal with the verifier's reason.

The Security reviewer's Judgments and Nits go to section 4 without a verifier. Without an Important security finding, skip this section.

## 4. Handle each finding

If the Spec reviewer lists requirements "not checkable from the diff", check each yourself before continuing, in the unchanged code or in the other slices. A missing requirement becomes an Important finding.

Handle each finding according to its label:

- **Important**: have it fixed by an `izanagi:implementer` subagent, like a task. A bug class is fixed on all its occurrences, searched in the whole repository, not only those the reviewer cites. If you think the finding is wrong or intended, present it to the user with your reason and apply their answer.
- **Nit**: fix it if it fits in one line, otherwise leave it.
- **Pre-existing**: open an issue (`docs/agents/issue-tracker.md`; when that file does not exist, propose `gh issue create` and run it with the user's agreement) and leave the code as it is in this branch.
- **Judgment**: present it to the user and apply their answer.

Note each dismissed finding in the journal, with its reason. Outside a milestone, without a journal, note them in the PR description.

## 5. Verify

Run the verification. The `izanagi:implementer` subagents have already committed their fixes. In a flow, that is on a branch that carries a state (milestone, `task` or `fix`), you then commit the round in one `chore(izanagi)` commit, the state and the lines added to the journal together: run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/state.sh" set round=<round number> risk=<retained level> --commit --with <the journal>`. On a slice branch, add `--with <the plan>`: the task lines and the ticks of the plan that `izanagi:task-loop` left uncommitted go in this commit. If the round changed neither the round nor the level in the state (a second `set` with the same values), the commit holds the journal lines alone; with no journal line either, there is no commit. `/izanagi:status` reads the committed state: an uncommitted round does not show there. Closing a flow deletes its journal with `git rm`, which refuses a modified file: leave no journal line outside a commit.

**Milestone fix.** If the state carries a `fix` key, it is the milestone's state, not that of the fix under review. Write neither the round nor the level into it: only commit the journal lines, where you also note the retained level.

## 6. Next rounds

**`low` level.** If the single round returns no Important, the review stops there. If it returns one, the retained level goes up to `normal` (`${CLAUDE_PLUGIN_ROOT}/references/risk.md`): announce it in one line, with the finding that raised it. Round 1 counts, the cap stays three rounds, and the state gets `risk=normal` when the round is committed (section 5). In round 2, start Standards and Spec. Standards reads the fixes, as below. Spec has read nothing yet: it receives the whole diff from the original base, written to a new file. The phase that called you then applies the `normal` level, manual test included.

At the `normal` and `high` levels, start the first round's reviewers again with the same pieces, plus the list of the previous round's Important findings, word for word. The same list goes to each reviewer, and each answers on the findings of its axis. Check again yourself what the Spec reviewer says is not checkable from the diff. At the `high` level, the new Important findings of `izanagi:reviewer-security` go through section 3b before section 4; its answers on the previous round's findings do not. The base becomes the last commit read in the previous round, so they only read the fixes. Write this new diff to a new file. Do not run the mutation again and no longer pass `mutation.txt`.

The review has converged when a round returns no Important.

**Fixes applied after convergence.** When the Nits and Judgments of the converging round were fixed (section 4), their diff has not been reviewed yet. Start `izanagi:reviewer-spec` alone on it: the diff from the last commit read, written to a new file, the list of the applied findings word for word, and the implementer's report, which states any deviation from its brief (a test asked for that could not fail, a change outside the finding). It checks that each fix does what the finding asked and nothing else, and judges each deviation. This round does not count toward the cap of section 7. An Important it returns is fixed like any Important, then the same short round runs on that fix. Note it in the journal: `Round <n>: Spec on the applied Nits and Judgments, <k> Important`, and commit it as in section 5.

## 7. Cap

If the third round still returns an Important, stop the rounds. Present to the user what keeps coming back and why, and propose to revisit the approach or the slicing rather than a fourth round.

## 8. Fix at the source

If a rule or a bug class was already reported in an earlier slice, according to the journal, propose to the user to handle it at the source: a rule in `docs/CODING_STANDARDS.md`, a lint or a test.

## End

The review is over on a round with no Important, or on the user's decision at the cap.

**`high` level: the user reads the diff.** Once the review is over, give the user what they need to read the whole diff: the PR link if it exists, otherwise the command `git diff <base>...HEAD`. Tell them which sensitive paths the diff touches. Wait until they say they have read it, and handle their remarks as Judgment findings. The phase that called you merges nothing before.

At any level, note the number of rounds and the retained level in the journal (for a slice, the slice journal), and commit the line. Without a journal, note them in the PR description (in findings-only mode, in your last message). Outside a flow, then delete `.izanagi/journal/outside-milestone/` or `.git/izanagi-review/`.

Return to the phase that called you a short report: the retained risk level, the count of findings per axis and per label, the number of rounds, the dismissed findings and the opened issues.

In a repository without `.izanagi/config.env`, end the final message to the user, after any report to a calling phase, with one line on what `/izanagi:init` would add: the project's rules for the Standards reviewer, the verification, the sensitive paths that raise the risk level, and the journal the retrospective reads. An Izanagi project does not get this line, even when part of its framework is missing: `doctor` reports that.
