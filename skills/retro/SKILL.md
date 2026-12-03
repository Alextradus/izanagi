---
name: retro
description: Run the retrospective of an Izanagi flow (milestone, task, fix) and turn what it cost into project rules, or into issue drafts for the plugin. Run it when the user asks with /izanagi:retro, from the closing of izanagi:milestone, or from the closing question of izanagi:task and izanagi:fix.
argument-hint: "[flow branch]"
---

# Retro

You draw the lessons of a flow: what cost review rounds, hook refusals, corrections from the user or noise in the git history. Each lesson becomes a line in a project file, or an issue draft for the plugin. The user decides on each line.

You never change the plugin, `hooks.json`, or the `hook_*` keys of `.izanagi/config.env`. You propose, the user decides.

**Language.** Speak to the user and write the project rules in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. An issue draft for the plugin is written in English, the plugin's language.

## 1. Locate the flow

The branch is the argument, or the current branch. Read `.izanagi/state.env` with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/state.sh" get` to know the flow and its name. The journal is:

| Flow | Journal | Review reports |
|---|---|---|
| `milestone` | `.izanagi/journal/<plan name>.md`, then the slice journals `.izanagi/journal/<plan name>-t<N>.md` in slice order | `.izanagi/journal/<plan name>/` |
| `task` | `.izanagi/journal/task-<name>.md` | no folder |
| `fix` outside a milestone | `.izanagi/journal/fix-<name>.md` | no folder |

Without a journal, for example after the closing of a `task` or a `fix`, which deletes it, work on the refusals and the branch's history (section 2). Without a journal, refusals or commits of the branch's own, say so and stop: the retrospective has nothing to read.

Started from the closing question of `task` or `fix` with a single lesson, go straight to section 3 with it.

## 2. Read the material

Read this, and nothing else:

- the flow's journal (for a milestone, the milestone journal then the slice journals in slice order): task lines, review rounds, `Decision:` lines, dismissed findings, test feedback;
- the journal's `Correction: ` lines (`Correction : ` before 0.10), each a correction by the user;
- the review reports of the plan folder, when it exists;
- the hooks' refusals for this branch: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refusals.sh" <branch>`. Each line has the shape `<date>|<branch>|<hook>|<pattern>`;
- the branch's git history: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/history.sh" <branch>`, which counts its commits by type, with the `chore(izanagi)` tracking commits (journal and state) apart. For a fix born from a milestone, pass the milestone branch as the second argument. Then read the titles themselves (`git log --no-merges --format=%s <main branch>..<branch>`): a series of `fix` on the same file after a review, a `revert`, a commit that undoes the previous one.

The journal only says what the flow wrote in it. The history shows what it does not write there: the noise of tracking commits, the redos, the back-and-forths.

Do not read Claude Code's transcripts: they are outside the repository, and the closing often runs in a different session from the slices.

## 3. Propose the lessons

A lesson is a finding that comes back, or a cost the user named:

- the same bug class reported in two slices, or two review rounds on the same point;
- a repeated hook refusal, or a red verification that keeps coming back for the same cause;
- a `Correction: ` line;
- a history where more than a quarter of the commits are `chore(izanagi)`, or that carries redos in a row (section 2). Tracking commits come from the harness: the lesson is a **harness** lesson, with the share and the count as evidence.

An isolated incident, already fixed, with no rule to draw from it, is not a lesson: do not propose it.

For each lesson, give the user, one line each:

1. the finding and its evidence, taken from the journal or from `refusals.log`;
2. its class: **project**, if the lesson belongs to this repository, or **harness**, if it belongs to an Izanagi skill, subagent or hook;
3. for a project lesson, the target file and the exact line to add.

| Nature of the project lesson | Target file |
|---|---|
| code rule shared by all languages | `docs/CODING_STANDARDS.md` |
| code rule specific to one language, and specific to this project | `docs/standards/<language>.md`, under `## Project rules` |
| code rule of a language, valid outside this project | `docs/standards/<language>.md`, under `## For the plugin` |
| instruction about how the agent behaves | `CLAUDE.md` |
| domain knowledge | `CONTEXT.md`, or `docs/agents/domain.md` |
| path that should raise the risk level | `sensitive_paths` key of `.izanagi/config.env` |

The project has no separate "lessons" file. A code rule only covers a judgment no tool checks: a lesson a lint would catch becomes a lint proposal, not a rule.

## 4. Apply the project lessons

The user accepts, changes or dismisses each line. Write the accepted lines, as they approved them. A `sensitive_paths` pattern is only written with their explicit agreement, since it changes the risk level of the next flows.

Commit the additions on the flow's branch, before the merge: `docs(izanagi): lessons from <flow> <name>`. Then clear the handled refusals: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refusals.sh" <branch> --clear`.

End: each project lesson is written, changed or dismissed, and the commit is on the flow's branch.

## 5. Draft the harness lessons

Each harness lesson becomes an issue draft for Izanagi's repository, in English:

- a title that names the skill, the subagent or the hook;
- the finding, in two or three sentences;
- the evidence, taken from the journal, without the project's name, without a path of the project or of the machine, and without an excerpt of its code. The patterns of `refusals.log` often contain absolute paths (`rm -rf /c/Users/…`): replace them with a neutral path.

The repository's "Flow feedback" issue template has the same three parts (finding, evidence, lead): add a lead if you have one.

Show the draft to the user. With their explicit agreement, and only then, open it:

```bash
gh issue create --repo <repository> --title "$(cat <title file>)" --body-file <draft file>
```

`<repository>` comes from the `repository` field of `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`, in the form `owner/name`. Write the title and the draft in two temporary files outside the project, with the Write tool. The title thus goes through a file: a skill name between backticks is never run by the shell. Without agreement, open nothing and keep nothing.

## 6. Report

Give the user, in a few lines: the share of `chore(izanagi)` commits of the branch, even under a quarter, the written rules and their files, the dismissed lessons, the opened issues and their links. If a `## For the plugin` section is not empty, say so: these rules wait to be proposed to the plugin with `/izanagi:contribute <language>`, which only the user starts.
