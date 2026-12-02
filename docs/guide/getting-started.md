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

`/izanagi:init` runs once per project. Its first question is the language: Claude speaks it from then on, and writes the project's files in it. It then recognises three cases:

- **An empty folder.** It runs a starting interview (two sets of questions at most): what you are building, for whom, on which systems. It recommends a stack, runs the stack's official generator (`cargo init`, `npm create vite`, `uv init`…), sets up the framework, writes a first test per layer, then offers `gh repo create` and only runs it with your approval.
- **An existing project without Izanagi.** It detects the components from their manifests (`Cargo.toml`, `package.json`, `pyproject.toml`, or code of another stack), asks you at once the remaining questions (application type, spec, manual test, vault) and sets up the framework without touching the code. It only declares the test layers whose folder already has tests.
- **A project that already has an Izanagi framework.** It stops and points you to `/izanagi:upgrade`.

`init` never installs a tool on its own: when a tool is missing, it gives the official command and waits for your approval. It never overwrites a file: `scripts/install.sh` sets up each missing template and compares the others to the template, then `init` shows you the gaps.

At the end, `init` runs the verification, checks the verification contract and enables the `pre-push` hook (`git config core.hooksPath .githooks`). Then run `/izanagi:doctor`: no `gap` line is expected.

## The language

The plugin is written in English. The `language` key of `.izanagi/config.env` holds an ISO 639-1 code (`en` by default, `fr`, `es`…). It sets:

- the language Claude speaks during the flows;
- the language of what the flows write into the project: spec, plan, journal, `CONTEXT.md`, project rules, commit messages, pull requests, issues, changelog and release notes.

When `language` is not `en`, `init` translates into that language the prose files it has just set up (`CLAUDE.md`, `AGENTS.md`, `docs/CODING_STANDARDS.md`, `docs/standards/*.md`, `docs/agents/*.md`, the pull request template). The code, the configuration keys, the commands, the file names and the lines the scripts read stay in English: the `- component:` and `- layer:` lines of `harness.md`, the `## Project rules` and `## For the plugin` headings, the `Exclude:` lines.

## What a set-up project contains

`init` sets up `CLAUDE.md`, `AGENTS.md`, `.izanagi/config.env`, `docs/agents/*` (tracker, triage labels, domain, vault, harness), a skeleton of `docs/CODING_STANDARDS.md`, the `.githooks/pre-push` hook, `scripts/check.sh` and the CI. A project with several components also gets `scripts/dev.sh`, which starts them together.

A set-up project has three files of its own for Izanagi:

- `.izanagi/config.env` holds the settings, one value per line (`key=value`): framework version, language, spec path, where the decisions are, plans folder, main branch, verification command, manual test command and location, size of a slice, sensitive paths, version file, vault path or `no`, one key per hook, `browser` (`yes` when a functional layer uses Playwright), the mutation keys, `mutation` and `mutation_timeout`, and `version_component` for the release.
- `.izanagi/state.env` holds the state of the current branch's flow: flow, name, phase, slice, review round, risk level. It is versioned on the flow's branch, and the main branch never carries one. Only the plugin's `scripts/state.sh` writes it.
- `docs/agents/harness.md` describes the harness: components, target systems, application type, deployment command, and the table of test layers, with the folder and command of each layer of each component.

A milestone's journal, `.izanagi/journal/<plan>.md`, is versioned on the milestone branch. The closing deletes it with the state, in the last commit before the merge.

`AGENTS.md` gives another coding agent the spec, the verification command and the review rules. It does not describe Izanagi's flows.

## Stacks

Three stacks have a full template: Rust, TypeScript with Node (npm) and Python (uv). For each one, `scripts/check.sh` runs the install from the lock file, the format, the lint, then one step per test layer declared in `harness.md`.

For another stack (Go, Java, C#, Swift…), `init` sets up a `# TO WRITE` section and fills it following `references/verification-contract.md`, which sets what `check.sh` and the CI must do. The plugin's `check-contract.sh` script checks this contract.

`scripts/check.sh` accepts three options:

- `--host` checks the current system only. The pre-push hook uses it. If the current system is not a target, `check.sh` skips it; on Windows, it then checks the WSL copy when `linux` is a target.
- `--full` adds the functional layers and combines with `--host`.
- `--clean` empties the project's WSL cache.

On Windows, when `linux` is a target system, `check.sh` copies the working tree into `~/.cache/<project_folder>-wsl` and runs the verification there.

## Keeping the framework up to date

- `/izanagi:upgrade` updates the framework of a project already set up. It applies the migrations one by one on a `task/izanagi-upgrade` branch, shows the gaps with the template, only overwrites a changed file with your approval and opens a pull request. The start hook warns you when the framework lags behind the plugin.
- `/izanagi:doctor` checks the machine and the framework: tools, hooks, settings, framework version, verification contract, consistency of the state with git. It suggests a fix for each gap.
- `/izanagi:status` lists the open flows, from the `milestone/*`, `task/*` and `fix/*` branches, with the phase, slice and review round of each.

### Moving to 0.10

0.10 renames commands, keys, files and test layers into English. `/izanagi:upgrade` runs the 0.10.0 migration, which refuses to start while a flow is open: finish or abandon each flow first. The migration renames the keys of `config.env`, the test folders (`tests/unitaires` becomes `tests/unit`, `tests/fonctionnels` becomes `tests/functional`), the npm scripts, the Cargo feature and the Vitest projects. `/izanagi:jalon` and `/izanagi:contribuer` stay as aliases in 0.10 only.
