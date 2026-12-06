# Verification contract

Read by `init` when it sets up or fills `scripts/check.sh` and the CI. The plugin's `check-contract.sh <project>` script checks this contract on a set-up project. A missing `docs/agents/harness.md` is a gap (rule 8). The script has nothing to check when `harness.md` exists and declares no component.

The step labels, messages and markers quoted below (`-- <name>: unit`, `# TO WRITE`, `contract: …`) are the ones the templates and scripts print. They stay in English whatever the project's `language`: the check reads them.

## What `scripts/check.sh` does

- **Arguments.** Without an argument, it checks every target system reachable from the machine. With `--host`, it checks the current system only (the pre-push hook's mode). A current system outside the targets is skipped with the message `<system>: not a target, skipped`. On Windows, `--host` then checks the WSL copy if `linux` is a target. With `--full`, it adds to the unit and integration layers the components' functional layers, then the project's functional entry. The `--host` and `--full` options combine. With `--clean`, it empties the project's WSL cache. Any other argument makes the script exit with code 2, without running anything.
- **No input.** The script asks no question and waits for no input.
- **Order of the steps.** For each component: install from the lock file, format in check mode (without rewriting), lint, then one step per declared test layer: `unit`, `integration`, and `functional` only with `--full`. The project's functional entry, if it exists, runs after all components, and runs `npm ci` at the root before its command when the root has a `package-lock.json`. The script stops at the first failure.
- **Exit code.** 0 if everything passes, another code otherwise.
- **Lock file.** Dependencies are installed from the lock file: `npm ci`, `uv sync --locked`, `cargo ... --locked`. A Python tool of the checks (gdtoolkit, Semgrep, pip-audit) is installed with `--require-hashes` from its file in `tools/python/`, where each package carries its hash.

## Secrets and dependencies

`check.sh` looks for secrets before checking the components, with the template's `verify_secrets` function. It runs `gitleaks git --redact` on the branch's commits that are not on the main branch, with the project's `.gitleaks.toml` configuration. It takes the range `<branch>..HEAD`, otherwise `origin/<branch>..HEAD`, otherwise the whole history. It depends on no stack: a stack without a template keeps it as is. Outside a git repository, as in the WSL copy, it says it skips the step. Without `gitleaks`, it fails and points to `/izanagi:doctor`.

The dependency audit runs in the CI, not in `check.sh`: it needs the network, and a vulnerability published later would otherwise block the push of an unrelated change. The `audit` job of `ci.yml` runs it on each PR, and `security.yml` runs it again every week with `gitleaks` on the whole history. When no component has a dependency audit (a project with Godot components only), neither file has an `audit` job. A high or critical vulnerability makes the job fail (`cargo audit` with `severity_threshold`, `npm audit --audit-level=high`). `pip-audit` does not filter by severity: for Python, any known vulnerability makes the job fail. The CI actions are pinned by SHA, `setup-uv` installs a fixed version of uv, and the Python tools of the CI install from `tools/python/` with `--require-hashes`. `.github/dependabot.yml` proposes the updates of both.

## WSL

On Windows, when `linux` is a target system, `check.sh` copies the working tree into WSL, in `~/.cache/<project_folder>-wsl`, then runs `check.sh --host` there. The copy takes the tracked files and the untracked files that are not ignored. It removes the files that disappeared since the previous copy. `node_modules`, `.venv` and `target` stay in the cache from one verification to the next. This rule applies to every stack.

## CI

The `.github/workflows/ci.yml` file runs `bash scripts/check.sh --host --full` in an `os: [...]` matrix with one job per target system: `ubuntu-latest` for `linux`, `windows-latest` for `windows`, `macos-latest` for `macos`. It copies no verification command. Each stack only adds its install steps (Rust toolchain, `setup-node`, `setup-uv`). For TypeScript, `setup-node` does not enable the npm cache, because it fails when the lock file is not at the root.

With `browser=yes`, the `check` job installs the Playwright browsers on `ubuntu-latest` only, in the folder of each TypeScript component that has a functional layer, and at the root when the command of the project's functional entry uses Playwright. It passes `IZANAGI_BROWSER=no` to the other systems. The functional steps of these components and of the project entry print `-- <name>: functional: no browser on this system, skipped` and return 0.

The `coverage` job runs on `ubuntu-latest` and runs `IZANAGI_COVERAGE=1 bash scripts/check.sh --host --full`. With this variable, the test steps measure coverage (`cargo llvm-cov`, Vitest with `--coverage`, `pytest-cov`), and `check.sh` writes at the end the summary of each component, also into `$GITHUB_STEP_SUMMARY`. The job has `continue-on-error: true`. It has no threshold and never makes the PR fail. A stack without a template has no measurement, and its summary says so.

## Shape of a component section

Each component has a section in `check.sh`, taken from its stack's fragment, and a separate `verify_<id>_functional` function if the functional layer is declared. Here are Rust's, with the unit, integration and functional layers:

```bash
# --- component <name> (<stack>) ---
verify_<id>() {
  (
    cd "<path>"
    echo "-- <name>: format"
    cargo fmt --all --check
    echo "-- <name>: clippy"
    cargo clippy --workspace --all-targets --locked -q -- -D warnings
    echo "-- <name>: unit"
    <commands of the unit layer>
    echo "-- <name>: integration"
    <commands of the integration layer>
  )
}

verify_<id>_functional() {
  (
    cd "<path>"
    echo "-- <name>: functional"
    <commands of the functional layer>
  )
}
```

The test steps come from the stack's `test-<layer>.sh` fragments, placed where `{{steps}}` stands. Only the `unit` and `integration` layers enter the section. The `verify_<id>_functional` and `verify_project_functional` functions only run with `--full`.

The check looks for the marker `# --- component <name> (`. The `( ... )` subshell isolates the `cd`. Each step announces `-- <name>: <step>`, with the layer names `unit`, `integration` and `functional`. The TypeScript and Python sections add an `install` step before the format.

## Rules of the check

`check-contract.sh` applies these thirteen rules and prints `contract: <file>: <broken rule>` per gap.

1. `scripts/check.sh` exists, is executable and passes `bash -n`.
2. `check.sh --unknown` exits with code 2 without running anything. This rule only runs if `check.sh` has a `--host` case. It runs under `timeout`, with a 20 s delay (variable `IZANAGI_CONTRACT_TIMEOUT`).
3. `check.sh` handles `--host` and `--clean`.
4. No `TO WRITE` remains in `check.sh`, `ci.yml`, `security.yml` or `dev.sh`.
5. Each component of `harness.md` has its section `# --- component <name> (`.
6. No install without a lock file: no `npm install`, no `pip install` without `--require-hashes`, no `uv sync` without `--locked`, no `cargo build`, `test` or `clippy` without `--locked`. A `pip install --require-hashes -r <file>` (or `uv pip install`) reads a file where each package carries its hash, which stands in for a lock file.
7. The CI's `check` job runs `bash scripts/check.sh --host --full`, on a line of its own (after `run:` or in a `run: |` block), and its `os: [...]` line matches the systems of `harness.md`.
8. `docs/agents/harness.md` exists.
9. `check.sh` runs the secret search (`gitleaks git`).
10. Each line `- layer: <component> | <layer> | …` of `harness.md` has its step `-- <component>: <layer>` in `check.sh`, and the `project` line calls for `-- project: functional`. A `harness.md` that has components and no `- layer:` line is a gap.
11. `check.sh` handles `--full`.
12. A project with components has `.github/workflows/release.yml`, because each tag gives a release. If the `- **Deployment**:` line of `harness.md` carries a command (`to define.` is not one), `.github/workflows/deploy.yml` exists too. In these two files, each `uses:` line names a 40-character SHA (local actions `./…` do not need one, a `docker://` image is pinned by `@sha256:`), and each job declares its `permissions:`.
13. `ci.yml` has an `analysis` job that runs `semgrep scan`.

## Filling a `# TO WRITE` section

A stack without a template gets an empty section, marked `# TO WRITE: <component> (<stack>), format, lint`, one step per declared layer marked `# TO WRITE: <component> (<stack>), <layer> layer`, a CI step marked `# TO WRITE: install of <stack>`, and an audit step marked `# TO WRITE: dependency audit of <component> (<stack>)` in `ci.yml` and `security.yml`. For each:

1. Look in the stack's official documentation for the format commands (in check mode, without rewriting), lint and test commands. Also look for the install command from the lock file and the option that enforces it (`--locked`, `--frozen`, `ci`).
2. If the stack has no official formatter or linter, take the tool its community holds as standard and tell the user.
3. Replace the `# TO WRITE` lines of `check.sh` with the steps, in the order install, format, lint, tests, with an `echo "-- <name>: <step>"` before each. Keep the subshell and the `cd`.
4. Replace the one in `ci.yml` with the official action that installs the toolchain, pinned by the SHA of its tag, with the tag as a comment (`uses: <action>@<SHA> # v1.2.3`). Read the SHA with `gh api repos/<owner>/<action>/commits/<tag> --jq .sha`.
5. Replace the two audit lines with the stack's official audit tool, run in the component's folder (`working-directory`). It fails on a high or critical vulnerability and reports the others, if the tool can filter by severity. Otherwise, it fails on any known vulnerability, and tell the user.
6. Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-contract.sh" <project root>`, then `bash scripts/check.sh --host`. Fix until both pass.
