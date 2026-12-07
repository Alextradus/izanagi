# Flows

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

A flow is a piece of work that Izanagi drives on a branch of its own, up to a merged pull request. There are three, and the choice depends on the size of the change:

| What you want to do | Flow | Branch | Version |
|---|---|---|---|
| a feature, several seams, several pull requests | `/izanagi:milestone` | `milestone/<name>`, and one `milestone/<name>-tN` per slice | the minor version goes up (the major when you ask for it), a tag at closing |
| a small change, one seam, one pull request | `/izanagi:task` | `task/<name>` | the patch version goes up, never a tag |
| a bug to fix | `/izanagi:fix` | `fix/<name>` | the patch version goes up outside a milestone, a tag if you publish |

A **seam** is the interface through which a test proves a behaviour: a public function, a route, the command line. Each seam has its test layer (see [Tests](tests.md)).

Each flow keeps its **state** in `.izanagi/state.env`, on its branch: flow, name, owner (in `group` only), phase, slice, review round, risk level. The start hook reads it when each session opens: a reopened session knows where the work stands without running anything again. `/izanagi:status` lists the open flows.

## Overview

```mermaid
flowchart TD
    D(["Empty folder or existing project"]) --> I["/izanagi:init<br/>interview, stack, framework, CI"]
    I --> Q{"Which change?"}
    Q -->|"feature"| J1
    Q -->|"small change"| T["/izanagi:task<br/>short framing, implementation,<br/>review, PR"]
    Q -->|"bug"| F["/izanagi:fix<br/>red test, fix,<br/>review, PR"]

    subgraph J["/izanagi:milestone"]
        J1["1. Framing<br/>spec, decisions, glossary"] --> J2["2. Plan<br/>tasks and slices"]
        J2 --> J3["3. Slices<br/>implementation, review,<br/>PR, targeted test"]
        J3 --> J4["4. Milestone review"]
        J4 --> J5["5. Milestone test"]
        J5 --> J6["6. Closing<br/>changelog, retro,<br/>merge, tag"]
    end

    J3 -. "broken behaviour" .-> F
    J5 -. "broken behaviour" .-> F
    J6 --> R["release.yml<br/>GitHub release and deliverable"]
    F -->|"published fix"| R
    J6 --> RE["/izanagi:retro"]
    T -. "a lesson to keep?" .-> RE
    F -. "a lesson to keep?" .-> RE
    RE -->|"accepted rules"| P[("CODING_STANDARDS.md,<br/>CLAUDE.md, CONTEXT.md")]
    RE -->|"issue drafts"| IZ[("Izanagi's repository")]
    P -. "read by the next flows" .-> Q
```

Each pull request of a flow goes through the **convergent review**, then waits for its CI to finish before the flow offers you the merge. You approve each merge, each pushed tag and each opened issue.

## The milestone: `/izanagi:milestone`

A milestone ships a feature in **slices**. Each slice has its branch, its review, its pull request to the milestone branch and your test. The milestone branch only receives reviewed and tested slices, then goes to the main branch in a single pull request.

`/izanagi:milestone` without an argument works out the phase from git (spec, plan, branches, pull requests) and resumes where the milestone stands. `/izanagi:milestone <phase>` forces a phase.

