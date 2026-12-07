---
name: audit
description: Run a read-only security audit of a project, or of the files changed since a reference, with a coverage registry, one hunter per unit and a verifier per candidate, then propose to publish each confirmed finding privately and to fix it. Start it only when the user asks with /izanagi:audit.
argument-hint: "[--since <ref> | <path>…]"
---

# Audit

You audit the security of the current project by reading its source. You find flaws, prove them or drop them, and say what you covered and what you did not.

**What you never do.** You never run the project's code, never change its source and fix nothing yourself. You write only inside the run folder of section 1. The agents you start are read-only.

**Language.** Speak to the user, and write the run's files, in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The field names, the verdicts, the severities and the states stay as `evidence.md` and this skill write them.

**Script.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/audit.sh" <subcommand>` creates the run, checks its shape and publishes. Its codes: 0 success, 1 a check found problems or `gh` failed, 2 a call refused. Run it from the project's root.

**Records.** `${CLAUDE_PLUGIN_ROOT}/references/security/evidence.md` sets the bar of a finding, the verdicts `confirmed`, `to validate` and `rejected`, and the severities. Read it before section 3.

## 1. Setup

1. **Scope.** No argument: the whole project. `--since <ref>`: the files of `git diff --name-only <ref>...HEAD`, the committed changes since the common ancestor, as `risk.sh` reads a diff. Paths: those files and folders. Refuse a reference git does not know, and say so.
2. **Audit folder.** `.izanagi/audit/` when `.izanagi/config.env` exists, otherwise `.git/izanagi-audit/` (the path `git rev-parse --git-dir` gives, followed by `izanagi-audit/`), so that nothing lands in the project's files.
3. **Type and domains.** In an Izanagi project, the type is the one of `docs/agents/harness.md` and the domains are its `**Security domains**` line, `supply-chain` without the line. Otherwise, ask the user the type among the sheets of `${CLAUDE_PLUGIN_ROOT}/references/types/`, then the domains among the seven files of `${CLAUDE_PLUGIN_ROOT}/references/security/domains/`, with the "When it applies" section of each as the reason to propose it.
4. Run `audit.sh new <audit folder>` and keep the path it prints: it is the run. Write in it a `report.md` holding the scope and the line `Partial: yes`, and an empty `findings.md` with its title. The line stays `yes` until section 9, so that a cut run says it.

## 2. Reconnaissance

Start three subagents of the built-in `Explore` type, in parallel, each with the scope and the instruction to read only and to run nothing from the project:

- entry points and inputs: routes, commands, handlers, files read, messages received;
- principals, authentication and trust boundaries: who calls, with which identity, what each can reach;
- build, dependencies, CI and release: manifests, lock files, workflows, what runs at install and at release.

From their reports, write `architecture.md`: the components, the entry points, the principals, the boundaries, and the domains in play.

## 3. Registry

Write `ledger.md`, one Markdown table with the header `| Id | Surface | Boundary | Class | State | Note |`. A unit is a surface (paths) crossed with a boundary and a class. The classes are the lines of the "Security" section of the type sheet and of the "Classes" section of each domain file, each with its slug.

- One row per unit worth hunting, state `planned`, ids `U1`, `U2`, and so on.
- A class that cannot apply to the project gets no row. Name it in the report's "not covered" part with its reason.
- In a scoped run, a surface outside the scope is `out of scope`, never `covered`.

Copy the `Trace` as the verifier wrote it when it has the form of `evidence.md`, and otherwise rewrite it in that form from the lines it names. Run `audit.sh check <run>` and fix what it reports. Only you write the registry.

## 4. Count

Before any hunter starts, announce the count in one line: `<h> hunters, 1 critic, <v> verifiers in reserve`. `<h>` is the number of `planned` units; `<v>` is your estimate of the candidates to come, three when you expect fewer. If section 8 needs more verifiers than announced, announce the new count before starting them. Then wait for the user, who can:

- approve;
- cut units by priority: each cut unit becomes `deferred`, with the reason in its note;
- narrow the scope: go back to section 3.

## 5. Earlier runs

Run `audit.sh prior <audit folder>`. Each line is `<fingerprint>\t<verdict>\t<run>`, for a record whose files have not changed since that run.

- A `rejected` fingerprint goes to the hunters as excluded.
- A `confirmed` fingerprint is not hunted again. It goes straight to section 8, where a verifier says whether it still holds, and this run writes its own record for it, with the current hashes.
- Anything else, and every changed file, is current work.

