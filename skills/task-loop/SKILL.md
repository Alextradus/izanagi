---
name: task-loop
description: Run the tasks of a slice of an Izanagi plan, one by one, with a fresh implementer per task, a review after each task and a journal that allows resuming. Started by the slices phase of a milestone.
user-invocable: false
---

# Task loop

You run the tasks of a slice. For each task, you start a fresh implementer subagent, have its diff reviewed, have it fixed, then note the task in the journal. You coordinate: you do not write the code yourself and you do not fix a finding yourself, to keep your context for coordination and so that each fix goes through a review.

A subagent never receives your session's history. You build what it needs: its task, the interfaces it touches and the global constraints.

`/izanagi:milestone` gives you the plan, the slice number and its branch. Read `.izanagi/config.env`: the `verification` key gives the verification, the `spec` key the path of the spec.

**Language.** Write the briefs, the journal lines and the commit messages in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The line prefixes below (`Task N: done`, `Decision:`, `Correction:`) keep their English form, so that a resume and the retrospective find them.

## Without pausing

Run all the tasks of the slice without asking the user whether to continue. Between two tool calls, write one line at most. The journal keeps the trace.

A conflict, an ambiguity or a defect of the plan does not stop you. Settle it: the spec is authoritative, the plan derives from it, and your judgment settles what neither says. Note each decision in the journal as `Decision: <what you decided>, because <reason>. If wrong: <what it costs>.`

**Corrections.** When the user corrects an instruction, takes back a piece of work or recalls a rule, add a line `Correction: <what they took back, in one sentence>` to the journal. The next tracking commit carries it with the other lines. The milestone retrospective reads these lines to draw rules from them.

Four cases stop you, and only them. Then ask the user:

- an irreversible or destructive operation;
- an action that touches security;
- an effect outside the slice branch (a merge, a push to a shared branch, a publication);
- a plan so faulty that every possible next step is a guess.

## Journal

The conversation's memory does not survive a compaction. The journal says where you are, and the commits it cites exist in git even when you no longer remember creating them. After a compaction, trust the journal and `git log` rather than your memory.

- The journal of a slice is `.izanagi/journal/<plan name without extension>-t<N>.md`, where `<N>` is the slice's number in the plan. It is versioned on the slice branch, but you do not commit it task by task: its lines and the ticks of the plan stay uncommitted until the slice review commits its first round with them (`izanagi:review`, section 5), and the restore before the merge commits the last ones. One tracking commit per review round and one at the merge, instead of one per task. The working tree keeps the lines across a compaction; before pushing the slice branch, check with `git status --short .izanagi docs/plans` that nothing of the journal or the plan is left out of a commit. Nobody writes the milestone journal `.izanagi/journal/<plan name without extension>.md` during the slices phase.
- **Milestone opened before 0.11.** If the single journal `.izanagi/journal/<plan name without extension>.md` already has `Task` lines, keep writing there and do not create a `-t<N>` journal.
- The **plan folder** is `.izanagi/journal/<plan name without extension>/`. It receives the briefs, the reports and the diffs of this plan. Git ignores it (`.izanagi/.gitignore`).
- The first line of the journal identifies it: `# Journal, plan: <plan path>` (`# Journal, plan: <plan path>, slice <N>` in a slice journal).
- **Resume.** If the journal exists and its first line names your plan, a task that has a `Task N: done` line is finished: do not run it again, and resume at the first task without that line. A task whose last line is a fix round resumes at the next round. A journal written before 0.10 uses `# Journal, plan : <path>` and `Tâche N : terminée`, which mean the same.
- **Journal from before 0.3.** `/izanagi:upgrade` moved it from `.superpowers/sdd/` to `.izanagi/journal/`. Resume it even if its first line does not have the shape above. Its `Task N: complete` lines mean `Task N: done`.

## Before the first task

Read the plan once: its header, its seams, its global constraints, its review points and the tasks of the slice. Read the sections of the spec the plan cites.

Then look for conflicts in the slice's tasks, and write in the journal what you checked:

- one line per pair of tasks that share a file or an interface: what one produces, what the other consumes, and what you see;
- one line per task: do its tests match the code it asks for, and the files it creates match those it touches later.

Settle each conflict found, note the decision next to its line, then start the first task.

## The loop

Start a single task at a time, because two implementers in parallel change the same files.

When the plan lines up several tasks that are each a small change of the same kind (the same one-line fix repeated in several files), give them to a single implementer in a single brief, and have their diff reviewed at once.

### 1. Start the implementer

Note `BASE` (`git rev-parse HEAD`) before starting: the review's diff starts from it.

Write the brief in `<plan folder>/task-N.md`. It contains, in this order:

1. one line that places the task in the slice;
2. the plan's header: goal, architecture, seams, global constraints;
3. the text of the task, copied as is, from the `### Task N` heading (`### Tâche N` in a plan from before 0.10) to the next heading;
4. the sections of the spec the task cites, copied;
5. the interfaces and decisions of earlier tasks that the task's text cannot know, and your answer to any ambiguity you saw;
6. if an earlier task left in the journal a finding in the area this one touches, that finding;
7. the absolute path of `${CLAUDE_PLUGIN_ROOT}/references/languages/index.md`, from which the implementer draws the rules of the languages it touches.

**Acceptance scenario.** For the first task of a slice whose plan carries `**Acceptance:**` (`**Acceptation :**` before 0.10), the brief asks to start with that scenario. The implementer writes it at the functional layer, runs the full verification (`<verification> --full`) to show it fails, and commits it (`test: acceptance scenario`) before anything else. The `tdd` skill describes this double loop, in its "Double loop" section.

