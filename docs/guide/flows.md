# Flows

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

A flow is a piece of work that Izanagi drives on a branch of its own, up to a merged pull request. There are three, and the choice depends on the size of the change:

| What you want to do | Flow | Branch | Version |
|---|---|---|---|
| a feature, several seams, several pull requests | `/izanagi:milestone` | `milestone/<name>`, and one `milestone/<name>-tN` per slice | the minor version goes up, a tag at closing |
| a small change, one seam, one pull request | `/izanagi:task` | `task/<name>` | the patch version goes up, never a tag |
| a bug to fix | `/izanagi:fix` | `fix/<name>` | the patch version goes up outside a milestone, a tag if you publish |

A **seam** is the interface through which a test proves a behaviour: a public function, a route, the command line. Each seam has its test layer (see [Tests](tests.md)).

Each flow keeps its **state** in `.izanagi/state.env`, on its branch: flow, name, phase, slice, review round, risk level. The start hook reads it when each session opens: a reopened session knows where the work stands without running anything again. `/izanagi:status` lists the open flows.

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

### 1. Framing

Framing settles what the milestone builds. Without a spec, `brainstorming` writes it first. Then `grilling` questions you in rounds: in each round, every question it can ask without guessing an expected answer, each with the answer it recommends, until every point is settled. At the same time, `domain-modeling` writes each term into `CONTEXT.md`. Each decision is dated and carried into the section of the spec it concerns.

Everything is written on a `milestone/<name>-framing` branch, merged by a pull request, because the main branch receives no direct push.

End: each question has its answer, you confirmed the agreement, and the spec is committed.

### 2. Plan

`planning` writes the plan into `docs/plans/`: tasks, each with its seams, its test layer and its signatures, grouped into slices. A slice's diff stays under the size of a slice (`slice_size` key), the slice can be tested by hand and carries its `**Risk:**` line. A slice that changes a visible behaviour also carries its `**Acceptance:**` line, the scenario of the double loop.

You approve the seams and the split. The plan merges with the framing, then the `milestone/<name>` branch is born with its state.

### 3. Slices

For each slice, in the plan's order:

1. a `milestone/<name>-tN` branch;
2. `task-loop` runs the tasks one by one: one `implementer` subagent per task, test-first, then a review of the task. A hook runs the verification again when the implementer stops and sends it back to work if it fails;
3. the convergent review of the slice, at the plan's risk level;
4. the slice's pull request to the milestone branch, with the four headings of the template (What, Why, Verification, Risk);
5. your targeted test, except at the low level;
6. the merge, with your approval, once the CI is green.

The milestone's **journal**, `.izanagi/journal/<plan>.md`, keeps the trace of each task, each review round, each decision, each dismissed finding with its reason, and each `Correction:` line when you correct the agent.

### 4. Milestone review

The slices already had their review. This one looks for what they could not see one by one: the gaps with the spec over the whole milestone and the defects between slices. It takes the highest level of the slices, normal at least, and receives the report of the mutation pass. The milestone's pull request to the main branch opens next.

### 5. Milestone test

You test the whole milestone, the interactions between slices first. Each piece of feedback follows its nature:

- **a broken behaviour** goes through `/izanagi:fix`, which branches from the tested branch and returns to it;
- **an expectation the framing did not foresee** goes through a short round of `grilling`, then an implementer on the tested branch.

End: you approve the milestone.

### 6. Closing

Everything happens on the milestone branch, before the merge:

1. the minor version goes up in the version file;
2. the version's section is written into `CHANGELOG.md`, in the language of `language`, and you reread it;
3. `CONTEXT.md` and the vault are updated;
4. `/izanagi:retro` draws the lessons of the milestone;
5. the state and the journal are deleted, in a single commit;
6. the pull request merges, with your approval, once its CI is green;
7. the `vX.Y.Z` tag is set on the merge commit, and is only pushed with your approval. `release.yml` then publishes the release (see [Release](release.md)).

The milestone's branches are then deleted.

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
4. **Closing.** It asks you "publish this fix?". On a yes, it writes the patch's section in `CHANGELOG.md`, then sets the tag after the merge.

A fix born from a milestone keeps the milestone's state, with a `fix` key. Its branch starts from the tested branch, its pull request returns to it, and the version does not move.

## The convergent review

`review` reads a diff along two axes, each with its read-only reviewer:

- **Standards** (`reviewer-standards`): does the code follow the project's written rules and those of its language?
- **Spec** (`reviewer-spec`): does the code do what the spec asked, no less and no more, with each test at the right layer?

At the high level, a third reviewer, `reviewer-security`, looks for the vulnerabilities that the application type's sheet lists.

Each finding carries a label. An **Important** is fixed, on all its occurrences in the repository. A **Nit** is fixed if it takes one line. A **Pre-existing** becomes an issue. A **Judgment** is presented to you, and your answer applies. Each dismissed finding is noted in the journal with its reason. The next rounds only read the diff of the corrections. The review converges on a round without an Important, in three rounds at most. If the third still returns one, it stops and suggests you revisit the approach or the split.

`/izanagi:milestone convergent` runs this review alone, for a pull request outside any flow.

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

- the journal: review rounds, decisions, dismissed findings, test feedback;
- the `Correction:` lines, each one a correction from you;
- the review reports;
- the hook refusals (`.izanagi/refusals.log`);
- the branch's git history (`scripts/history.sh`), which counts the commits per type. More than a quarter of `chore(izanagi)` follow-up commits is a lesson about the harness, like a series of corrections after a review.

A lesson is a finding that comes back, or a cost you named. Each one becomes a line proposed in the right file (`docs/CODING_STANDARDS.md`, `docs/standards/<language>.md`, `CLAUDE.md`, `CONTEXT.md`, `sensitive_paths`), written only if you accept it. A lesson about Izanagi itself becomes an issue draft, without the project's name or paths, opened only with your approval.

The closing of a milestone runs `retro`. `task` and `fix` ask you "a lesson to keep?" when the review took more than one round or a hook refused something.

`/izanagi:contribute [language]` proposes to the plugin, as a pull request, the rules that `retro` filed under `## For the plugin`. It rewrites them without anything from the project, shows you the full diff and pushes nothing without your approval.

## Internal skills and subagents

The flows load eight skills of the plugin, absent from the command menu:

| Skill | Role |
|---|---|
| `brainstorming` | writes the spec |
| `domain-modeling` | keeps `CONTEXT.md`, the domain glossary |
| `planning` | writes the plan in tasks and slices |
| `task-loop` | runs the tasks of a slice and keeps the journal |
| `tdd` | sets the test rules, the layers and the double loop |
| `review` | drives the convergent review |
| `diagnosing` | looks for the cause of a bug |
| `merge-conflicts` | resolves a merge or rebase conflict |

Five subagents do the delegated work:

| Subagent | Role | Tools |
|---|---|---|
| `implementer` | writes the code and the tests of a task | read and write |
| `reviewer-standards` | reads the diff against the rules of the project and of the language | read only |
| `reviewer-spec` | reads the diff against the spec and the test layers | read only |
| `reviewer-security` | looks for the vulnerabilities of the application type, at the high level | read only |
| `diagnostician` | proves the cause of a bug with a red test | read and write |

In an Izanagi project, the `izanagi:*` skills take precedence over the skills with the same role from another plugin, Superpowers included.

Each skill and subagent speaks to you in the language of the `language` key, and writes the project's files in it.
