---
name: init
description: Start a project with Izanagi, from an empty folder (interview, stack choice, creation) or from an existing project without Izanagi, and set up its harness (conventions, settings, verifications, CI). A project that already has an Izanagi framework goes through /izanagi:upgrade.
disable-model-invocation: true
---

# Init

You start a project with Izanagi, or you set up its framework in an existing project. The `${CLAUDE_PLUGIN_ROOT}/scripts/install.sh` script does the writing: it sets up each missing template and compares the others to the template. It never overwrites a file. You run the interview, gather the values, run the script, fill what it leaves to write and report. The templates are in `${CLAUDE_PLUGIN_ROOT}/templates/`, the references in `${CLAUDE_PLUGIN_ROOT}/references/`.

You never install a tool on your own. When a tool is missing (rustup, node, uv, gh, Playwright…), give its official install command and wait for the user's agreement before running it.

**Language.** The first thing you ask, before anything else, is the language Izanagi speaks and writes in for this project: the `language` key, an ISO 639-1 code. Propose the language of the user's first message, or the value given as an argument (`language=fr`). From that answer on, speak to the user in that language, and write every file of the project, every commit and every PR in it.

**Team.** The second question, in an existing project as in an empty folder: "Will other people take slices of milestones in this project, each from their own machine?" Yes gives `team=group`, no gives `team=solo`. `solo` adds nothing to the flows.

## 1. Locate the project

Recognise the case, the first that applies:

| Observation | Case |
|---|---|
| no file outside `.git` and `.claude/` | empty folder |
| `.izanagi/config.env` or `docs/agents/jalon.md` exists | Izanagi project |
| otherwise | existing project without Izanagi |

An Izanagi project already has its framework. Say so in one line, point the user to `/izanagi:upgrade`, which updates the framework and shows its gaps to the template, then stop.

Without a git repository at the root, propose `git init -b main` and wait for the user's agreement.

End: you announce the case in one line.

## 2. Gather the answers

A value given as an argument of `/izanagi:init` (`type=cli`, `vault=no`) counts as an answer: do not ask its question.

- **Empty folder.** Run the interview of `references/interview.md`: the language question, the team question, then two AskUserQuestion calls at most, without asking again a question the user's message already settled.
- **Existing project.** Detect the components (see below). Ask in a single AskUserQuestion call the application type, the spec, the manual test with its location, and the vault. For the `game` type, add the engine (value `engine=<identifier>`, see `references/interview.md`). For the `api` or `web-frontend` type, or a Phaser game, add the deployment command ("to define" if the user does not know it). With several components, add the one that carries the project's version. Each question has its proposed value first: the sheet of the most likely type for the type, the manual test and the location; `docs/specs/<date>-<project>-design.md` for the spec, the path where `izanagi:brainstorming` will write it; `no` for the vault, the first component for the version. The target systems come from `.github/workflows/ci.yml` if it exists, otherwise they are `linux,windows`. Add the security domains to the same call, with the proposed list of "Security domains" below.

**Security domains.** The list goes into the `security_domains` key and the `**Security domains**` line of `harness.md`, which tells `reviewer-security` and the security audit which files of `references/security/domains/` to read. Propose, without repeating a name: the domains of the `Domains:` line at the end of the type sheet's "Security" section; `supply-chain` always; `llm-agents` when a manifest depends on a model SDK (`anthropic`, `@anthropic-ai/sdk`, `openai`, `langchain`, `llama-index`, `transformers` used to generate) or when the repository has `.claude-plugin/` or is an MCP server; `cloud-deployment` when it has a `Dockerfile`, `*.tf` files or Kubernetes manifests; `native-memory` when Rust code has `unsafe` or a component is C or C++. In an empty folder, ask it after the type, in the interview's last call, with the type sheet's list and `supply-chain`. The user confirms or changes the list.

