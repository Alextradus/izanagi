---
name: planning
description: Write the plan of a milestone from its spec, in slices and tasks, with the test seams the user approved. Started by the plan phase of a milestone.
user-invocable: false
---

# Planning

You write a plan for an implementer who has seen neither this repository nor the spec. They write idiomatic code as soon as they know the exact interface and the exact test, and they make a reasonable choice wherever the plan leaves one. They cannot guess what you decided: which files, which names and signatures, which values from the spec, which tests prove each task. The plan writes these decisions.

The plan goes in the folder of the `plans` key of `.izanagi/config.env`, named `YYYY-MM-DD-<milestone>.md`.

**Language.** Write the plan, and speak to the user, in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The bold line labels of the template below (`**Try it:**`, `**Risk:**`, `**Depends on:**`, `**Acceptance:**`, `**Playtest:**`) and the `## Slice N` and `### Task N` headings keep their English form, because the other skills look for them.

## Scope

If the spec covers several independent subsystems, propose one plan per subsystem. Each plan delivers on its own software that works and can be tested.

## Files

Before the tasks, list the files to create or change and the role of each. The split is decided here.

- A file has one responsibility and a clean interface.
- Prefer several short files to a file that does too much: your edits are safer on a file you hold entirely in your context.
- What changes together lives together. Split by responsibility, not by technical layer.
- In existing code, follow its habits. If a file you change has grown too big, the plan can plan to split it.

## Seams

A seam is a public interface where a test observes the behaviour without looking inside. Before writing the tasks, list the milestone's seams and have the user approve them. The implementer only writes tests at an agreed seam.

Each seam carries its layer: `unit`, `integration` or `functional`. You take it among the lines `- layer: <component> | <layer> | <folder> | <command>` of the project's `harness.md`, the one of the component the seam crosses. A seam without a layer is incomplete, and the plan does not keep it. A layer that `harness.md` does not declare for this component cannot be chosen, it must be declared first.

If the shape of a seam is in question (depth of the module, place of the interface, what it exposes), consult `mattpocock-skills:codebase-design` if it is installed. Otherwise, present both possible shapes to the user with what each costs.

## Slices

Group the tasks into slices. A slice delivers a behaviour the user can try with the manual test (`manual_test` key), and its diff stays under the size of a slice (`slice_size` key). Each slice says in one sentence what the user will be able to try at the end.

A slice that changes a behaviour visible to the user carries a line `**Acceptance:** <scenario>`. The scenario describes what the user does and sees, and it is written at the functional layer. If the project has no functional layer in `harness.md`, the slice has no such line and the plan says so. If the behaviour can only be seen through a path the functional layer does not cross, according to the "Test layers" section of the type sheet (actual play in a game), the slice has no such line either, and the plan says why.

For a game (`type` is `game` in `harness.md`), a slice whose behaviour can only be seen by playing carries instead a line `**Playtest:** <actions to perform, and the feedback expected for each>`. Take the expected feedback from the table of the GDD's "Mechanics and controls" section (`gdd` key of `.izanagi/config.env`), for the actions the slice adds or changes. A slice that has neither `**Acceptance:**` nor `**Playtest:**` says why.

Give each slice a risk level, according to `${CLAUDE_PLUGIN_ROOT}/references/risk.md`: low, normal or high. Propose the high level for a slice that will likely touch a path of the `sensitive_paths` key: at review time, `risk.sh` checks it on the diff and raises the level by itself. When in doubt between two levels, take the higher one.

Give each slice a line `**Depends on:** <slice numbers, or none>`: the slices that must be merged before this one starts. A slice is named by its number in the plan. In `solo`, slices still run in the plan's order. A plan without this line, from before 0.11, depends on each previous slice.

**Test data.** When a command the plan gives to try a slice (the `**Try it:**` line, a step's command, or the `manual_test` key) cites data that git does not carry (a folder or file that `.gitignore` excludes, a download, a file on the user's machine, a service), the slice has a line `**Test data:** <path or name>, from <where it comes from>, <how to get it>`. Where the plan cannot say where it comes from, the line says `to provide: <what the user must bring>` and the plan asks the user before they approve it. Never write a path you have not seen exist, and never leave a command on a data folder that nobody has: the first targeted test would pass on nothing. A slice whose commands only use files of the repository has no such line.

Have the slicing, the risk levels, the `**Test data:**` lines and the `Depends on` lines approved together with the seams.

## Size of a task

A task is the smallest unit that has its own test cycle and deserves a separate review. Setup, configuration and documentation go into the task whose deliverable needs them. Only split where a reviewer could refuse one task and accept its neighbour. Each task ends on a deliverable that can be tested alone.

## Grain of a step

A step is an action whose result can be checked:

- write the failing test;
- run it and see the failure;
- write the minimal code that makes it pass;
- run the tests and see them pass;
- commit.

## Plan header

Every plan starts like this:

```markdown
# <Milestone>: implementation plan

> **Execution:** `izanagi:task-loop` runs this plan slice by slice. The steps are checkboxes (`- [ ]`).

**Goal:** <one sentence on what the milestone builds>

**Architecture:** <two or three sentences on the approach>

**Stack:** <main technologies and libraries>

**Spec:** <path of the spec, and the sections this milestone applies>

## Seams

<one line per approved seam, shaped `<interface> (<layer>): <what the tests observe there>`>

## Global constraints

<the spec requirements that apply to the whole milestone (minimum versions, allowed dependencies, naming rules, target systems), one per line, with the exact values copied from the spec. They add to each task's requirements.>

## Review points

<the five input classes or failure modes the spec implies, that no test of the plan exercises yet and that are most likely to bother a user. One line each: the input or the condition, then the expected behaviour. The most likely first.>

---
```

