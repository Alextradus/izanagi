# Changelog

This file follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project follows [semantic versioning](https://semver.org/spec/v2.0.0.html). Each entry names the commands, scripts and keys as they were in that version.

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