**Component detection.** A `Cargo.toml` gives `rust`, a `package.json` gives `typescript`, a `pyproject.toml` gives `python`. Look for them at the root and one level below, outside `node_modules`, `target` and `.venv`. A manifest under a root workspace of the same stack (Cargo workspace, npm `workspaces`) is not a separate component. Code without these manifests (`go.mod`, `pom.xml`, `build.gradle`, `*.csproj`, `Package.swift`…) also gives a component. Propose it with its stack's name (`go`, `java`, `csharp`, `swift`), and `install.sh` will write it a `# TO WRITE` section. The root component has its stack as name and `.` as path. A component in a subfolder has the folder's name. Names and stacks follow `[a-z0-9-]`, and a stack is never `none`, `core`, `code`, `vault` or `multi`. The launch comes from the manifest: `npm run dev` if `package.json` has a `dev` script, `cargo run` for a Rust binary, the `[project.scripts]` entry for Python, nothing otherwise. If a TypeScript project has no `package-lock.json` (pnpm, yarn), tell the user the template runs `npm ci`.

**Test layers.** The layers of each component come from the "Test layers" section of its type's sheet, without those the sheet calls not applicable. In an existing project, keep only the layers whose folder already has tests (the folders per stack are in "What `init` adds after creation" of `references/interview.md`), because a layer step fails on an empty folder.

End: you have the language, the type, the components with their layers and the target systems.

## 3. Choose the stack and create the project

This section only concerns the empty folder.

1. Recommend a stack and justify it in one sentence, by the criteria of `references/interview.md`. Wait for the user's choice.
2. Check the stack's tools (`cargo --version`, `node --version`, `uv --version`, and for Godot `godot --version` and `uv --version`, which runs gdtoolkit) and `gitleaks version`, which `scripts/check.sh` runs to look for secrets. To install `gitleaks`: `winget install Gitleaks.Gitleaks` on Windows, `brew install gitleaks` on macOS, the binary from the releases page (https://github.com/gitleaks/gitleaks/releases) on Linux. On Windows, when `linux` is a target, also check them in WSL with `wsl.exe --exec bash -lc 'command -v gitleaks cargo node npm uv'`, gitleaks included: `check.sh` run from WSL on the repository runs the secret search, and the Windows gitleaks does not count there. In WSL, gitleaks installs from the Linux binary of the releases page, put in `~/.local/bin`. A path that starts with `/mnt/` is a Windows tool, which `check.sh` removes from the PATH: count it as missing. For each missing tool, give the install command and wait for agreement before running it.
3. With the user's agreement, run the creation tool of `references/interview.md` in each component's folder: `.` for a single component, one subfolder per component otherwise (`web/`, `api/`). Godot has no creation tool: write its files as the `**Godot.**` paragraph of `references/interview.md` says, and download GUT only with the user's agreement.
4. Check that the root `.gitignore` ignores `node_modules/`, `.venv/`, `target/` and `dist/`. Add the missing lines, without removing any. Written without a leading `/`, these patterns cover the folders of every component. In an existing git repository, `cargo init <folder>` and `npm init -y` do not write a `.gitignore`. Without these lines, the WSL copy of `check.sh` would carry Windows' dependencies and the framework commit would take them.
5. Add the tools and scripts `interview.md` lists for the stack ("What `init` adds after creation"), then a first real test per declared layer of each component, in the layer's folder, per the "first test" rule of `interview.md`. For the functional layer, this test runs `--help` for a cli, calls a health route for an api and loads the page for a front end. Without these tests, the first verification fails on an empty folder. With a `functional_project` line, also write a first scenario in its folder.
6. Produce the lock file: `cargo generate-lockfile`, `npm install` or `uv lock`. Godot has none: the committed `addons/` stand in for it.
7. **Mutation tool.** `install.sh` sets `mutation=yes` when every component's stack has a template (Rust, TypeScript, Python). In that case, check each component's mutation tool now, from its folder, with the same commands as `scripts/doctor.sh`:

   | Stack | Probe | Install |
   |---|---|---|
   | rust | `cargo mutants --version` | `cargo install cargo-mutants` |
   | typescript | `npx --no-install stryker --version`, and `node_modules/@stryker-mutator/vitest-runner` present (in the component or at the root) | `npm install --save-dev @stryker-mutator/core @stryker-mutator/vitest-runner` |
   | python | `uv run mutmut --version` | `uv add --dev mutmut` |

   For each missing tool, give the install command and say that the high-risk review runs no mutation pass without it. Run the command only with the user's agreement: a TypeScript or Python one changes the component's development dependencies and its lock file. If the user refuses for at least one component, write `mutation=no` in the values file of section 4, and tell them that `/izanagi:doctor` reports the tool as soon as they install it and set `mutation=yes` in `.izanagi/config.env`. Skip this step for a stack without a template and for Godot: `mutation` is then `no`.