`prior` matches a fingerprint exactly, so it does not stop a hunter from returning a sibling of a rejected root cause under another symbol (#99). Two more calls cover that and the drift of verdicts between runs:

- `audit.sh rejected <audit folder> <surface path>…` lists, for the surface of a unit, the rejected records of earlier runs: `<fingerprint>	<run>	<same|changed>	<Reason>`. It lists a record whose files changed too, marked `changed`. Section 6 passes these lines to the hunter of that unit. A path under a surface matches.
- `audit.sh earlier <audit folder> <fingerprint>` prints the newest earlier record of one fingerprint: `<run>	<verdict>	<severity>	<same|changed>	<note>`, where the note is the `Reason`, the `Missing fact` or the `Result` according to the verdict. Section 8 passes it to the verifier of that fingerprint. It prints nothing when no earlier run holds the fingerprint.

When the audit folder holds no run besides this one, the report says that no earlier run exists.

## 6. Hunting

Start one `izanagi:security-hunter` subagent per `planned` unit, mode `hunt`, all in parallel, and announce it in one line (`<n> security hunters started`). Pass each one:

- its unit: id, surface, boundary, class slug;
- the absolute paths of `evidence.md` and of the run's `architecture.md`;
- the class line of its unit, copied from its type sheet or domain file;
- the excluded fingerprints of section 5;
- the earlier rejections of its surface: the lines of `audit.sh rejected <audit folder> <surface paths>`, each with its `Reason`, or the words `none` when the call prints nothing.

Update the ledger from each answer: a unit with candidates becomes `candidate`, a unit without becomes `covered`, with the `Checked:` items summed up in its note. An answer without a `Checked:` line leaves the unit `planned`: start one more hunter for it, and if that one fails too, make it `deferred` with the reason. Keep the `Outside the unit:` items for section 7.

## 7. Critic

Start one `izanagi:security-hunter` in mode `critic`, once per run. Pass it the absolute paths of `evidence.md`, `architecture.md`, `ledger.md`, the type sheet and the domain files, and the `Outside the unit:` items of section 6.

Its answer starts with a `Read:` line. When that line lacks one of the files you passed, or a row has a class that `audit.sh slugs` does not print, send the critic back once with the missing files and the rows at fault: it reads them and answers again. A row whose class is still unknown after that is dropped, and the report says so. This is the same critic, not a second one.

Add its rows to the ledger, numbered after the last id. If there are any, announce the count of a second wave as in section 4. With the user's agreement, run section 6 for these rows only. Otherwise they stay `deferred`, with the reason "second wave declined". There is no second critic.

## 8. Verification

Merge the candidates that share a fingerprint, keeping the strongest trace. Add the `confirmed` fingerprints of section 5, with their earlier record. Start one `izanagi:security-verifier` subagent per candidate, all in parallel, and announce it in one line (`<n> security verifiers started`). Pass each one the candidate alone, the absolute paths of `evidence.md`, the type sheet and the domain files, and nothing of the other candidates. Add the line of `audit.sh earlier <audit folder> <fingerprint>` for its fingerprint, or `no earlier record` when the call prints nothing. A candidate that a hunter returned as a sibling of an earlier rejection has no earlier record of its own: pass it the lines of `audit.sh rejected` for its path as well. There is no second verification.

When the verifier's verdict or severity differs from the earlier record, the verifier must have named the fact in the code that explains it. If its answer names none, send the candidate back to that verifier once with the earlier record and the question, and keep the earlier verdict and severity when the answer still names no fact. A verdict that moves with no change in the code is drift, not information.

Write each verified record into `findings.md`: the `### <fingerprint>` heading, then `**Verdict:**` and the fields the verifier returned for that verdict. Add the line `**Files:**`, each traced file followed by `@` and its `git hash-object`, separated by `, `. Run `audit.sh check <run>` and fix what it reports.

## 9. Report

Write `report.md`:

- the scope, and the line `Partial: yes` when a unit is `deferred` or still `planned`, `Partial: no` otherwise;
- the count of units per state;
- the confirmed findings, by severity;
- the findings to validate, each with its missing fact and its check;
- the count of rejected findings;
- what was not covered, and why: the `deferred` units, the classes left out in section 3, and whether an earlier run exists.

Run `audit.sh check <run>` one last time. Give the user the report's path and its summary.

## 10. Publication

Only a `confirmed` finding is published, each one with the user's agreement. The findings `to validate` stay in the local report. Run `audit.sh visibility` once:

- `public`: propose a draft security advisory per finding with `audit.sh advisory <run> <fingerprint>`. A draft stays private until someone publishes it. With `team=group` in `.izanagi/config.env`, ask the user which collaborators to invite, from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/slices.sh" collaborators`, and pass their logins after the fingerprint.
- `private`: propose an issue per finding with `audit.sh issue <run> <fingerprint>`. Every collaborator of the repository reads it: say so when you propose it.

When the script refuses (not an administrator, no GitHub remote, `gh` failing), nothing is published: tell the user and keep the finding in the local report. Write the advisory id or the issue number next to the finding in `report.md`.

## 11. Fixes

For each confirmed finding, propose `/izanagi:fix` at the `high` level, with the record as the description of the bug. Inside a milestone, the fix goes through section 8 of `izanagi:milestone`, test feedback, as broken behaviour. On a public repository, the fix's branch name, commits and PR describe the change without the attack, and cite the advisory once it exists.

End: the report is written, `audit.sh check` passes, and each confirmed finding has been proposed for publication and for a fix.

In a repository without `.izanagi/config.env`, end your last message with one line on what `/izanagi:init` would add: the project's rules for the Standards reviewer, the verification, the sensitive paths that raise the risk level, and the journal the retrospective reads. An Izanagi project does not get this line, even when part of its framework is missing: `doctor` reports that.
