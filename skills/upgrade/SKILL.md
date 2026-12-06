---
name: upgrade
description: Update the Izanagi framework of a project already set up. Applies the migrations one by one on a branch, shows the gaps to the template and opens a PR.
disable-model-invocation: true
---

# Upgrade

You update the framework of a project that already has Izanagi. The scripts of `${CLAUDE_PLUGIN_ROOT}/scripts/migrations/` do the migrations, `install.sh` compares the project to the template. You chain the steps, read the gaps and report. You only overwrite a file the project changed with the user's agreement.

Everything happens on a `task/izanagi-upgrade-<version>` branch and ends with a PR. You push nothing to the main branch.

**Language.** Speak to the user, and write the commits and the PR, in the language of the `language` key of `.izanagi/config.env` (`langue_publique` before 0.10), `en` when the key is missing. The scripts' output lines (`wrote`, `to merge`, `created`, `different`…) are quoted as they are.

## 1. Locate the project

Read the framework's version, the first line that applies:

| Observation | Framework version |
|---|---|
| `.izanagi/config.env` exists | its `izanagi_version` key |
| `docs/agents/jalon.md` exists | before 0.4 |
| neither | no framework: point to `/izanagi:init` and stop |

Read the plugin's version in `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`.

Stop, saying why, if:

- the working tree has uncommitted changes (`git status --porcelain`), apart from the untracked journals of `.izanagi/journal/`;
- the current branch carries a flow in progress (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/state.sh" get` prints a state);
- the repository has no remote, since the update ends with a PR;
- the framework is at 0.4 or later and before 0.10, and another branch carries a flow in progress. The 0.10.0 migration would refuse to run in section 2, after the branch exists. Check it now, after `git fetch`:

  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/migrations/0.10.0.sh" --check <project root>
  ```

  Exit 2 lists, on its error output, the branches (local or `origin/…`) that carry `.izanagi/state.env`. Show the list, and tell the user to finish or abandon each of these flows before the update. Change none of these branches yourself.

Then go back to the up-to-date main branch and create `task/izanagi-upgrade-<plugin version>` (`task/izanagi-upgrade-0.12.0`). Each commit of the update goes on this branch, even when there is no migration to run. If the branch already exists, locally or on `origin`:

- not merged into the main branch (`git merge-base --is-ancestor <branch> <main>` fails): it is an update left halfway. Tell the user, switch to it and resume from the first step not committed;
- merged: add `-2`, then `-3`, to the name until it is free. Delete no branch.

End: you are on the update branch, and you announce in one line its name, the framework's version, the plugin's and the migrations to run.

## 2. Migrate

If the framework's version equals the plugin's, there is no migration to run: go to section 3.

1. List the scripts of `${CLAUDE_PLUGIN_ROOT}/scripts/migrations/`. Each carries in its name the version it reaches (`0.4.0.sh`). Keep those whose version is above the framework's, in version order: `0.10.0` comes after `0.8.0`. A framework from before 0.4 takes them all.
2. For each script, in order:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/migrations/<version>.sh" <project root>
   ```

   Read its output. A line `to merge   <file>` names a project file the script did not rewrite: section 3 handles it. A line `unrecognised: …` quotes a line of the old `docs/agents/jalon.md` the script could not read, and a line `to fill: <key>` a key left empty in `.izanagi/config.env`. A line `to file    <path>` quotes a test file the 0.7.0 migration put in no layer. Keep the list for section 3. Show the `unrecognised` and `to fill` lines to the user, fill the key with their answer, then delete `docs/agents/jalon.md` with `git rm`, with their agreement. Then commit (`chore(izanagi): migration <version>`), naming to `git add` the files of the `wrote` lines, never with `git add -A`. The files of the `deleted` lines are already staged, and naming them to `git add` would make the command fail. Check with `git status --short` that the index contains no journal before committing.
3. If `izanagi_version` of `.izanagi/config.env` still lags behind the plugin after the last migration, write the plugin's version in it and commit.

**Journals.** The 0.4.0 migration stops making git ignore `.izanagi/journal/*.md`, and can move a journal from before 0.3 there (`moved` line). These journals then show as untracked files. Do not commit them on the update branch: the main branch never carries a journal. Each belongs to its milestone's branch, where it is committed after the update.

End: each migration has its commit, `izanagi_version` equals the plugin's version, and no journal is committed.

## 3. Compare to the template

Write a values file in the scratchpad, one value per line:

- each `key=value` line of `.izanagi/config.env`, apart from comments;
- from `docs/agents/harness.md`: each line `- component: <name> | <path> | <stack> | <launch>` becomes `component=<name>|<path>|<stack>|<launch>|<layers>|<old>`, without the spaces around the `|`. `<layers>` lists, separated by commas and in the file's order, the layers of the lines `- layer: <name> | <layer> | <folder> | <command>` of this component (`unit,integration`). For a Python or TypeScript component, `<old>` is the command of its `- layer: <name> | unit | …` line, which the 0.7.0 migration copied from the old `check.sh`. As long as the template's unit layer cannot run (Python without a test in `tests/unit/`, TypeScript without a `test:unit` script in `package.json`), `install.sh` keeps this command in the unit step, and the verification stays green without moving a test. For a Rust component or another stack, leave `<old>` empty, as for a command that is "to define", which the migration writes when the old `check.sh` had no `tests` step. A line `- layer: project | functional | <folder> | <command>` gives `functional_project=<folder>|<command>`. Apart from `<old>`, only read the first two fields of a component's lines, because the command of a Rust layer is a sentence, not a command to run. The "Target systems" line gives `systems`, and the type gives `type`;
- `project_folder`: the name before `-wsl` or `-target` in the `.cache/` line of `scripts/check.sh`.
- `deployment`: the "Deployment" line of `docs/agents/harness.md`. It gives the command written between backticks, or `to define`. Without this line, do not write the key.
- `engine`, in a game: the identifier of the `- **Engine**: <engine>.` line of `docs/agents/harness.md`. Without this line, ask for it first, as the "Since 0.12" paragraph below says.

`language` and `version_component` come from `.izanagi/config.env`, like the other keys. If `version_component` names a component missing from the `- component:` lines, remove the key from the values file, because `install.sh` would exit with an error. The setup then takes the first component. Tell the user, with the removed name and the first component's name.

You thus compare the project to the template with equal values: a gap shown comes from the template or from a project addition, never from a changed value.

**Project without `harness.md`**, set up in 0.1. Detect the components as `/izanagi:init` does for an existing project (a `Cargo.toml` gives `rust`, a `package.json` gives `typescript`, a `pyproject.toml` gives `python`). In `.github/workflows/ci.yml`, `ubuntu-latest` gives `linux`, `windows-latest` gives `windows` and `macos-latest` gives `macos`. Ask the user the application type, among the sheets of `${CLAUDE_PLUGIN_ROOT}/references/types/`.

Then run:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/install.sh" <project root> <values file>
```

The script sets up the missing files (`created`) and writes a report for those that differ (`different`). For each `different` file, read `<report>/diff/<path>.diff`. The `project/` side is the file in place, the `template/` side the rendered template. Classify each block:

- **Project addition** (lines in `-` only): content specific to the project, like a rule of `CODING_STANDARDS.md`. That is expected; summarise it in one line.
- **Missing from the project** (lines in `+` only): a template convention absent from the project. Quote it and propose to add it.
- **Divergence** (both): the project and the template say the same thing differently. Quote both versions.

When `language` is not `en`, a missing part or a divergence that only comes from the language of the prose is not a gap: the template is in English, the project in its language. Carry an addition of the template into the project translated into its language.

You make the change the user points to, and only that one. To take a whole file, replace it with `<report>/rendered/<path>`.

What each version changed in the templates, to present this way:

- **Since 0.2**, for a project set up in 0.1 only. `scripts/check.sh` and `.github/workflows/ci.yml` check per component, accept `--host` and `--clean`, and the CI runs in a matrix of systems. Propose to take them whole. 0.1 kept WSL's Rust builds in `~/.cache/<project_folder>-target`, which `check.sh` no longer uses. On Windows, propose to delete this cache, and run with the user's agreement:

  ```bash
  wsl.exe --exec bash -c 'rm -rf "$HOME/.cache/<project_folder>-target"'
  ```

- **Since 0.3.** `CLAUDE.md` says the `izanagi:*` skills take precedence over any other skill with the same role. `docs/agents/domain.md` names `izanagi:domain-modeling`. If the project has a vault, `docs/agents/vault.md` names the journal's `Decision:` lines.
- **Since 0.4.** `CLAUDE.md` points to `.izanagi/config.env`. `AGENTS.md` is new. In `docs/CODING_STANDARDS.md`, the list of paths outside the review cites `.izanagi/`: add this path to the project's and keep the path of its plans.

- **Since 0.5.** `.izanagi/config.env` carries the `sensitive_paths` key, which the migration adds empty. Ask the user where the project's data, security, migrations and public API are, and write the patterns they give, separated by commas (`db/migrations/*, src/auth/*`). A diff that touches one of these paths goes through the review of the high risk level (`${CLAUDE_PLUGIN_ROOT}/references/risk.md`). The key can stay empty.
- **Since 0.6.** The migration adds `hook_destructive=ask` to `.izanagi/config.env` and `refusals.log` to `.izanagi/.gitignore`, and sets up `.claude/settings.json`. If it prints `to merge   .claude/settings.json`, the project already has this file: add to its `permissions.deny` list the rules it lacks, with the Edit tool, in the order of `${CLAUDE_PLUGIN_ROOT}/templates/core/.claude/settings.json`, without touching the other keys. The setup creates `.gitleaks.toml`, `.github/dependabot.yml`, `.github/workflows/security.yml` and one `docs/standards/<language>.md` per stack. `scripts/check.sh` gains the secret search, and `.github/workflows/ci.yml` the actions pinned by SHA, the install of `gitleaks` and the `audit` job: propose to take them whole, keeping the commands a stack without a template wrote. Remind to install `gitleaks` (`/izanagi:doctor` gives the command). Then list the lines of `docs/CODING_STANDARDS.md` that name a construct specific to one language (a keyword, a standard library type, a stack tool), and propose to move each into `docs/standards/<language>.md`, one by one, with the user's agreement.

  For each `docs/standards/<language>.md`, compare the rules of the `## For the plugin` section to those of `${CLAUDE_PLUGIN_ROOT}/references/languages/<language>.md`. A rule the plugin now carries, even reworded, is removed from the project: show both versions and remove it with the user's agreement.
- **Since 0.7.** The migration writes in `.izanagi/config.env` the `mutation` key (`yes` when every component's stack has a template), `mutation_timeout=15` and `browser` (`yes` if a `playwright.config.*` exists). In `docs/agents/harness.md`, it replaces the old "Couches de test" line with the layers section: each component gets the unit layer with its old test command, and an integration or functional layer when its folder already contains tests. It writes neither `scripts/check.sh` nor `.github/workflows/ci.yml`. The values file therefore takes the layers from the `- layer:` lines of `harness.md`, as the start of this section says.

  `scripts/check.sh` and `.github/workflows/ci.yml` come out `different`. Show the gap of each. The template runs one `-- <component>: <layer>` step per declared layer instead of the `tests` step, accepts `--full`, and the CI runs `bash scripts/check.sh --host --full` and gains the `coverage` job. Tell the user that a `ci.yml` set up in 0.6 runs `--host` alone, and `check-contract.sh` reports it (rule 7) as long as `ci.yml` is not taken from the template. Propose to take both files whole, keeping the commands a stack without a template wrote. As long as the template's unit layer cannot run, the taken unit step keeps the project's old test command, and `harness.md` comes out `identical`, except for the unit command of a Rust component. The values file gives no old command to a Rust component, and the setup writes the template's unit command instead of the one the migration copied.

  Then list the migration's `to file` lines. Each is a test file outside the folder of every layer, which the migration did not move. Do not move it either (decision 114). Propose to the user a project task (`/izanagi:task`) that puts these files in their layer's folder. The migration does not declare a layer the template's command could not run. A TypeScript `tests/integration/` folder without a `test:integration` script, or a `tests/functional_*.rs` without the `functional` feature, gives `to file` lines. After a partial tidy-up followed by an upgrade, the unit step takes the template's command, and the files still to file no longer run in the verification.

  In that task, once the files are tidied, the project adds what the template's command expects, and a `- layer:` line in `harness.md` for each new layer, then runs `/izanagi:upgrade` again to take `check.sh` and `harness.md` with the tidied layers:

  - TypeScript: in `package.json`, the `test:unit`, `test:integration` and `test:functional` scripts of the declared layers, and in the Vitest configuration one `test.projects` project per layer (`unit`, `integration`, `functional`), as `${CLAUDE_PLUGIN_ROOT}/references/interview.md` describes;
  - Python: the `tests/unit/`, `tests/integration/` and `tests/functional/` folders, without two test files with the same name;
  - Rust: for a functional layer, the `functional = []` feature in `[features]` of `Cargo.toml` and one `[[test]]` entry with `required-features = ["functional"]` per `tests/functional_<name>.rs` file. Rust's unit and integration layers need nothing.

  Remind to run `/izanagi:doctor`: it checks each stack's mutation tool when `mutation=yes` (`cargo-mutants`, Stryker, `mutmut`) and the Playwright browsers when a functional layer uses them, and gives the install command.
- **Since 0.8.** The migration adds `langue_publique=fr` to `.izanagi/config.env` if it is missing (the 0.10.0 migration renames it `language`), and writes `version_composant` in it (`version_component` after 0.10.0) with the first component when the key is missing or stays empty. It adds a deployment line under the manual test line in `docs/agents/harness.md`, which the 0.10.0 migration turns into `- **Deployment**: to define.`. For an api or web-frontend type, it prints `to define  deployment: …`. Then ask the user for the command that deploys a version, write it between backticks in this line (`` - **Deployment**: `<command>`. ``), then run the setup again. The line can stay "to define". The values file takes `deployment`, `language` and `version_component` as the start of this section says.

  The setup creates `.github/workflows/release.yml`, `scripts/release-notes.sh` and `.github/pull_request_template.md`, plus `.github/workflows/deploy.yml` when the "Deployment" line carries a command. `.github/workflows/ci.yml` comes out `different`. `.github/workflows/security.yml` and `.github/dependabot.yml` come out `created` on a project set up before 0.6, `different` otherwise. Show the gap of each `different` file. `ci.yml` and `security.yml` gain the `analysis` job (Semgrep), which `check-contract.sh` asks for (rule 13). `dependabot.yml` gains each component's ecosystem, and the `pip` entry for `tools/python/`. From 0.13.1, `tools/python/` comes out `created`: these files pin the Python tools of the CI with their hashes (Semgrep, and gdtoolkit or pip-audit for their stacks), and `ci.yml`, `security.yml` and `check.sh` read them. Propose to take these files whole, keeping the commands a stack without a template wrote.

  `CHANGELOG.md` is not created. The first release creates it, without the past versions. Tell the user that `/izanagi:milestone` writes the changelog section when it closes a milestone, and that `release.yml` publishes on the `vX.Y.Z` tag. Remind them of the settings only they can make, depending on the type's deliverable: trusted publishing on crates.io, npm or PyPI, and the deployment secrets.
- **Since 0.11.** The 0.12.0 migration adds `audit/` and `cache/` to `.izanagi/.gitignore`, where `/izanagi:audit` writes its runs and `cve.sh` keeps the KEV catalogue, and the CVE thresholds `cve_score=8.0` and `cve_epss=0.10` to `.izanagi/config.env` when they are missing. It runs even while a flow is open. If it prints `to merge   docs/agents/harness.md`, the file has no `**Security domains**` line: propose the domains as `/izanagi:init` does (the "Security domains" paragraph of `${CLAUDE_PLUGIN_ROOT}/skills/init/SKILL.md`), then add the line `- **Security domains**: <names separated by commas>.` after the `Deployment` line, with the Edit tool. The values file of the setup takes the `security_domains` key with the same names. The `to merge   docs/agents/harness.md` line comes back on each rerun until the line exists. Tell the user that `/izanagi:audit` now exists, and that the milestone proposes it before its PR. Tell them also that the flows now read the Dependabot alerts and that a blocking one stops the closing of a milestone and the tag of a fix (`${CLAUDE_PLUGIN_ROOT}/references/cve-alerts.md`); propose to enable the alerts as `/izanagi:init` does if `/izanagi:doctor` reports them disabled.
- **Since 0.12.** The 0.13.0 migration sets `izanagi_version` and changes nothing else in a project that is not a game. In a game, it adds `gdd=docs/gdd.md` to `.izanagi/config.env` when the key is missing. It runs even while a flow is open, and a plan in progress keeps its slices without `**Playtest:**` lines. If it prints `to merge   docs/agents/harness.md`, the file lacks the `Engine` line or the `## Tools` section. Ask the user the engine question of `${CLAUDE_PLUGIN_ROOT}/references/interview.md`, among the sheets of `${CLAUDE_PLUGIN_ROOT}/references/engines/` and `none`, and write `- **Engine**: <engine>.` after the `Type` line with the Edit tool. The values file of the setup takes `engine` from it, and the setup shows the missing `## Tools` section: take it from the template. The stack of the component does not change: its `- component:` line stays as it is, whatever the engine. If the migration prints `to merge   .gitattributes`, run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/game.sh" lfs <project root>`, which appends the missing Git LFS lines and keeps the others; the setup also prints them as `lfs: added` lines. Tell the user that the next framing writes the GDD (`docs/gdd.md`), that the framing now proposes tools and MCP servers, and that `${CLAUDE_PLUGIN_ROOT}/docs/guide/games.md` describes the game type. Remind them to install Git LFS and to run `/izanagi:doctor`.
- **Since 0.10.** The 0.11.0 migration adds `team=solo` to `.izanagi/config.env`, after the `language` line, and creates `.claude/.gitignore` (`settings.local.json`). It runs even while a flow is open. If it prints `to merge   .claude/settings.json`, the file does not declare the plugin: add the template's `extraKnownMarketplaces` and `enabledPlugins` keys with the Edit tool, in the order of `${CLAUDE_PLUGIN_ROOT}/templates/core/.claude/settings.json`, without touching the other keys. A `"izanagi@izanagi": false` stays as it is. The `to merge   .claude/settings.json` line comes back on each rerun until the plugin is declared. `CLAUDE.md` and `CONTRIBUTING.md` come out as missing from the project or `different`: propose the template's text. Tell the user how to change `team`: edit the key in `.izanagi/config.env`, then run `/izanagi:upgrade`.
- **Since 0.9.** Names move to English. The 0.10.0 migration refuses to run as long as a branch of the project carries `.izanagi/state.env`: it lists these branches, and the user finishes or abandons each flow before running `/izanagi:upgrade` again. It renames the keys of `.izanagi/config.env` (`branche` becomes `branch`, `chemins_sensibles` becomes `sensitive_paths`, `langue_publique` becomes `language`…), translates the hook values and the `oui`/`non` (`block`, `warn`, `ask`, `yes`, `no`), and renames `.izanagi/refus.log` to `.izanagi/refusals.log`. It renames the test layers in the project's code: `tests/unitaires` and `tests/fonctionnels` become `tests/unit` and `tests/functional` (`moved` lines), the Rust files `tests/fonctionnel_*.rs` become `tests/functional_*.rs`, and `package.json`, `Cargo.toml`, `pyproject.toml` and the Vitest and Playwright configurations follow (`test:unit`, `test:functional`, `functional` feature, `unit` and `functional` Vitest projects). A `to merge   <old> into <new>` line names a folder whose destination already existed: tell the user, who merges the two folders. It renames `securite.yml`, `deploiement.yml` and `notes-de-version.sh` to `security.yml`, `deploy.yml` and `release-notes.sh`. It rewrites in English the lines the scripts read: in `scripts/check.sh` the section markers and step labels, in the workflows the `analysis` job and the `IZANAGI_COVERAGE` and `IZANAGI_BROWSER` variables, in `docs/agents/harness.md` the headings, labels and `- component:` and `- layer:` lines, in `docs/standards/*.md` the `## Project rules` and `## For the plugin` headings and the `Exclude:` lines. Commit the `moved` files with `git add -A -- <old> <new>`, because a move leaves a deletion to stage.

  The setup then shows the rest of the templates in English: `scripts/check.sh`, the workflows, `harness.md` and the prose files come out `different`. When `language` is `en`, propose to take `check.sh`, the workflows and `harness.md` whole, keeping the commands a stack without a template wrote. When it is another language, take the scripts and workflows the same way, and translate the prose additions of the template into the project's language. Other files can still name the old test folders (an import, a documentation page): the check of section 4 finds them, and you fix each with the user's agreement. Tell the user that the commands are now `/izanagi:milestone` and `/izanagi:contribute`, that the next milestones' branches start with `milestone/`, and that Izanagi now speaks and writes in the language of the `language` key.

A stack without a template always makes `check.sh` and `ci.yml` `different`, because the template keeps `# TO WRITE` where the project has its commands. Do not classify these blocks: the check of section 4 covers them.

If `docs/agents/harness.md` was just created, each component only has the unit layer in it. Propose to add the layers of the type sheet the project already tests, by writing the fifth field of each `component=`, then run `install.sh` again.

Commit the accepted takes (`chore(izanagi): framework <plugin version>`), naming to `git add` the created or taken files.

End: each gap is taken or left by the user's decision.

## 4. Check

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-contract.sh" <project root>
```

Each `contract: <file>: <rule>` line is a gap. Report it and propose the fix, which you make with the user's agreement.

Then run `bash scripts/check.sh --host --full`, like the CI. If it fails, report the failure as it is, without hiding it or blaming the update without evidence.

For each `scripts/*.sh` and `.githooks/*` created or taken, run `git add --chmod=+x <file>`.

End: you know the result of the contract check and of `check.sh --host --full`.

## 5. Open the PR

Push the update branch and open the PR to the main branch (`gh pr create`, body passed through `--body-file`). The body lists the migrations run, the files taken, the gaps left with their reason, and pastes the output of `check.sh --host --full`.

Report to the user:

- the starting version and the version reached;
- the migrations and what each did;
- the gaps taken and those left;
- what remains to do after the merge: on each open flow branch (`milestone/*`, `task/*`, `fix/*`), merge the main branch to bring the new framework there. `/izanagi:milestone` then creates the state of a milestone started before 0.4;
- the journals left untracked in `.izanagi/journal/`, to commit each on its milestone's branch.

End: the PR is open and the user has the report.