Write the review points once, with the spec in front of you. The spec's silence on an input does not allow that input to break the program. For each line, then add the test that covers it to the task that owns the code.

**An algorithm the plan writes.** When a step gives a rule that neither the spec nor the signature and the tests determine (which velocity component a bounce flips, how a tie is broken, which side of a boundary counts), the plan chose it, and the task review will only check that the code follows it. Add one review point per boundary case of that rule, beyond the five lines: the input at each edge and corner of its domain, a zero or empty value, the case where its inputs already point the other way (a component already moving away). Each one has its test in the task that writes the rule. A rule whose boundary cases you cannot name is not ready to be written into a task: state it as a decision in the plan header, with the cases left open.

## Slices and tasks

The headings have this shape, and the tasks are numbered continuously across the whole plan:

````markdown
## Slice 1: <behaviour delivered>

**Try it:** <what the user will be able to do at the end of the slice>

**Risk:** <low, normal or high>.

**Depends on:** <slice numbers, or none>

**Test data:** <only if a command of the slice cites data outside git: where it is, where it comes from>

**Acceptance:** <scenario, if the slice changes a visible behaviour>

**Playtest:** <in a game, for a slice seen only by playing: actions and expected feedback>

### Task 1: <component>

**Seams:** <those of the header this task tests>

**Files:**
- Create: `exact/path/file.py`
- Change: `exact/path/existing.py:123-145`
- Test: `tests/exact/path/test.py`

**Interfaces:**
- Consumes: <what the task takes from earlier tasks, exact signatures>
- Produces: <what later tasks depend on: function names, parameter and return types>

- [ ] **Step 1: write the failing test**

```python
def test_precise_behaviour():
    result = function(input)
    assert result == expected
```

- [ ] **Step 2: run the test and see the failure**

Command: `pytest tests/path/test.py::test_precise_behaviour -v`
Expected: failure, "function not defined"

- [ ] **Step 3: write `function(input: InputType) -> ResultType` in `exact/path/file.py`**

- [ ] **Step 4: run the test and see it pass**

- [ ] **Step 5: commit**
````

The implementer of a task only sees their task. The Interfaces block is the only place where they learn the names and types the neighbouring tasks use.

## What a step contains

A step is done when the implementer can only draw one reasonable thing from it. It must be unambiguous, not complete:

- **A test step** gives the test's name and its assertions, in code, with the exact values from the spec.
- **A code step** gives the exact signature, the file, and the values the spec fixes. The implementer writes the body. A body only appears for an algorithm the signature and the tests do not determine, or for a text the spec fixes word for word.
- **A verification step** gives the command and the output that proves success.
- **A reference to another task** relies on that task's Interfaces block. The plan does not copy its code.

A plan longer than the code it describes has written the code in the implementer's place. Conversely, a line that decides nothing ("to be defined", "handle the edge cases", "add proper validation", a type no task defines) is a hole.

## Versions

The plan writes no version number and plans no task that changes the version. The milestone's closing bumps the minor version, or the major when the user said so in phase 5 (`${CLAUDE_PLUGIN_ROOT}/references/versions.md`).

## Plan review

Once the plan is written, read the spec again and check the plan against it. You do this review yourself, without a subagent.

1. **Coverage.** For each requirement of the spec, show the task that applies it. Add the missing task.
2. **Steps.** Each step allows writing only one reasonable thing, and nothing more. Fix the holes and the needless function bodies.
3. **Name consistency.** The types, signatures and names used in late tasks are those earlier tasks defined. A function `clear_layers()` in task 3 and `clear_all_layers()` in task 7 is a bug.
4. **Review points.** Each line of the section has its test in the task that owns the code. An empty section means you looked and found nothing. For each rule a step writes that the spec does not determine, the section has one line per boundary case of that rule ("An algorithm the plan writes").
5. **Seams and slices.** Each task names its seams, all approved, and the layer of each seam comes from `harness.md`. A slice that changes a visible behaviour carries its `**Acceptance:**` line, or in a game its `**Playtest:**` line when it can only be seen by playing. Each slice can be tested by hand, stays under the slice size and carries its `**Risk:**` and `**Depends on:**` lines.
6. **Language rules.** For each file of the plan, find its language in the table of `${CLAUDE_PLUGIN_ROOT}/references/languages/index.md`, and read the plugin's file for that language and the project's `docs/standards/<language>.md`, as the implementer will. Check each signature of the Interfaces blocks and of the code steps against these rules, and rewrite the ones that break one, with their later uses: a duration or a quantity with a unit as a bare `f64` or `i64` breaks the typed-quantity rule of `rust.md`, for instance. A rule the project excludes (`Exclude: R<n>`) does not apply. Change the signature in the plan now: the Standards reviewer will read it at the first slice, and a late fix rewrites every task that uses it.
7. **Test data.** Every command that cites data outside git has its `**Test data:**` line, and none cites a path that no line explains.
8. **Proportion.** If the plan is several times the length of the spec, or if code blocks make up most of it, replace the bodies with signatures, test names and assertions.

Fix in place, without a second review.

## End

Give the user the path of the plan. The skill is over when they have approved the seams and the slices. Hand back to `/izanagi:milestone`, which commits the plan and creates the milestone branch.