The `team` key of `.izanagi/config.env` says how many people work on the project. `solo` (the default, and the value of a missing key) is one person, possibly on several machines. `group` lets several people take slices of the same milestone, each from their own machine: see [Working as a group](#working-as-a-group). `init` asks for it right after the language. To change it later, edit the key and run `/izanagi:upgrade`.

### 1. Framing

Framing settles what the milestone builds. Without a spec, `brainstorming` writes it first. Then `grilling` questions you in rounds: in each round, every question it can ask without guessing an expected answer, each with the answer it recommends, until every point is settled. At the same time, `domain-modeling` writes each term into `CONTEXT.md`. Each decision is dated and carried into the section of the spec it concerns.

Everything is written on a `milestone/<name>-framing` branch, merged by a pull request, because the main branch receives no direct push.

End: each question has its answer, you confirmed the agreement, and the spec is committed.

### 2. Plan

`planning` writes the plan into `docs/plans/`: tasks, each with its seams, its test layer and its signatures, grouped into slices. A slice's diff stays under the size of a slice (`slice_size` key), the slice can be tested by hand and carries its `**Risk:**` line. A slice that changes a visible behaviour also carries its `**Acceptance:**` line, the scenario of the double loop. In a game, a slice seen only by playing carries a `**Playtest:**` line instead ([Games](games.md)). When a command of a slice cites data that git does not carry, the slice has a `**Test data:**` line saying where the data comes from, and the slices phase checks that the data exists before your test.

Before you approve the plan, `planning` reviews it. It checks each signature against the rules of the languages the plan touches. When a step writes a rule that the spec does not settle, it adds one review point per boundary case of that rule, each with its test in the task that writes the rule.

Each slice also carries a line `**Depends on:** <slice numbers, or none>`: the slices that must be merged before it starts. A slice is named by its number in the plan. `planning` fills these lines with you, at the same time as the risk levels. In `solo`, slices still run in the plan's order. A plan from before 0.11 has no such line, and each slice then depends on the previous one.

You approve the seams, the split and the dependencies. In `group`, the owner then has the slices assigned and the issues created (see [Working as a group](#working-as-a-group)). The plan merges with the framing, then the `milestone/<name>` branch is born with its state. `state.sh start` writes there the `owner` key, your GitHub login, in `group`.

### 3. Slices

Each slice is taken in the plan's order, once the slices it depends on are merged. In `group`, the slice is the one the issues point to for you. For each slice:

1. a `milestone/<name>-tN` branch, where N is the slice's number. Before creating it, the flow runs `git fetch` and looks for a remote branch or an open pull request for the same slice. If it is yours (same GitHub login), the flow resumes it without asking: it is you on another machine. If it is someone else's, the flow says whose it is and asks before going on. If `git fetch` fails, it warns and goes on. The review runs the same check before it starts;
2. `task-loop` runs the tasks one by one: one `implementer` subagent per task, test-first, then a review of the task. A hook runs the verification again when the implementer stops and sends it back to work if it fails;
3. the convergent review of the slice, at the plan's risk level;
4. the slice's pull request to the milestone branch, with the four headings of the template (What, Why, Verification, Risk);
5. your targeted test, except at the low level;
6. the merge, with your approval, once the CI is green.

Each slice has its own **journal**, `.izanagi/journal/<plan>-tN.md`, on its slice branch. It keeps the trace of each task, each review round, each decision, each dismissed finding with its reason, and each `Correction:` line when you correct the agent. The line `Slice N: merged, …` is written there before the merge, so the journal reaches the milestone branch with the slice. Nobody writes `.izanagi/journal/<plan>.md` during the slices phase, which is why two slices carried out in parallel do not conflict. The milestone review, the vault and `/izanagi:retro` read that file, then the slice journals in slice order. A milestone opened before 0.11 keeps its single journal until it closes.

The state of the milestone branch does not change during the slices phase: it keeps `phase=slices` and no `slice` field. Each slice branch starts from it and writes its own `slice`, `round` and `risk`. Before the merge, `state.sh restore <milestone branch>` puts the milestone branch's `.izanagi/state.env` back in the slice and commits it, so the slice's pull request does not change that file. When the state and git disagree, git wins.

### 4. Milestone review

The slices already had their review. This one looks for what they could not see one by one: the gaps with the spec over the whole milestone and the defects between slices. It takes the highest level of the slices, normal at least, and receives the report of the mutation pass. The milestone's pull request to the main branch opens next.

Before that pull request, the flow asks whether the milestone gives a new major version, then proposes a security audit (`/izanagi:audit`, see [below](#the-audit-izanagiaudit)):

- on the whole project, as the recommended choice, when the project has a deployment command, when it has no `v*` tag yet (first release) or when you answered yes to the major version;
- otherwise on the milestone's changes only (`--since` the main branch).

The audit never blocks the milestone. Each confirmed finding goes through `/izanagi:fix` like a broken behaviour of the test. A refusal is noted in the journal. Next to that proposal, the flow runs `cve.sh check`, so that a blocking Dependabot alert shows now and not only at the closing (see [CVE alerts](guardrails.md#cve-alerts)).

### 5. Milestone test

You test the whole milestone, the interactions between slices first. Each piece of feedback follows its nature:

- **a broken behaviour** goes through `/izanagi:fix`, which branches from the tested branch and returns to it;
- **an expectation the framing did not foresee** goes through a short round of `grilling`, then an implementer on the tested branch.

End: you approve the milestone.

### 6. Closing

Everything happens on the milestone branch, before the merge. The closing starts with the CVE gate: a blocking Dependabot alert stops it until the alert is fixed or dismissed (see [CVE alerts](guardrails.md#cve-alerts)). Then:

1. the minor version goes up in the version file, or the major when you answered yes to the major version question of the milestone review;
2. the version's section is written into `CHANGELOG.md`, in the language of `language`, and you reread it;
3. `CONTEXT.md` and the vault are updated;
4. `/izanagi:retro` draws the lessons of the milestone;
5. the state and the journals (the milestone's and the slices') are deleted, in a single commit;
6. the pull request merges, with your approval, once its CI is green;
7. the `vX.Y.Z` tag is set on the merge commit, and is only pushed with your approval. `release.yml` then publishes the release (see [Release](release.md)).

The milestone's branches are then deleted.

## Working as a group

With `team=group`, several people take slices of the same milestone, each from their own machine, and no slice is carried out twice. The GitHub issues are the reference: the assignee of a slice's issue carries the slice. `solo` gets none of what follows: no issue, no assignment, no question.

The **owner** of a milestone is the person who opens it. They carry the framing, the plan, the milestone review, the test, the closing, the tag and the retrospective. When someone else reaches one of these phases, `milestone` says that the owner carries it and stops. Other people take slices only. A milestone opened before 0.11 has no owner: the first person who runs `milestone` on it in `group` is asked whether they own it, and the answer is written to the state.

At the end of the plan phase, before the plan's pull request is merged, the owner:

1. gets the repository's collaborators and approves or changes a proposed assignment of the slices;
2. has the `slice` label and a GitHub milestone named after the milestone created, if they do not exist;
3. has one issue created per slice, assigned as approved. Its title is `<milestone>: slice N, <behaviour>`, and its body holds the slice's `Try it`, `Risk` and `Depends on` lines and the plan's path;
4. has `**Issue:** #<number>` written under each slice heading of the plan. The plan merges with these lines, and the milestone branch is created after, so it carries them.

`scripts/slices.sh` does the work on GitHub (create, list, assign, edit, close). When the owner changes the plan afterwards, a new slice gets an issue, a removed slice has its issue closed with a comment, and a changed slice has its issue body rewritten. A milestone that is open when the project goes from `solo` to `group` gets no issues: the change applies from the next milestone.

A contributor runs `/izanagi:milestone` on their clone. Without a milestone branch checked out, the flow lists the milestones of the remote branches and checks out the one they pick. It then reads the slice issues and proposes the first open slice assigned to them whose dependencies are closed. A slice assigned to someone else is not proposed. If the contributor asks for it, the flow says who carries it and offers to reassign the issue, which it only does with their agreement.

The slice then goes through the usual steps: branch, tasks, convergent review, pull request to the milestone branch, targeted test, merge. The contributor merges their own slice after their review and their test. After the merge, the flow closes the slice's issue with the comment `Merged in #<PR>`, because `Closes #N` only acts on a merge into the main branch. The owner's milestone review then checks the whole.

`/izanagi:status` lists the slice issues under each open milestone: number, state, assignee, the open pull request if there is one, and the title. When they are all closed, its last line names the owner, who carries the milestone review. `/izanagi:doctor` checks that `team` is `solo` or `group`, and in `group` that `gh` is logged in and that you can push to the repository, which creating the issues, the label and the GitHub milestone needs.

## The small change: `/izanagi:task`

`/izanagi:task [issue or description]` drives a change that fits in one slice and is tested at a single seam, with no spec or plan:

1. **Issue and branch.** It reads the issue, or proposes one from your description, then creates `task/<name>`.
2. **Framing.** Five questions at most, for four answers: what the change does, the seam and its layer, the done criterion, the risk level. If the change goes beyond one slice or touches several seams, it stops, deletes its branch and suggests a milestone.
3. **Work.** An implementer, then the full verification. A documentation or configuration change at the low level is done without a subagent.
4. **Review**, at the chosen level. At the high level, the mutation pass runs first.
5. **Pull request and test.** The patch version goes up, the pull request opens with `Closes #<n>`, and you test, except at the low level.
6. **Closing.** If the review took two rounds or more, or if a hook refused something, it asks you "a lesson to keep?". Then the pull request merges, once the CI is green.

`task` never publishes: its change goes into the next version.

It is also the flow for a major Dependabot pull request that breaks the verification.

## The fix: `/izanagi:fix`

`/izanagi:fix [issue or description of the bug]` proves the cause before fixing:

1. **Diagnosis.** The `diagnostician` subagent looks for the cause and proves it with a red regression test, committed before any fix. If the behaviour was never framed, it is not a bug: `fix` stops and suggests `/izanagi:task`.
2. **Fix.** An implementer makes the test pass, without fixing anything else.
3. **Review, pull request, test.** As for `task`. You repeat the action that showed the bug.
4. **Closing.** It asks you "publish this fix?". On a yes, it runs the CVE gate, writes the patch's section in `CHANGELOG.md`, then sets the tag after the merge, once the gate passes again.

`milestone`, `task` and `fix` also list the open Dependabot alerts at their start, and propose to publish each one privately (see [CVE alerts](guardrails.md#cve-alerts)).

A fix born from a milestone keeps the milestone's state, with a `fix` key. Its branch starts from the tested branch, its pull request returns to it, and the version does not move. It writes its journal lines in the slice journal when its base is a slice branch, and in the milestone journal otherwise. After the merge into the milestone branch, the flow closes the fix's issue with a comment, since `Closes #<n>` only acts on a merge into the main branch.

## The audit: `/izanagi:audit`

`/izanagi:audit` audits the security of the project by reading its source. It never runs the project's code and never changes it: it writes only in its run folder, `.izanagi/audit/<date>-<n>/`, which git ignores. Outside an Izanagi project, it writes in `.git/izanagi-audit/`.

- **Scope.** Without an argument, the whole project. `--since <ref>` takes the files changed since that reference, and paths take those files and folders.
- **Registry.** After a reconnaissance of the entry points, the trust boundaries and the build, the audit writes `ledger.md`: one unit per surface, boundary and vulnerability class, the classes coming from the type sheet and from the project's security domains. Each unit ends `covered`, `candidate`, `deferred` or `out of scope`, so the report says what was read and what was not.
- **Count.** Before any hunter starts, the audit announces how many subagents it will run (`<h> hunters, 1 critic, <v> verifiers in reserve`) and waits for you. You can approve, cut units, or narrow the scope.
- **Hunting and verification.** One `security-hunter` per unit, then one critic that names the units the registry misses, then one `security-verifier` per candidate. A finding is `confirmed`, `to validate` (with the missing fact and its check) or `rejected`. A second run on unchanged files reuses the earlier verdicts.
- **Report.** `report.md` gives the confirmed findings by severity, those to validate, the count of rejected ones, and what was not covered. The line `Partial: yes` marks a run that left units aside.
- **Publication.** Only a confirmed finding is published, each with your agreement: a draft security advisory on a public repository, visible to its administrators only, or an issue labelled `security` on a private one. The audit then proposes `/izanagi:fix` at the high level for each confirmed finding.

The milestone proposes the audit before its pull request (see [Milestone review](#4-milestone-review)). You can run it at any time.

## The convergent review

`review` reads a diff along two axes, each with its read-only reviewer:

- **Standards** (`reviewer-standards`): does the code follow the project's written rules and those of its language?
- **Spec** (`reviewer-spec`): does the code do what the spec asked, no less and no more, with each test at the right layer?

At the high level, a third reviewer, `reviewer-security`, looks for the vulnerabilities that the application type's sheet and the project's security domains list. Each Important finding it returns then goes to its own `security-verifier`, a fresh subagent that sees that finding alone and tries to refute it. A `confirmed` finding stays Important, in the verifier's words. A finding `to validate` becomes a Judgment that names the missing fact and how to check it. A `rejected` finding is dismissed, with the verifier's reason in the journal.

Each finding carries a label. An **Important** is fixed, on all its occurrences in the repository. A **Nit** is fixed if it takes one line. A **Pre-existing** becomes an issue. A **Judgment** is presented to you, and your answer applies. Each dismissed finding is noted in the journal with its reason. The next rounds only read the diff of the corrections. When Nits and Judgments are applied after a round without an Important, a Spec round reads their diff; it does not count toward the three rounds. The review converges on a round without an Important, in three rounds at most. If the third still returns one, it stops and suggests you revisit the approach or the split.

`/izanagi:review [<pull request number> or <base>]` runs this review alone, in any git repository, with or without the framework. `/izanagi:milestone convergent` starts the same review for a pull request outside any flow.

Without an argument, `/izanagi:review` reviews the current branch against the main branch. A base reviews against that base. A number reviews a pull request: when you can push to its branch, the flow checks it out (with your agreement) and fixes in rounds as usual. When you cannot (a fork without maintainer edits, or you lack write access), it runs in findings-only mode: it does not check out the branch, runs one round on `gh pr diff`, applies no fix, opens no issue, commits nothing and writes nothing to the pull request. It gives the findings, the number of rounds and the level in its last message. Without `.izanagi/config.env`, the diff goes in `.git/izanagi-review/`, and a high-risk review asks you the application type and the security domains as `/izanagi:audit` does.

## Risk levels

A slice, a small change or a fix carries a risk level, which sets its review and its manual test:

| Level | Examples | Review | Manual test |
|---|---|---|---|
| low | documentation, renaming, configuration | one reviewer, one round; an Important finding moves it to the normal level | no |
| normal | new behaviour | two reviewers, three rounds at most | yes |
| high | data, security, migration, public API | three reviewers, Security included, and the mutation pass; three rounds at most, then you reread the diff | yes |

A milestone's plan gives the level of each slice. `task` and `fix` propose one at the start. You can change it at any time. The milestone review takes the highest level of its slices, normal at least.

The `sensitive_paths` key of `.izanagi/config.env` lists path patterns, separated by commas (`db/migrations/*, src/auth/*`). A diff that touches one of these paths is at the high level, whatever the declared level. `scripts/risk.sh` computes it: the model does not raise the level on its own.

## Waiting for the CI

Right after a push, GitHub has not yet registered the checks of the new commit: `gh pr checks` answers "no checks reported", which does not mean the CI is green. Before offering you a merge, each flow therefore runs `scripts/wait-ci.sh <PR>`. The script waits for the checks to appear, then for them to finish, and reads the list one last time.

| Code | Meaning | Next |
|---|---|---|
| 0 | every check passes | the flow offers you the merge |
| 1 | a check fails | no merge: the flow shows the red checks, fixes, pushes and waits again |
| 3 | no check appears within three minutes | the flow tells you, and only merges if you ask |
| 4 | checks are still running after 30 minutes | same |

## Learning from each flow

`/izanagi:retro [branch]` reads what a flow cost:

- the journals (the milestone's, then each slice's in slice order): review rounds, decisions, dismissed findings, test feedback;
- the `Correction:` lines, each one a correction from you;
- the review reports;
- the hook refusals (`.izanagi/refusals.log`);
- the branch's git history (`scripts/history.sh`), which counts the commits per type. More than a quarter of `chore(izanagi)` follow-up commits is a lesson about the harness, like a series of corrections after a review. The flows make one such commit per step: `state.sh set … --commit --with <journal>` commits the state and the journal's pending lines together, and a review round that changes only the round commits it with its journal lines, never alone. In a slice, the task lines and the ticks of the plan wait for the first review round's commit, and the line of the merge goes in the commit of `state.sh restore … --with <journal>`: a slice makes one tracking commit per review round and one at its merge.

A lesson is a finding that comes back, or a cost you named. Each one becomes a line proposed in the right file (`docs/CODING_STANDARDS.md`, `docs/standards/<language>.md`, `CLAUDE.md`, `CONTEXT.md`, `sensitive_paths`), written only if you accept it. A lesson about Izanagi itself becomes an issue draft, without the project's name or paths, opened only with your approval.

The closing of a milestone runs `retro`. `task` and `fix` ask you "a lesson to keep?" when the review took more than one round or a hook refused something.

`/izanagi:contribute [language]` proposes to the plugin, as a pull request, the rules that `retro` filed under `## For the plugin`. It rewrites them without anything from the project, shows you the full diff and pushes nothing without your approval.

## Internal skills and subagents

The flows load eight skills of the plugin, absent from the command menu:

| Skill | Role |
|---|---|
| `brainstorming` | writes the spec |
| `domain-modeling` | keeps `CONTEXT.md`, the domain glossary |
| `planning` | writes the plan in tasks and slices, with the risk and the dependencies of each slice |
| `task-loop` | runs the tasks of a slice and keeps the slice's journal |
| `tdd` | sets the test rules, the layers and the double loop |
| `review` | drives the convergent review |
| `diagnosing` | looks for the cause of a bug |
| `merge-conflicts` | resolves a merge or rebase conflict |

Seven subagents do the delegated work:

| Subagent | Role | Tools |
|---|---|---|
| `implementer` | writes the code and the tests of a task | read and write |
| `reviewer-standards` | reads the diff against the rules of the project and of the language | read only |
| `reviewer-spec` | reads the diff against the spec and the test layers | read only |
| `reviewer-security` | looks for the vulnerabilities of the application type and of the project's security domains, at the high level | read only |
| `security-verifier` | tries to refute each Important finding of `reviewer-security`, and each candidate of an audit, one verifier per finding | read only |
| `security-hunter` | looks for the flaws of one unit of an audit, or names the units the audit misses | read only |
| `diagnostician` | proves the cause of a bug with a red test | read and write |

In an Izanagi project, the `izanagi:*` skills take precedence over the skills with the same role from another plugin, Superpowers included.

Each skill and subagent speaks to you in the language of the `language` key, and writes the project's files in it.
