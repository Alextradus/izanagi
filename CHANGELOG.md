# Changelog

This file follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project follows [semantic versioning](https://semver.org/spec/v2.0.0.html). Each entry names the commands, scripts and keys as they were in that version.

## [Unreleased]

## [1.0.0] - 2026-12-10

1.0 meets the criterion of `docs/specs/2026-11-26-izanagi-1.0-criterion.md`. A reference project on the Rust stack ran a full milestone, a `task`, a `fix` and a first release whose deliverable ran on a system without the toolchain. The fifteen required reception issues are closed, as are the four frictions of the reference milestone (#49 to #52) and the validation of the decisions taken without agreement (#13). The upgrade from 0.14.0 has no migration script: `/izanagi:upgrade` writes the version.

### Changed

- The harness spec records that decisions 38, 40 and 41 are validated, with their names since 0.10: the `risk`, `issue` and `fix` keys of `state.env`, the `sensitive_paths` key of `config.env`, and the `start`, `work`, `review`, `test`, `closing` and `diagnosis` phases. Decisions 260 to 263 record what the 0.5 code did beyond its plan: `fix` can be started by `milestone`, a milestone fix keeps its round and level in the milestone journal, `fix` proposes the risk level after the diagnosis, and a given-up `task` or `fix` leaves neither state nor branch (#13).

### Fixed

- The plugin's CI extracts gitleaks with 7-Zip on Windows. The `windows-latest` image no longer has `unzip` in Git Bash, so the job stopped before the first suite (#149).

## [0.14.0] - 2026-12-07

0.14 lets you try Izanagi on a repository that has no framework. `/izanagi:review`, `/izanagi:audit` and `/izanagi:doctor` run in any git repository, and a CI runs the plugin's own suites on Linux and Windows. The upgrade from 0.13.x has no migration script: `/izanagi:upgrade` writes the version.

### Added

- A CI for the plugin, `.github/workflows/tests.yml`. On each pull request to `main` and each push to `main`, it runs the nine suites of `tests/` on `ubuntu-latest` and `windows-latest` (Git Bash), and `claude plugin validate .` on Linux. The actions are pinned by SHA, the token is read-only and the job has a 60-minute timeout. A case that cannot run in an environment (no `gitleaks`, `cygpath` or `timeout`, or a Windows short-name check on Linux) prints a line `skip: <reason>` and the suite counts it. `CONTRIBUTING.md` describes the CI (#134).
- `/izanagi:review [<pull request number> | <base>]` reviews the current branch against its main branch, a base or a pull request, with or without `.izanagi/config.env`. Without the framework, the diff goes in `.git/izanagi-review/`, the risk level is `normal` unless you change it, and the Spec axis is the pull request's description or your answer to one question. A number needs the pull request's head branch checked out, which the review proposes with `gh pr checkout`. When you cannot push to that branch, the review runs in findings-only mode: one round on `gh pr diff`, no checkout, no fix, no issue, no commit, and the findings in its last message. `/izanagi:milestone convergent` starts the same review (#135).
- `/izanagi:doctor` runs in any git repository. Outside an Izanagi project, it checks `git`, `bash`, `gh`, `gh logged in` and the command of each `.mcp.json` server, then prints `skip    framework: not an Izanagi project, /izanagi:init sets it up`.
- `doctor` reads the agent configuration: `.claude/settings.json`, `.claude/settings.local.json` and `.mcp.json` of the project, reported as `gap` lines, and `~/.claude/settings.json` and the `mcpServers` of `~/.claude.json`, reported as `warn` lines. It reports `Bash`, `Bash(*)` and `Bash(:*)` in `permissions.allow`; `Edit` and `Write` without a pattern or with a pattern outside the project; `permissions.defaultMode` set to `bypassPermissions`; a hook that pipes a download into a shell; a package started by `npx`, `bunx`, `uvx`, `pnpm dlx` or `pipx run` without an exact version, in a hook or an MCP server; an MCP `url` in `http://` that is not local; and a token in the `env` of a tracked project file. A `warn` line never changes the exit code, and `doctor` never edits your user files. A token is never printed: the line names its prefix, and the word after an option that `doctor` does not know is printed as `an argument` (#136).
- `/izanagi:review` and `/izanagi:audit` end, in a repository without `.izanagi/config.env`, with one line on what `/izanagi:init` would add (#135).

### Changed

- `doctor.sh` exits with 2 only for a wrong call or a folder outside a git repository. Before 0.14, it also exited with 2 in a git repository without `.izanagi/config.env` (#136).

### Fixed

- The destructive command guard compares paths in one form under Git Bash. `/tmp/x`, `/c/Users/u/Temp/x` and the same path with an 8.3 short name (`RUNNER~1`) are now one folder, including for a path that does not exist yet, so that the guard no longer misjudges whether a `rm -rf` target is inside the repository or in a temporary folder (#134).
- `check-contract.sh` reads the CI file into a variable before it searches it with `grep -q`, which failed under `set -o pipefail` (#134).
- `tests/tools.sh` runs in a git repository when it checks `doctor` on a game (#136).

## [0.13.1] - 2026-12-06

### Fixed

- The CI that `init` writes resolves nothing at run time. Semgrep, gdtoolkit and pip-audit install with `--require-hashes` from `tools/python/<tool>.txt`, where each package carries its hash, compiled from `tools/python/<tool>.in` with `uv pip compile --generate-hashes --universal`. `setup-uv` takes a fixed `version`. Semgrep runs the rules of `semgrep/semgrep-rules` for the project's languages, at a fixed commit whose archive is checked against its SHA-256, instead of the registry's `p/default`. `dependabot.yml` follows `tools/python/` with the `pip` ecosystem. The Godot `check.sh` runs gdtoolkit from a virtual environment kept in `~/.cache/izanagi/` instead of `uvx`. Rule 6 of `check-contract.sh` accepts a `pip install` with `--require-hashes` (#113).
- `/izanagi:doctor` checks, on Windows with `linux` as a target, each tool of `check.sh` in WSL too (`gitleaks` and the stack's tools), and gives the install command. A tool found only under `/mnt/` is the Windows one, which `check.sh` does not use in WSL. `init` checks `gitleaks` in WSL with the other tools (#118).
- Without a GitHub remote, the `dependabot alerts` line of `doctor` says `no GitHub remote: create the repository (gh repo create), then the alerts can be read`, instead of the raw error of `gh api` (#125).
- The push hook lets through the first push of the main branch to a named remote that does not have it (no remote-tracking branch, and `git ls-remote` finds no such branch on the remote), with a message, so that a repository created during a milestone can receive its main branch. `milestone` pushes the main branch first after `gh repo create`, so that it becomes the remote's default branch (#119).
- The `.githooks/pre-push` hook skips `check.sh` when the push sends no code: every reference is a deletion, or a tag whose commit the remote already has. The game's hook still hands the references to `git lfs pre-push` (#122).
- A milestone slice makes one tracking commit per review round and one at its merge, instead of one more per task and two at the merge. `task-loop` no longer commits `chore(izanagi): journal, task N`: the task lines and the ticks of the plan wait for the first review round, which `review` commits with `--with <the plan>`. The slice start writes `slice=<N> round=0` without a commit. `state.sh restore <branch>` takes `--with <path>`, so the line of the merge goes in the same commit as the restored state. The implementer commits only the files of its task (#110).
- When a step of the plan writes a rule that the spec does not determine, `planning` adds one review point per boundary case of that rule, each with its test in the task that writes the rule, and the plan review checks it (#111).
- A fix born in a milestone closes its issue after the merge into the milestone branch, with `slices.sh close <issue> <PR>`, since `Closes #<n>` only acts on a merge into the default branch (#120).
- When Nits and Judgments are applied after a review round with no Important, `review` runs a Spec round on their diff, which does not count toward the cap and judges any deviation of the implementer from its brief (#121).
- `audit.sh check` accepts a trace range, `path:first-last`, as one entry, and its message names both forms. The hunter, the verifier and `evidence.md` give the exact grammar of a `Trace`: entries separated by `, `, each with its path, without backticks or words. `audit` copies the verifier's trace or rewrites it in that form before the check (#123).
- In critic mode, the hunter starts its answer with a `Read:` line naming the reference files it read in full, and takes the class of each row from the type sheets and domain files. `audit` sends the critic back once when a file is missing from that line or a row has an unknown class, and `audit.sh check` reports a ledger row whose class is unknown (#124).
- `init` picks the GUT version that runs on the project's Godot version, instead of always the latest. The new `scripts/game.sh gut <Godot version>` reads it from the "GUT versions" table of `references/engines/godot.md` (Godot 4.3 and 4.4 take GUT 9.4.0) and fails on a version the table does not have (#112).
- The comments of the Godot templates no longer cite the Godot 4.7.2 and GUT 9.7.1 versions read when the templates were written (#114).
- `install.sh` writes the `export_presets.cfg` of a game's Godot component, with a `Linux` and a `Windows` preset for those target systems, so that the first `v*` tag exports instead of failing in the `deliverable` job. A macOS preset is still made in the editor (#115).
- When no component has a dependency audit (a project with Godot components only), `ci.yml` and `security.yml` have no `audit` job, instead of one that passed without checking anything. A comment says why, and the `issue` job of `security.yml` no longer waits for it (#116).
- In a Godot game, the files of `addons/` stay out of Git LFS: `templates/game/lfs/godot.txt` has an exclusion line `!**/addons/**`, which `game.sh lfs` writes as `**/addons/** !filter !diff !merge` after every LFS line and moves back to the end when a tool adds its patterns. On a `.gitattributes` it creates, `install.sh` prints the patterns it wrote (`lfs: added`, `lfs: excluded`) instead of `lfs: up to date` (#117).

## [0.13.0] - 2026-12-06

### Added

- The `game` type gets a living game design document: `docs/gdd.md`, from `templates/game/gdd.md`, whose path the new `gdd` key of `.izanagi/config.env` holds. The first framing of a game writes it with you before the spec, each spec of a game has a `**GDD:**` line naming the sections it delivers or changes, `grilling` says when a decision goes against a pillar, the milestone review passes those sections to the Spec reviewer, and the closing checks the GDD against the merged game.
- A type sheet may have a `## Framing questions` section, which `brainstorming` and `grilling` cover. The game sheet asks about feedback to the player, controls, camera, difficulty, save, accessibility, platforms and frame rate, and the size of the assets.
- In a game, a slice that can only be seen by playing has a `**Playtest:**` line instead of `**Acceptance:**`: the actions to perform and the feedback expected for each, from the GDD. The slice PR copies it and the targeted test goes through it.
- Engine sheets in `references/engines/` (`godot`, `bevy`, `phaser`, `unity`, `unreal`). `init` asks for the engine of a game, writes `- **Engine**: <engine>.` in `docs/agents/harness.md`, and takes the component's stack from it: Godot gives `godot`, Bevy `rust`, Phaser `typescript`, Unity and Unreal a `# TO WRITE` section with the commands of their sheet.
- The `godot` stack, in GDScript, in `templates/godot/`: `check.sh` checks the Godot version against `.godot-version`, runs gdtoolkit's format and lint and the GUT tests of each layer, and fails on `SCRIPT ERROR` or `Parse Error` even when Godot exits with 0. The CI downloads the pinned Godot from the official releases and checks its SHA-512. The release's `deliverable` job exports each preset. `init` creates a Godot project in an empty folder.
- Tool sheets in `references/tools/` (`blender`, `aseprite`, `level-and-audio`). The framing of a game proposes the tools a milestone needs, writes each accepted one in the new `## Tools` section of `harness.md` (`- tool: <name> | <version> | <sources> -> <exports>`), and installs it only with your agreement. A paid tool goes to `mattpocock-skills:wizard`.
- `scripts/assets.sh` in a game: `export` runs Blender or Aseprite without a window on the changed sources, and `check`, run by `check.sh`, fails on a source never exported, changed since its export, or whose export is missing. It compares hashes kept in `assets/.exports`.
- Git LFS in a game. `scripts/game.sh lfs <project>` appends to `.gitattributes` the Git LFS lines of the engine and of each tool, and keeps the other lines. `init` runs it and `git lfs install --local --skip-repo`; the game's `.githooks/pre-push` calls `git lfs pre-push` after `check.sh`. The CI restores the LFS files from a cache keyed on the list of LFS objects, and the Godot export checks them out.
- MCP servers: each engine and tool sheet has a `## MCP` section. The framing of a game proposes the servers; a shared one goes in `.mcp.json` with a pinned version, a personal one stays in your local configuration. No check, CI job or flow depends on a server.
- `/izanagi:doctor` checks, in a game, Git LFS, each tool line and its version, and the Godot version of each Godot component (in WSL too when Linux is a target on Windows). In any project, it checks the command of each server of `.mcp.json`.
- New failure classes in the game sheet: feedback missing for an action, logic tied to rendering, an asset path the export does not produce, editor code from an unknown source, an MCP server without a pinned version.
- `docs/guide/games.md` describes the game type.
- The 0.13.0 migration, run by `/izanagi:upgrade`, sets the version, adds the `gdd` key to a game, and prints `to merge` for `docs/agents/harness.md` when the `Engine` line or the `## Tools` section is missing, and for `.gitattributes` when Git LFS lines are missing. `upgrade` then asks for the engine and runs `game.sh lfs`. The component's stack does not change. It runs while a flow is open.

### Changed

- A flow step makes one `chore(izanagi)` commit, not one for the state and one for the journal. `state.sh` takes `--with <path>` (repeatable, with `--commit`): the journal's pending lines go in the same commit as the state, or alone when the state did not change. `task`, `fix`, `milestone` and `review` write their journal lines without committing and let the next state commit carry them, and a review round commits its round and journal lines together. A state write with no change still makes no commit (#55, #57).

### Fixed

- The destructive-command hook no longer asks before `rm -rf` of a folder under the system temporary folder (`/tmp`, `/var/tmp`, `$TMPDIR`), or of a variable the same command sets from `mktemp` (`T=$(mktemp -d)`, then `rm -rf "$T"`). The temporary folder itself, a `..` in the path, a variable not set from `mktemp` and everything else outside the repository still ask (#49).
- `/izanagi:init` checks each component's mutation tool (`cargo-mutants`, Stryker with its Vitest runner, `mutmut`) when `mutation` is going to be `yes`, after the lock file. It gives the install command of `doctor.sh` and runs it with your agreement. If you refuse, it writes `mutation=no`, instead of leaving `mutation=yes` on a project where no mutation pass can run (#60).
- The plan review of `planning` checks each signature of the plan against the rules of the languages the plan touches (`references/languages/`, and the project's `docs/standards/`), before you approve the plan. A bare `f64` for a duration no longer reaches the first slice review and forces a rewrite of the later tasks (#50).
- When a command of a slice (`**Try it:**`, a step, `manual_test`) cites data that git does not carry, the plan gives the slice a `**Test data:**` line saying where the data comes from. The slices phase checks that the data exists before the targeted test, and asks you to provide it if not (#52).
- `/izanagi:upgrade` lists the flows in progress on other branches before it creates its branch, through `0.10.0.sh --check`, instead of meeting the refusal of the 0.10.0 migration once the branch exists (#98).
- `/izanagi:upgrade` works on `task/izanagi-upgrade-<version>`. A branch of that name not merged into the main branch is an update left halfway, and `upgrade` resumes it. A merged one gets a suffix, `-2` then `-3` (#98).
- `/izanagi:audit` no longer lets a hunter return a sibling of an already rejected root cause under another symbol. The new `audit.sh rejected <audit folder> [<path>…]` lists the rejected records of earlier runs with their `Reason`, `same` or `changed` for their files, and section 6 passes the lines for a unit's surface to its hunter, who drops a candidate that a reason already refutes (#99).
- `/izanagi:audit` no longer lets the verdict or the severity of a fingerprint move between two runs on unchanged code. The new `audit.sh earlier <audit folder> <fingerprint>` prints the newest earlier record, and section 8 passes it to the verifier, who must name the `path:line` fact that explains a change in a `Changed because:` line. Without one, the audit keeps the earlier verdict and severity (#99).
- `audit.sh advisory` refuses a private repository before any call to GitHub, and points to `audit.sh issue`. A 404 from the security advisories endpoint no longer reads `admin role needed`: it says that advisories are not available on the repository, or that the role is missing (#100).

## [0.12.0] - 2026-12-05

### Added

- `/izanagi:audit [--since <ref> | <path>…]`, a read-only security audit of the project's source. It writes a registry of units (surface, trust boundary, vulnerability class) in `.izanagi/audit/<date>-<n>/ledger.md`, announces the count of subagents and waits for your agreement, then runs one `security-hunter` per unit, one critic that names the units the registry misses, and one `security-verifier` per candidate. `report.md` gives the confirmed findings by severity, the findings to validate, the count of rejected ones and what was not covered, with the line `Partial: yes` when units were left aside. A second run on unchanged files reuses the earlier verdicts. Each confirmed finding can be published with your agreement, as a draft security advisory on a public repository or as an issue labelled `security` on a private one, and is proposed for `/izanagi:fix` at the high level.
- `scripts/audit.sh` (`new`, `slugs`, `check`, `prior`, `visibility`, `advisory`, `issue`) creates an audit run, checks its files and publishes its findings.
- The security domains: seven files in `references/security/domains/` (`supply-chain`, `llm-agents`, `auth-sessions`, `data-isolation`, `resource-exhaustion`, `cloud-deployment`, `native-memory`), each with the classes it adds. `init` proposes them from the type and the repository's content, and writes them to the `**Security domains**` line of `docs/agents/harness.md`. The "Security" section of each type sheet now lists classes with a slug. `references/security/evidence.md` sets the bar of a finding, its verdicts and its severities.
- At the high risk level, a fresh `security-verifier` tries to refute each Important finding of `reviewer-security`, and sees that finding alone. A `confirmed` finding stays Important, a finding `to validate` becomes a Judgment, a `rejected` one is dismissed with its reason in the journal.
- Before its pull request to the main branch, the milestone proposes an audit: on the whole project when it has a deployment command, no `v*` tag yet, or a new major version, and on its own changes otherwise. The audit never blocks the milestone, and a refusal is noted in the journal.
- `scripts/cve.sh` (`list`, `check`, `publish`) reads the open Dependabot alerts. An alert is blocking when its CVSS score reaches `cve_score` (8.0) and an exploitation is known: the CVSS vector, the CISA KEV catalogue, or an EPSS of at least `cve_epss` (0.10). It is watched when its score reaches `cve_score` and it can be reached from the network without a privilege. Both thresholds are keys of `.izanagi/config.env`.
- `milestone`, `task` and `fix` list these alerts at their start, and propose to publish each one as a draft advisory or an issue. A blocking alert stops the closing of a milestone and the tag of a fix until it is fixed or dismissed on GitHub with a comment. When the alerts cannot be read, the flow goes on only if you say so, and the journal keeps `CVE gate: skipped, <reason>`. `references/cve-alerts.md` describes the procedure.
- `/izanagi:doctor` checks the audit folder, the security domains, the CVE thresholds and whether the Dependabot alerts can be read. `status.sh --cve` prints `CVE alerts: <n> blocking, <m> watched`, and `/izanagi:status` shows it. `init` proposes to enable the Dependabot alerts.
- The 0.12.0 migration, run by `/izanagi:upgrade`, adds `audit/` and `cache/` to `.izanagi/.gitignore` and the CVE thresholds to `config.env`, and prints `to merge   docs/agents/harness.md` when the security domains line is missing, which `upgrade` then proposes. It runs while a flow is open.
- `references/security/NOTICE.md` credits cloudflare/security-audit-skill (MIT), whose content the security references, the hunter and the audit adapt.

### Changed

- `scripts/lib.sh` holds the GitHub publishing helpers that `audit.sh` and `cve.sh` share.

The first four slices of the 0.13 milestone (the `game` type: framing questions and GDD, engine sheets, the Godot stack, tool sheets with asset export and Git LFS) are already on the main branch and ship in this version. The `[0.13.0]` entry will describe them once the milestone is complete.

## [0.11.0] - 2026-12-03

### Added

- The `team` key of `.izanagi/config.env`, `solo` (the default, and the value of a missing key) or `group`. `/izanagi:init` asks it right after `language`. To change it later, edit the key and run `/izanagi:upgrade`. `/izanagi:doctor` checks that it is `solo` or `group` and that `.claude/settings.json` declares the plugin, and in `group` that `gh` is logged in and that the user can push to the repository.
- Group flow. The `owner` key of `.izanagi/state.env`, written by `state.sh start` in `group` from `gh api user`, names the person who opened the milestone. In `group`, `/izanagi:milestone` has the owner assign the slices to the repository's collaborators at the end of the plan phase, then creates the `slice` label, a GitHub milestone and one issue per slice, and writes `**Issue:** #<number>` under each slice heading of the plan. Only the owner carries the framing, the plan, the milestone review, the test and the closing. A contributor's `/izanagi:milestone` lists the remote milestones, then proposes the first open slice assigned to them whose dependencies are closed. After a slice's merge, the flow closes its issue with `Merged in #<PR>`. A milestone opened before 0.11 gets no issues, and its first user in `group` is asked whether they own it.
- `scripts/slices.sh` (`whoami`, `collaborators`, `setup`, `create`, `list`, `close`, `drop`, `assign`, `edit`) does the GitHub work for the slice issues. `status.sh` lists them under each milestone in `group`, with the assignee and the open pull request, and ends with `all slices merged: milestone review by <owner>` when they are all closed.
- A `**Depends on:**` line on each slice of the plan, filled by `izanagi:planning` with the user. A plan from before 0.11 depends on each previous slice.
- `state.sh restore <branch>` writes the state of that branch (or of `origin/<branch>`) into the slice branch and commits it.
- The remote check: before creating a slice branch, and before a slice review, `milestone` and `review` run `git fetch` and look for a remote branch or an open pull request for the same slice. The user's own is resumed without asking, someone else's is named and the flow asks before going on.
- The project's `.claude/settings.json` declares the plugin (`extraKnownMarketplaces` with the `izanagi` marketplace, `enabledPlugins` with `"izanagi@izanagi": true`), so that Claude Code proposes the install to anyone who opens a clone. An `enabledPlugins` entry set to `false` stays, and `doctor` reports it. Personal settings go in `.claude/settings.local.json`, which the new `.claude/.gitignore` keeps out of git.
- The project's `CLAUDE.md` tells Claude to say, when no `izanagi:*` skill is available, that the plugin is missing and to give the install commands. In `group`, the project's `CONTRIBUTING.md` gets a section on preparing a machine.
- `docs/guide/getting-started.md` says how a second machine or a contributor joins a project, and `docs/guide/flows.md` describes the group flow.
- The 0.11.0 migration, run by `/izanagi:upgrade`, adds `team=solo` to `config.env`, creates `.claude/.gitignore` and prints `to merge   .claude/settings.json` when the plugin is not declared, which `upgrade` then adds without touching the other keys. It runs while a flow is open.

### Changed

- Each slice writes its own journal, `.izanagi/journal/<plan>-tN.md`, on its slice branch, and writes the line `Slice N: merged, …` in it before the merge. Nobody writes the milestone journal during the slices phase. The milestone review, the vault and `/izanagi:retro` read it, then the slice journals in slice order. A milestone opened before 0.11 keeps its single journal until it closes.
- The state of the milestone branch keeps `phase=slices` and no slice field during the slices phase. Before the merge, the slice runs `state.sh restore <milestone branch>`, so its pull request does not change `.izanagi/state.env`. Two slices carried out in parallel merge without a conflict on `.izanagi/`.
- `check.sh` prints the install command of `gitleaks` for the current system when it is missing, instead of only pointing to `/izanagi:doctor`.

### Removed

- The `/izanagi:jalon` and `/izanagi:contribuer` aliases, kept in 0.10 only. Use `/izanagi:milestone` and `/izanagi:contribute`.

## [0.10.0] - 2026-12-02

### Added

- The `language` key, an ISO 639-1 code that `/izanagi:init` asks first (`en` by default). Claude speaks this language during the flows and writes the project's files in it: spec, plan, journal, project rules, commit messages, pull requests, issues, changelog and release notes. `init` translates into it the prose files it sets up.

### Changed

- English is the plugin's source language: skills, subagents, references, templates, script and hook messages, tests, guide and README. The past specs, plans and this changelog are translated too.
- The commands, flows and scripts have English names. `/izanagi:jalon` becomes `/izanagi:milestone` and `/izanagi:contribuer` becomes `/izanagi:contribute`; both old names stay as aliases in 0.10 only. Milestone branches start with `milestone/`, and the phases are `framing`, `plan`, `slices`, `review`, `test` and `closing`. `attendre-ci.sh`, `historique.sh` and `refus.sh` become `wait-ci.sh`, `history.sh` and `refusals.sh`, and `check.sh --complet` becomes `check.sh --full` (the old option stays accepted).
- The keys of `.izanagi/config.env` and `.izanagi/state.env` are in English (`branch`, `sensitive_paths`, `slice_size`…), and so are the values the plugin writes (`block`, `warn`, `ask`, `yes`, `no`, `low`, `normal`, `high`).
- The test layers are `unit`, `integration` and `functional`. Their folders are `tests/unit` and `tests/functional`, the Rust functional tests `tests/functional_*.rs` with the `functional` feature, and the npm scripts `test:unit` and `test:functional`.
- The set-up files have English names: `security.yml`, `deploy.yml` and `release-notes.sh`. The lines the scripts read in `docs/agents/harness.md` become `- component:` and `- layer:`, and an undefined value is written `to define`.
- The 0.10.0 migration, run by `/izanagi:upgrade`, renames all of this in an existing project: the configuration keys, `refus.log`, the test folders, the Rust test files, `Cargo.toml`, `package.json`, `pyproject.toml`, the Vitest and Playwright configurations, the three workflow and script files, and the lines the scripts read. It refuses to run while a flow is open: finish or abandon each flow first. Other files that name the old test folders are left to the user, and the verification run after the upgrade finds them.

## [0.9.0] - 2026-11-26

### Added

- The 1.0 exit criterion (`docs/specs/2026-11-26-izanagi-1.0-criterion.md`, decisions 143 to 148): a Rust reference project set up in 0.8.0 or later, which ran with the plugin a milestone, a `task`, a `fix` and a first release whose deliverable runs without the toolchain. Fifteen of the nineteen reception issues are required, four move to 1.x.
- `scripts/attendre-ci.sh` waits for a pull request's checks to appear, then to finish. `/izanagi:jalon`, `/izanagi:task` and `/izanagi:fix` no longer offer the merge before the CI ends: "no checks reported" right after a push no longer passes for a green CI.
- `scripts/historique.sh` counts a flow's commits by type. `/izanagi:retro` reads it in addition to the journal, and suggests a lesson about the harness when more than a quarter of the commits are `chore(izanagi)`.
- A detailed guide in `docs/guide/`: getting started, the flows phase by phase, the tests, the guardrails, the release. The README sticks to the basics, with a diagram of the workflow.

### Changed

- The `game` sheet declares a functional layer: the game binary launched through its inputs outside play (`--version`, a file as an argument), without a window. `init` writes a first `--version` test there. A slice that can only be seen by playing has no acceptance scenario, and the plan says why. A game already set up keeps its layers. To add this one: move its tests that launch the binary into `tests/fonctionnel_<name>.rs`, declared in `Cargo.toml` with the `fonctionnel` feature, add to `docs/agents/harness.md` the line `- couche : <component> | fonctionnelle | tests/fonctionnel_*.rs | …`, then run `/izanagi:upgrade`, which shows the step to add to `check.sh`.

## [0.8.2] - 2026-11-24

### Changed

- At the low risk level, an Important finding raises the level to normal: the Standards and Spec reviewers review the fix, then you test it by hand. Before, it went out without a review or a manual test (decision 142, which replaces decision 39).

### Fixed

- The milestone review takes the normal level at least. A milestone whose slices were all at the low level was reviewed by the Standards reviewer alone, without the Spec reviewer (decision 141).
- `install.sh` refuses a reserved stack (`vault`, `core`, `code`, `multi`) even when the values file has a `composant=` line (#47). Before, `pile=vault` set up `docs/agents/vault.md` with "Le vault `non`".
- The PR template, the repository's and the one set up in a project, named the middle level "moyen" instead of "normal". A project already set up keeps its template: fix the line by hand.

## [0.8.1] - 2026-11-21

### Changed

- `izanagi:grilling` puts `❓` back in front of each question and `➡️` in front of each recommendation, to spot the questions of a long round.

### Fixed

- The 0.7.0 migration finds the integration tests of the members of a Cargo workspace (`crates/<member>/tests/`). Before, it only looked in `tests/` and declared the integration layer "sans objet", which took these tests out of `check.sh --complet`. A project already migrated keeps its "Couches de test" section. If it lacks the line `- couche : <component> | integration | tests | …`, add it by hand.

## [0.8.0] - 2026-11-21

### Added

- `/izanagi:jalon` and `/izanagi:fix` write the version's section in `CHANGELOG.md` at closing, in the language of the `langue_publique` key.
- A set-up project gets `release.yml`, which creates the GitHub release with the changelog notes and the deliverable of the application type, and `deploiement.yml`, which runs the deployment command of a tag by hand.
- The project also gets a PR template, a `dependabot.yml` that follows each component's dependencies, and a Semgrep analysis in CI and every week.
- The verification contract has two more rules (12 and 13), and `/izanagi:upgrade` migrates a project to 0.8.0.

## [0.7.0] - 2026-11-19

### Added

- Three test layers (unit, integration, functional), with one `check.sh` step per layer and the `--complet` option.
- Mutation testing on the diff shows the reviewer the tests that check nothing.
- The `tdd`, `planning` and `review` skills give each test its layer and check it in review.

## [0.6.0] - 2026-11-19

### Added

- `check.sh` looks for secrets with `gitleaks`, and the CI audits the dependencies every week then opens a `securite` issue on failure.
- A hook asks for confirmation before a destructive command or the reading of a secrets file, and `init` writes the `permissions.deny` rules of the secrets files.
- The `reviewer-security` subagent reviews the high-risk changes.
- `/izanagi:retro` draws rules from each flow, and `/izanagi:contribuer` sends a language's rules up to the plugin.

### Changed

- The CI's actions are pinned by SHA.

## [0.5.0] - 2026-11-13

### Added

- A risk level (low, normal, high) sets the review depth of a slice, computed by `risk.sh` on the diff.
- `/izanagi:task` drives a small change and `/izanagi:fix` a fix, with a cause proven by a red test.

## [0.4.1] - 2026-11-13

### Fixed

- The push hook lets through, with a warning, a command of more than 20,000 characters instead of splitting it for several seconds.
- `status` names the framing branch, and `doctor` checks the hooks.

## [0.4.0] - 2026-11-13

### Added

- A milestone's state lives in `.izanagi/state.env` and a versioned journal, read by `/izanagi:status` and `/izanagi:doctor`.
- Three hooks enforce the framework's rules, including the check of the push to the main branch.
- `/izanagi:upgrade` updates a set-up project, and `init` sets up an `AGENTS.md`.

## [0.3.0] - 2026-11-12

### Added

- Nine skills and four subagents of the plugin replace the external skills and drive a milestone from framing to tag.

### Removed

- The external skill prerequisites (Superpowers, Matt Pocock's skills).

## [0.2.0] - 2026-11-09

### Added

- `init` starts a project in an empty folder, after an interview that chooses the stack and the application type.
- Tested templates for Rust, TypeScript and Python, and one sheet per application type.
- The verification contract sets what `check.sh` does, including the verification under WSL from Windows.

## [0.1.1] - 2026-11-07

### Fixed

- Three defects found while migrating a real project. The name of the WSL cache is filtered, the vault's path is quoted and `pose.sh` refuses a branch that contains `"` or `\`.

## [0.1.0] - 2026-11-07

### Added

- `/izanagi:init` sets up `CLAUDE.md`, `docs/agents/`, the `pre-push` hook, and for Rust `check.sh` and the CI.
- `/izanagi:jalon` drives a milestone, with a convergent review of three rounds at most for each slice.
