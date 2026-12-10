# Getting started

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

## Prerequisites

Izanagi requires no skill. It needs:

- the `gh` CLI, logged in to the account that holds the repository, and Git Bash on Windows;
- bash 4 or later. The bash 3.2 shipped with macOS is not enough for the plugin's scripts: install a recent bash (`brew install bash`);
- the tools of the chosen stack (`cargo`, `node`, `uv`…), and `gitleaks` for a project that has code. `init` gives the install command of a missing tool and waits for your approval before running it.

### Optional skills

Four skills of the `mattpocock-skills` plugin help at some steps. A milestone runs them if they are installed, and otherwise does a replacement step:

- `codebase-design` helps choose the shape of a seam during the plan;
- `prototype` answers a framing question with a runnable trial;
- `research` establishes a fact about a tool or a library;
- `wizard` guides a step only you can do, such as creating a token or a CI secret.

`init` reports the missing ones and offers to install them:

```bash
claude plugin install mattpocock-skills
```

In an Izanagi project, the `izanagi:*` skills take precedence over the skills with the same role from another plugin, Superpowers included. The `CLAUDE.md` set up says so.

## Installation

```bash
claude plugin marketplace add Alextradus/izanagi
```

```bash
claude plugin install izanagi@izanagi
```

From a local clone, replace `Alextradus/izanagi` with the clone's path: Claude Code then reads the files in place, and `/reload-plugins` picks up a change.

## Setting up the framework: `/izanagi:init`

`/izanagi:init` runs once per project. Its first question is the language: Claude speaks it from then on, and writes the project's files in it. Its second is the team: "Will other people take slices of milestones in this project, each from their own machine?" Yes gives `team=group`, no gives `team=solo`. It then recognises three cases:

- **An empty folder.** It runs a starting interview (two sets of questions at most): what you are building, for whom, on which systems. For a game, it also asks for the engine, which gives the stack ([Games](games.md#engines)). It recommends a stack, runs the stack's official generator (`cargo init`, `npm create vite`, `uv init`, a Godot project…), sets up the framework, writes a first test per layer, then offers `gh repo create` and only runs it with your approval.
- **An existing project without Izanagi.** It detects the components from their manifests (`Cargo.toml`, `package.json`, `pyproject.toml`, or code of another stack), asks you at once the remaining questions (application type, spec, manual test, vault) and sets up the framework without touching the code. It only declares the test layers whose folder already has tests.
- **A project that already has an Izanagi framework.** It stops and points you to `/izanagi:upgrade`.

`init` never installs a tool on its own: when a tool is missing, it gives the official command and waits for your approval. It never overwrites a file: `scripts/install.sh` sets up each missing template and compares the others to the template, then `init` shows you the gaps.

In a `group` project, `init` also creates the `slice` label once the GitHub remote exists, and adds to `CONTRIBUTING.md` a section on preparing a machine (see [Joining a project](#joining-a-project-on-another-machine)). `solo` asks nothing about issues or assignment.

At the end, `init` runs the verification, checks the verification contract and enables the `pre-push` hook (`git config core.hooksPath .githooks`). Then run `/izanagi:doctor`: no `gap` line is expected.

## Trying Izanagi without init

Three commands run in any git repository, with no `.izanagi/` folder and no framework. Use them to see what Izanagi finds before you set anything up.

| Command | What it does | What it writes |
|---|---|---|
| `/izanagi:review [<pull request number> or <base>]` | reviews the current branch against its main branch or against a base, or reviews a pull request, with the [convergent review](flows.md#the-convergent-review) | the diff, in `.git/izanagi-review/`. Nothing else in the working tree, except the fixes of a round (below) |
| `/izanagi:audit [--since <ref> or paths]` | audits the security of the source, after asking you the application type and the security domains | the run, in `.git/izanagi-audit/` |
| `/izanagi:doctor` | checks `git`, `bash`, `gh`, the command of each `.mcp.json` server and the agent configuration | nothing: the script writes nothing, and the skill changes a project file only with your agreement |

Without `.izanagi/config.env`, `review` takes the repository's default branch as the base and the verification that `CLAUDE.md` or `README.md` names, and asks you for it when neither names one. It takes the pull request's description as the Spec axis, or asks you what the change is meant to do. It proposes the `normal` risk level, and you can change it.

`review` applies the fixes of its rounds as commits on the branch that is checked out. When you give a pull request number, it needs the pull request's head branch checked out, proposes `gh pr checkout <number>` and runs it with your agreement. When you cannot push to the pull request's branch (a fork without maintainer edits, or you lack write access), `review` runs in findings-only mode: one round, no checkout, no fix, no commit, nothing written to the pull request. It lists the findings in its answer.

`audit` writes nothing in the project's files. It publishes a confirmed finding (a draft security advisory or an issue) only with your agreement. `doctor` fixes nothing without your agreement, and never edits your own files in `~/.claude/` ([Guardrails](guardrails.md#agent-configuration) lists what it reads there).

`init` then adds what these commands cannot find in a bare repository: `.izanagi/config.env` with the main branch and the verification, `CLAUDE.md` and `docs/CODING_STANDARDS.md`, the rules the Standards reviewer reads, the sensitive paths that raise the risk level, the hooks, `scripts/check.sh`, the CI, and the journal that the retrospective reads.

## The language

The plugin is written in English. The `language` key of `.izanagi/config.env` holds an ISO 639-1 code (`en` by default, `fr`, `es`…). It sets:

- the language Claude speaks during the flows;
- the language of what the flows write into the project: spec, plan, journal, `CONTEXT.md`, project rules, commit messages, pull requests, issues, changelog and release notes.

When `language` is not `en`, `init` translates into that language the prose files it has just set up (`CLAUDE.md`, `AGENTS.md`, `docs/CODING_STANDARDS.md`, `docs/standards/*.md`, `docs/agents/*.md`, the pull request template). The code, the configuration keys, the commands, the file names and the lines the scripts read stay in English: the `- component:` and `- layer:` lines of `harness.md`, the `## Project rules` and `## For the plugin` headings, the `Exclude:` lines.

## The team

The `team` key of `.izanagi/config.env` is `solo` or `group`. A missing key reads as `solo`.

- `solo` is one person, possibly on several machines. The flows create no issue and make no assignment.
- `group` lets several people take slices of the same milestone, each from their own machine. The milestone's owner has a GitHub issue created for each slice, assigned to one person, and each contributor's flow proposes their own slices only. [Flows](flows.md#working-as-a-group) describes it.

To change the value later, edit the key in `.izanagi/config.env`, then run `/izanagi:upgrade`, which sets up what the new value needs. A milestone that is already open when you switch to `group` gets no issues: the change applies from the next milestone.

## Joining a project on another machine

A second machine of yours, or a contributor of a `group` project, joins like this:

1. Clone the repository and open it in Claude Code. The project's `.claude/settings.json` declares the plugin, so Claude Code proposes to install it: accept.
2. Install the tools of the verification. `/izanagi:doctor` lists the missing ones. When `gitleaks` is missing, `scripts/check.sh` prints its install command for your system (`winget install gitleaks.gitleaks` on Windows, `brew install gitleaks` on macOS).
3. Run `/izanagi:doctor`. It checks the machine and the project, and proposes a fix for each gap. In `group`, it also checks that `gh` is logged in and that you can push to the repository.
4. Run `/izanagi:milestone`. On a clone with no milestone branch checked out, it lists the open milestones and proposes your slices.

A machine without the plugin is not left silent: the project's `CLAUDE.md` tells Claude to say, in its first message, that no `izanagi:*` skill is available, and to give the commands that install the plugin.

## What a set-up project contains

`init` sets up `CLAUDE.md`, `AGENTS.md`, `.izanagi/config.env`, `docs/agents/*` (tracker, triage labels, domain, vault, harness), a skeleton of `docs/CODING_STANDARDS.md`, the `.githooks/pre-push` hook, `scripts/check.sh` and the CI. A project with several components also gets `scripts/dev.sh`, which starts them together.

A set-up project has three files of its own for Izanagi:

- `.izanagi/config.env` holds the settings, one value per line (`key=value`): framework version, language, team, spec path, where the decisions are, plans folder, main branch, verification command, manual test command and location, size of a slice, sensitive paths, version file, vault path or `no`, one key per hook, `browser` (`yes` when a functional layer uses Playwright), the mutation keys, `mutation` and `mutation_timeout`, and `version_component` for the release.
- `.izanagi/state.env` holds the state of the current branch's flow: flow, name, owner (in `group`), phase, slice, review round, risk level. It is versioned on the flow's branch, and the main branch never carries one. Only the plugin's `scripts/state.sh` writes it.
- `docs/agents/harness.md` describes the harness: components, target systems, application type, deployment command, and the table of test layers, with the folder and command of each layer of each component.

Each slice of a milestone has its own journal, `.izanagi/journal/<plan>-tN.md`, versioned on the slice branch and merged with the slice. The closing deletes the journals with the state, in the last commit before the merge. A milestone opened before 0.11 keeps its single journal `.izanagi/journal/<plan>.md` until it closes.

The project's `.claude/settings.json` holds what the team shares: the `permissions.deny` rules, and the declaration of the plugin (`extraKnownMarketplaces` names the `izanagi` marketplace with its GitHub source `Alextradus/izanagi`, and `enabledPlugins` holds `"izanagi@izanagi": true`). Personal settings go in `.claude/settings.local.json`, which `.claude/.gitignore` keeps out of git. If the team set `izanagi@izanagi` to `false`, Izanagi keeps that choice and `/izanagi:doctor` reports it.

`CLAUDE.md` carries one rule for a machine without the plugin: if no `izanagi:*` skill is available, say so in the first message and give the install commands.

`AGENTS.md` gives another coding agent the spec, the verification command and the review rules. It does not describe Izanagi's flows.

## Stacks

Four stacks have a full template: Rust, TypeScript with Node (npm), Python (uv) and Godot (GDScript). For the first three, `scripts/check.sh` runs the install from the lock file, the format, the lint, then one step per test layer declared in `harness.md`. For Godot, it checks the version against `.godot-version`, runs the format and lint of gdtoolkit, then the GUT tests of each layer. A game gets its stack from its engine: [Games](games.md#engines) gives the table.

For another stack (Go, Java, C#, Swift…), `init` sets up a `# TO WRITE` section and fills it following `references/verification-contract.md`, which sets what `check.sh` and the CI must do. The plugin's `check-contract.sh` script checks this contract.

`scripts/check.sh` accepts three options:

- `--host` checks the current system only. The pre-push hook uses it. If the current system is not a target, `check.sh` skips it; on Windows, it then checks the WSL copy when `linux` is a target.
- `--full` adds the functional layers and combines with `--host`.
- `--clean` empties the project's WSL cache.

On Windows, when `linux` is a target system, `check.sh` copies the working tree into `~/.cache/<project_folder>-wsl` and runs the verification there.

## Keeping the framework up to date

- `/izanagi:upgrade` updates the framework of a project already set up, and applies a change of the `team` key. It applies the migrations one by one on a `task/izanagi-upgrade-<version>` branch, shows the gaps with the template, only overwrites a changed file with your approval and opens a pull request. The start hook warns you when the framework lags behind the plugin.
- `/izanagi:doctor` checks the machine, the agent configuration and the framework: tools, hooks, settings, framework version, verification contract, consistency of the state with git, the `team` key, the plugin declaration, the audit folder and the security domains, the CVE thresholds and the Dependabot alerts, the command of each server of `.mcp.json` and, in `group`, the write access to the repository. In a game, it also checks Git LFS, each tool of `harness.md` and its version, and the Godot version of each Godot component. On Windows with `linux` as a target, it checks each tool of `check.sh` in WSL too, and gives the install command. It suggests a fix for each gap.
- `/izanagi:status` lists the open flows, from the `milestone/*`, `task/*` and `fix/*` branches, with the phase, slice and review round of each. In `group`, it adds the slice issues of each milestone. It ends with the count of blocking and watched CVE alerts.

### Moving to 1.0

1.0 has no migration. `/izanagi:upgrade` finds no script above the framework's version, writes `1.0.0` in `izanagi_version` of `.izanagi/config.env` and commits. Nothing changes in the flows: 1.0 records that the criterion is met.

### Moving to 0.14

0.14 has no migration. `/izanagi:upgrade` finds no script above the framework's version, writes `0.14.0` in `izanagi_version` of `.izanagi/config.env` and commits. `doctor` now also reads the agent configuration ([Guardrails](guardrails.md#agent-configuration)), and `/izanagi:review` is a command of its own, which `/izanagi:milestone convergent` also starts.

### Moving to 0.13

0.13 adds the `game` type. `/izanagi:upgrade` runs the 0.13.0 migration, which sets the version and, in a game, adds the `gdd` key. When the `Engine` line or Git LFS lines are missing, `upgrade` then asks for the engine and adds the lines. A project that is not a game gets only the version. It runs while a flow is open. [Games](games.md) gives the details. 0.13.1 has no migration: its fixes apply to the next `init`, and the templates it changed (`ci.yml`, `security.yml`, `tools/python/`, the `pre-push` hook) reach a project through `/izanagi:upgrade`, which shows the gaps with the template.

### Moving to 0.12

0.12 adds `/izanagi:audit`, the security domains and the CVE alerts. `/izanagi:upgrade` runs the 0.12.0 migration, which adds `audit/` and `cache/` to `.izanagi/.gitignore` and the thresholds `cve_score=8.0` and `cve_epss=0.10` to `config.env` when they are missing. It runs while a flow is open. When `docs/agents/harness.md` has no `**Security domains**` line, the migration prints `to merge   docs/agents/harness.md`, and `upgrade` proposes the domains as `init` does, then adds the line. From then on, a blocking Dependabot alert stops the closing of a milestone and the tag of a fix ([CVE alerts](guardrails.md#cve-alerts)). If `/izanagi:doctor` reports the alerts disabled, enable them in the repository settings.

### Moving to 0.11

0.11 adds the `team` key, the plugin declaration in `.claude/settings.json` and one journal per slice, and removes the `/izanagi:jalon` and `/izanagi:contribuer` aliases: use `/izanagi:milestone` and `/izanagi:contribute`. `/izanagi:upgrade` runs the 0.11.0 migration, which adds `team=solo` to `config.env` and creates `.claude/.gitignore`. It runs while a flow is open. When `.claude/settings.json` does not declare the plugin, the migration prints `to merge   .claude/settings.json` and `upgrade` adds the two keys without touching the others. `upgrade` also proposes the new `CLAUDE.md` rule and, for a `group` project, the `CONTRIBUTING.md` section. A milestone opened before 0.11 keeps its single journal and its plan without `Depends on` lines.

### Moving to 0.10

0.10 renames commands, keys, files and test layers into English. `/izanagi:upgrade` runs the 0.10.0 migration, which refuses to start while a flow is open: finish or abandon each flow first. The migration renames the keys of `config.env`, the test folders (`tests/unitaires` becomes `tests/unit`, `tests/fonctionnels` becomes `tests/functional`), the npm scripts, the Cargo feature and the Vitest projects.
