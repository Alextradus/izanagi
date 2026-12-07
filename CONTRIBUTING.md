# Contributing to Izanagi

Izanagi welcomes feedback, fixes and proposals. The plugin and its documentation are written in English.

## Where to write

- **A question, an idea still vague**: the [Discussions](https://github.com/Alextradus/izanagi/discussions).
- **A bug**: an issue with the "Bug" template. Give the plugin version, the command you ran, what you expected and what you saw.
- **Feedback from a flow**: an issue with the "Flow feedback" template. It is what `/izanagi:retro` drafts when a lesson concerns the plugin: a finding, evidence taken from the journal, a lead. The evidence names neither the project, nor its paths, nor its code.
- **A language rule** that the retrospective judged general: `/izanagi:contribute <language>` opens the pull request for you.

## Preparing a clone

You need `gh` logged in, bash 4 or later (Git Bash on Windows, `brew install bash` on macOS) and Claude Code. From a clone, load the plugin in place:

```bash
claude --plugin-dir <clone>
```

`/reload-plugins` picks up a change without restarting the session.

Izanagi's own repository is not an Izanagi project: it has no `.izanagi/config.env`, no `team` key and no slice issues.

## Making a change

Izanagi has no milestones. Each change goes through a branch and a pull request to `main`. `/izanagi:review <number>` reviews the pull request. When you cannot push to its branch, it runs in findings-only mode and reports its findings without a fix.

- **Commits.** The title follows the form `type: sentence`. The types in use are `feat`, `fix`, `docs`, `test`, `refactor` and `chore`.
- **Pull request.** The body follows the four headings of the template: What, Why, Verification, Risk. The Why section links the issue it handles (`Closes #N`).
- **Version and changelog.** Do not bump the version in your pull request, and do not write a line in `CHANGELOG.md`. Both happen when the version ships, in a `chore: X.Y.Z` pull request. The version follows semver in `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json`, with one `vX.Y.Z` tag per version.

## Checking before pushing

```bash
claude plugin validate .
```

```bash
bash tests/install.sh && bash tests/check-contract.sh && bash tests/skills.sh && bash tests/state.sh && bash tests/hooks.sh && bash tests/risk.sh && bash tests/audit.sh && bash tests/cve.sh && bash tests/tools.sh
```

- `tests/skills.sh` checks the plugin's structure: the skills, the seven subagents, the read-only agents' tools and the absence of a reference to a required external skill.
- `tests/state.sh` tests `scripts/state.sh`: `start`, `set`, `restore`, the `owner` key.
- `tests/hooks.sh` tests the four hooks.
- `tests/risk.sh` tests the computation of the risk level.
- `tests/audit.sh` tests `scripts/audit.sh`: the run folders, `check`, `prior`, and the publication of a confirmed finding (with a fake `gh` on the `PATH`). On Windows, it takes about three minutes.
- `tests/cve.sh` tests `scripts/cve.sh`: the sorting of the Dependabot alerts into blocking and watched, the thresholds, the KEV catalogue, `check` and `publish` (with a fake `gh` and a fake `curl` on the `PATH`).
- `tests/install.sh` and `tests/check-contract.sh` test the setup of the templates and the verification contract.
- `tests/tools.sh` tests the migrations, `status.sh`, `doctor.sh`, `refusals.sh`, `mutation.sh`, `history.sh`, `wait-ci.sh`, `slices.sh` (with a fake `gh` on the `PATH`), the 0.11.0 migration and the secret search of `check.sh`. On Windows, it takes more than ten minutes.

The CI (`.github/workflows/tests.yml`) runs `claude plugin validate .` and the nine suites above on each pull request, on Linux and on Windows. A pull request merges with green checks. A case that cannot run (a missing `gitleaks`, `cygpath` or `timeout`, or a check of Windows short names on Linux) prints `skip: <reason>`, and `tests/tools.sh` or `tests/hooks.sh` then ends with `<suite>.sh: <n> skipped`. The other suites have no such case.

Paste what these commands returned into the Verification section of the pull request. If a test is skipped, for example because `gitleaks` is missing on your machine, say so.

## License

By proposing a contribution, you agree that it is distributed under Izanagi's license, the GNU GPL version 3 or later ([LICENSE](LICENSE)).