8. If the user wanted the GitHub repository, propose `gh repo create <name> --private --source . --remote origin` and only run it with their agreement. Once the repository exists, propose to enable its Dependabot alerts, which the CVE gate of the flows reads (`${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`): `gh api -X PUT repos/{owner}/{repo}/vulnerability-alerts`. It needs the admin role of the repository. Run it only with the user's agreement.

End: each component exists on disk with its lock file and one test per declared layer, its mutation tool is installed or `mutation=no` is decided, and the root `.gitignore` ignores its dependencies.

## 4. Write the values

Write the values in a scratchpad file with the Write tool, one per line (`key=value`):

| Key | Meaning | Where it comes from |
|---|---|---|
| `language` | language of the flows and of what they write in the project, ISO 639-1 code (`en`, `fr`…) | first answer or argument, otherwise `en` |
| `team` | `solo` or `group`: whether other people take slices of milestones in this project, each from their own machine | right after `language`, ask "Will other people take slices of milestones in this project, each from their own machine?"; yes gives `group`, no gives `solo`; a `team=` argument settles it |
| `component` | `<name>\|<path>\|<stack>\|<launch>\|<layers>`, one line per component; `<layers>` among `unit,integration,functional` | sections 2 and 3; the layers come from the "Test layers" section of the type sheet, without the non-applicable layers |
| `browser` | `yes` when a functional layer uses Playwright | type sheet (a front end), otherwise leave it out |
| `functional_project` | `<folder>\|<command>` of the scenarios that cross several components | `references/interview.md`, only with several components of which one has a functional layer |
| `systems` | subset of `linux,windows,macos` | section 2 |
| `type` | identifier of a sheet in `references/types/` | section 2 |
| `engine` | for a game, a sheet of `references/engines/` without `.md`, or `none`; it gives the stack: `godot` gives `godot`, `bevy` gives `rust`, `phaser` gives `typescript` (with `browser=yes` and the deployment question), `unity` gives `unity`, `unreal` gives `unreal` | only for `game`: answer, otherwise `none`; leave it out for the other types |
| `project` | project name, as it is displayed | interview, `name` of the root manifest, otherwise the folder name |
| `project_folder` | folder name of the WSL cache | existing `scripts/check.sh` (the name before `-wsl` in `.cache/`), otherwise `name` in `Cargo.toml`; otherwise leave it out |
| `spec` | path of the spec, which is authoritative | answer, otherwise the existing spec, otherwise `docs/specs/<date>-<project>-design.md` |
| `branch` | main branch | `git symbolic-ref --short HEAD`, otherwise `main` |
| `manual_test` | command that runs the branch to try it | answer, otherwise the type sheet |
| `test_location` | where the user tries things, as a phrase completing a sentence | answer, otherwise the type sheet |
| `vault` | path of the project's Obsidian vault, or `no` | answer or argument, otherwise `no` |
| `sensitive_paths` | patterns of the paths whose every change is at the high risk level, separated by commas | answer, otherwise empty |
| `security_domains` | names of `references/security/domains/`, separated by commas | section 2, "Security domains"; otherwise leave it out (`supply-chain`) |
| `deployment` | command that deploys a tag, on one line | only for `api`, `web-frontend` and a Phaser game: answer, otherwise leave it out (value `to define`, no `deploy.yml`) |
| `version_component` | name of the component that carries the project's version, read by `release.yml` | only with several components: answer, otherwise leave it out (the first component) |
| `version_file` | file that carries the version | only if the stacks differ or a stack has no template |