The exact values (numbers, strings, signatures, test cases) come from the plan and the spec, copied without rewording. The brief does not contain the story of earlier tasks.

Start the `izanagi:implementer` subagent with two paths: the brief's ("Read this file first, it holds your requirements.") and the one where it writes its report, `<plan folder>/task-N.report.md`. Keep its identifier, the fix rounds start it again.

### 2. Handle the report

The status is the first line of the report, written `Status: …` (`Statut : …` from an implementer before 0.10). A plugin hook has already run the verification again when the implementer stopped, except for a "blocked" or "question" status.

- **Done**: go to the review.
- **Done with concerns**: read the concerns. If they are about correctness or scope, handle them before the review. If they are remarks ("this file is growing"), note them in the journal and go to the review.
- **Question**: answer fully, add the missing context and start it again.
- **Blocked**: find what must change before starting again. If context is missing, give it. If the task is too big, split it. If the plan is wrong, settle the fix, note it in the journal and carry it into the brief. If a test breaks with no obvious cause, start the `izanagi:diagnostician` subagent, then start the implementer again with the cause found.

Never start a blocked implementer again without changing anything.

A regression or a slowdown you see during the slice, even without a "blocked" report, also goes through `izanagi:diagnostician`.

A rebase or a merge in conflict during the slice goes through `izanagi:merge-conflicts`.

### 3. Review the task

Each task is reviewed, without exception. The implementer's own reading of its diff does not replace it.

Write the diff to a file: `git diff BASE..HEAD > <plan folder>/task-N.diff`. Always take `BASE`, never `HEAD~1`, which loses all the commits of a task but the last.

Start the `izanagi:reviewer-spec` subagent with:

- the path of the diff;
- the path of the brief, which is its Spec axis;
- the path of the implementer's report, which carries the test evidence;
- the absolute path of `${CLAUDE_PLUGIN_ROOT}/references/finding.md`.

The Standards reviewer does not come in here. It reviews the whole slice, in `izanagi:review`.

Do not judge in advance in the reviewer's place. Never write in its brief that it must ignore a point or treat it as minor. If you think a finding will be wrong, let it raise it and handle it afterwards. Do not ask it to run the tests again, since it reads their output in the implementer's report.

If the reviewer says it cannot check a requirement from the diff, because it lives in unchanged code or in another task, check it yourself before closing the task. If it is missing, it is an Important finding.

### 4. Handle the findings

Handle each finding according to its label:

- **Important**: it enters the fix rounds.
- **Nit**, **Pre-existing**, **Judgment**: note it in the journal, `Task N: minor: <one line>`. The slice review picks it up.

A finding that contradicts what the plan's text requires is yours: weigh it against the plan with the spec as referee, and note your decision in the journal before acting.

A fix round is a fix followed by a review of the fix's diff only. Three rounds at most per task:

1. Start the task's implementer again with the open findings, word for word. If you can no longer write to it, start a fresh implementer with the brief and the findings.
2. Check that its report cites the tests that cover the fixed code, the command and its output.
3. Write the diff from the last reviewed commit, and start `izanagi:reviewer-spec` again on that diff with the list of findings and the updated report. It says for each whether it is handled, and reports what the fix broke. A new Important in this diff joins the open findings. A remark on code the fix did not touch goes to the journal as minor.
4. Add to the journal: `Task N: fix round R/3 (<x> handled, <y> open: <one line per finding>, commits <a>..<b>)`.

**At the cap.** If the third round leaves an Important open, stop the rounds and settle each remaining finding:

- the reviewer is wrong, or the point is debatable: leave the code and note `Task N: dismissed: <finding>. Decision: <why the code stays>.`;
- the finding is right and nothing builds on it in the slice: note it the same way, as right and deferred to the slice review;
- the finding is right and a later task depends on it, or it reveals a defect of the plan: decide the smallest change that unblocks what follows, note it and carry it into the next task's brief. If every possible next step is a guess, stop and ask the user.

Only settle at the cap. Each dismissed finding has its line in the journal: none disappears silently.

### 5. Close the task

When the review returns no more Important, or each remaining Important is noted at the cap, add to the journal:

- `Task N: done (commits <base>..<head>, clean review)`, or
- `Task N: done (commits <base>..<head>, <k> findings noted)`.

Tick the task's steps in the plan. Commit neither the journal nor the plan: the slice review's first round commits them (see "Journal" above). Then go to the next task.

## End of the slice

After the last task of the slice, run the full verification on the slice branch: `<verification> --full`. If it fails, send the slice back to the implementer like a "blocked" report of the last task, with the end of the output.

Then hand back to `/izanagi:milestone`, which starts the slice review. You start neither an overall review nor a PR.

## Common mistakes

| Temptation | What to do |
|---|---|
| "It almost matches the task" | An open Important is fixed or settled at the cap. There is no other way out. |
| "I'll fix it myself, it's faster" | A fix made by you escapes the review. Start the implementer again. |
| "One more round and it converges" | After three rounds, the defect comes from the plan or the approach. Settle. |
| "The fix is small, I'll skip the review" | Each round ends with a review of the fix's diff. |
| "This finding is wrong, I'll dismiss it" | You only dismiss at the cap, with a line in the journal. |
| "Keeping the journal slows me down" | Without a journal, a compaction makes you run finished tasks again. |