Do not write the `stack=` line (`pile=` in 0.1), because the `component=` lines replace it. Do not write `mutation` either, except `mutation=no` when the user refused to install a mutation tool in section 3: `install.sh` sets `yes` when every component's stack has a template (Rust, TypeScript, Python), `no` otherwise. The other keys have a default in `templates/core/defaults.env` and `templates/<stack>/defaults.env`, and a line of your file replaces it. `decisions` is read after "in", so give it with its article.

**Manual test from the sheet.** The "Default manual test" section of the type sheet gives both values. `manual_test` is the command between backticks that matches the component's stack. `test_location` is the place of the sentence, written as a phrase ("in a terminal", "in their browser"), in the project's language. Write them for a single component, whatever its stack. With at least two components, `manual_test` is `scripts/dev.sh`. Then leave the key out and keep `test_location`. If none of these components has a launch, `dev.sh` exits with code 1. Then write `manual_test` in the values file, with the sheet's command.

**Version.** With several components, the script takes `version_file` from the last stack read, without a path. Write the one of the component that carries the project's version, with its path ("`version` of `api/package.json`, with `api/package-lock.json` committed"). A stack without a template has none, write it too.

End: the values file is written.

## 5. Set up

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/install.sh" <project root> <values file>
```

The script returns one line per template (`created`, `identical`, `different`), one `to write   <component> (<stack>)` line per component of a stack without a template, the `components: …` line and the report folder. If it exits with an error on a missing or refused value, fix the values file and run it again.

**Git LFS of a game.** For a game, the script also prints `lfs: …` lines. `lfs: added      <pattern>` is a Git LFS line it appended to `.gitattributes`, from the engine's list (`scripts/game.sh lfs`); the file's other lines stay. `lfs: filters set in the repository` means `git lfs install --local --skip-repo` ran: no LFS hook, because the game's `.githooks/pre-push` calls `git lfs pre-push` itself. `lfs: git lfs missing` or `lfs: not a git repository` gives the command to run once Git LFS is installed or the repository exists. Tell the user the GitHub quota of the game sheet. The tools and their LFS lines come later, at the framing of a milestone.

**Prose in the project's language.** The templates are written in English. When `language` is not `en`, translate into that language the prose of the files the script has just created (`created`): `CLAUDE.md`, `AGENTS.md`, `docs/CODING_STANDARDS.md`, `docs/standards/*.md`, `docs/agents/*.md` and `.github/pull_request_template.md`. Keep as they are the code, the configuration keys, the commands, the file names, and the headings and line labels that the scripts read: in `docs/agents/harness.md`, the `- component:` and `- layer:` lines, the `**…**:` labels and the `##` headings; in `docs/standards/*.md`, the `## Project rules` and `## For the plugin` headings and the `Exclude:` lines. Do not touch a file that was already there.

## 6. Write the `TO WRITE` sections

For each `to write` line whose `# TO WRITE` marker is still in `scripts/check.sh` or `.github/workflows/ci.yml`, fill the component's section and the install of its stack in the CI. Follow "Filling a `# TO WRITE` section" of `references/verification-contract.md`.

End: no `TO WRITE` remains in the files you filled.

## 7. Read the gaps

For each `different` file, read `<report>/diff/<path>.diff`. The `project/` side is the file in place, the `template/` side the rendered template. Classify each block:

- **Project addition** (lines in `-` only): content specific to the project, like a rule of `CODING_STANDARDS.md`. That is expected; summarise it in one line.
- **Missing from the project** (lines in `+` only): a template convention absent from the project. Quote it.
- **Divergence** (both): the project and the template say the same thing differently. Quote both versions.

An already present `.claude/settings.json` comes out `different` when it carries other project settings. Add to its `permissions.deny` list the template's rules it lacks, with the Edit tool, without touching the other keys. These rules prevent Claude Code's tools from reading or writing secret files (`.env*` except `.env.example`, `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`, `id_ecdsa*`, `credentials*`). Keep the template's order: a `!` rule only excludes paths of the rules that come before it.

The same file must declare the plugin, so that a teammate who opens the project gets Izanagi. Add the template's `extraKnownMarketplaces` and `enabledPlugins` keys when they are missing, with the Edit tool, without touching the other keys. A `"izanagi@izanagi": false` that is already there stays: it is the user's choice, and `/izanagi:doctor` reports it. `.claude/.gitignore` keeps `settings.local.json` out of git.

A stack without a template always makes `check.sh` and `ci.yml` `different`, because the template keeps `# TO WRITE` where the project has its commands. The check of section 8 covers them, so do not classify these blocks.

Leave the other files as they are. If the user wants to take a missing part or a divergence, make the change they point to, and only that one.

## 8. Check

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-contract.sh" <project root>
```

Each `contract: <file>: <rule>` line is a gap. If the file was created by `install.sh` or filled in section 6, fix it and run again until `contract: met`. If the file was already there, report the gap and propose the fix, which you only make with the user's agreement. `contract: no component, nothing to check` means `harness.md` declares no component. If the project has code, redo the detection of section 2, rewrite the values file with the components found and run section 5 again. `harness.md` then comes out `different`, because `install.sh` set it up without a component. Replace it with `<report>/rendered/docs/agents/harness.md`, then redo sections 6 to 8.

Then run `bash scripts/check.sh --host --full` once: the full version also runs the functional layers. If it fails, report the failure as it is, without hiding it or blaming the harness without evidence. A `command not found` in the `linux` part of a full verification signals a tool missing from WSL: give its Linux install command, then `scripts/check.sh --clean` to start again from a clean cache.

End: the contract gaps are fixed or reported, and you know the result of `check.sh --host --full`.

## 9. Activate

- **Hook.** If `scripts/check.sh` exists, run `git config core.hooksPath .githooks`.
- **Executable bit.** For each `scripts/*.sh` (including `scripts/dev.sh`) and `.githooks/*` created in section 5, run `git add --chmod=+x <file>`. On Windows, git does not see the bit set on disk, and a Linux clone would have a hook that does not run.
- **Slice label.** Only when `team=group`, and once the GitHub remote exists (`git remote get-url origin` succeeds): run `gh label create slice --color 0E8A16 --description "Slice of a milestone" --force`, which creates the label used by the slice issues or updates it. Without a remote, skip it: `slices.sh setup` creates the label at the first milestone plan. `solo` creates no label.

## 10. Report

Give the user:

- the created, identical and different files, with the gaps of section 7 and those of the contract still open;
- the values taken without a question (spec, manual test, location, vault), changeable in `.izanagi/config.env`;
- the optional skills missing from your list of skills, among `mattpocock-skills:codebase-design`, `mattpocock-skills:prototype`, `mattpocock-skills:research` and `mattpocock-skills:wizard`. Say in one line what each brings: help on the shape of a seam, an executable trial during framing, a fact search about a tool, a guide for a step only the user can do. They all come from the same plugin, installed with `claude plugin install mattpocock-skills`. Propose this command and only run it with the user's agreement. No Izanagi flow depends on them.

End with the ordered list of next steps, specific to the project, each with its exact command. Skip those already done:

1. Commit of the framework: `git add <files> && git commit -m "chore: Izanagi framework"` (the message in the project's language). On an empty folder, the commit also takes the created project and its lock file.
2. Tools to install: each tool refused in section 3 and each prerequisite of the type sheet (`npx playwright install`), with its command.
3. For a registry type (`library`, or `cli` in TypeScript or Python), the user sets up trusted publishing on the registry before the first tag. Only they can do it. Propose `mattpocock-skills:wizard` to guide them.
4. For a `desktop`, `game`, `mobile` or `data-ml` type, the project writes the `deliverable` job of `.github/workflows/release.yml` before the first release. As long as this job keeps its `TO WRITE`, it exits with 1 and the release fails.
5. Sections of `docs/CODING_STANDARDS.md` to fill: those that keep an `<!--` comment from the template. Propose the failure classes of the "CODING_STANDARDS.md sections" section of the type sheet. The `docs/standards/<language>.md` files can stay empty: the plugin's general rules for Rust, TypeScript and Python already apply, and the milestones' retrospectives will complete them.
6. First milestone: `/izanagi:milestone`. The framing writes the spec, with `izanagi:brainstorming`.

Propose to run right away the first step you can do yourself, usually the commit, and do it with their agreement.

End: the user has the report and the list of next steps.
