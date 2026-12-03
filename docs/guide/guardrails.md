# Guardrails

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

Izanagi enforces its rules in two ways: four Claude Code hooks, which watch what the agent does during the session, and the security set up in the project (local verification and CI), which watches what goes into a pull request.

## Hooks

The plugin installs four hooks. Each one exits without doing anything outside an Izanagi project.

- **When a session starts**, the first one adds the state of the current branch's flow to the context. It also warns when the project's framework lags behind the plugin.
- **Before a `git push`**, the second one refuses a push aimed at the main branch, `git push --all` and `git push --mirror` included. A tag push and a branch deletion go through.
- **Before a Bash command**, the third one asks you to confirm a destructive action: `git reset --hard`, `git clean -f`, `git push --force` without `--force-with-lease`, `git branch -D`, `git checkout .` or `git restore .` on a modified tree, `rm -rf` on the repository's root or outside it. It also asks before a Bash command reads a secrets file (`cat`, `source`, `cp`…): `.env*` except `.env.example`, `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`, `id_ecdsa*`, `credentials*`. The `.env*` pattern also covers `.envrc`.
- **When the implementer stops**, the fourth one runs the project's verification again. A failure sends the implementer back to work, with the end of the output. The hook lets through an implementer that declares itself blocked, and stops blocking after two refusals.

The push and Bash command hooks guard against an action done out of habit: they only see the typed command, and a command built to fool them (variable, alias, `eval`) gets through. They do not watch the network.

The push and verification hooks block by default, and the destructive command hook asks. For a hook to warn instead of blocking, write `hook_push=warn`, `hook_verification=warn` or `hook_destructive=warn` in `.izanagi/config.env`. `hook_destructive=block` refuses instead of asking.

Each refusal, warning or request of a hook is appended to `.izanagi/refusals.log`, which git ignores and `/izanagi:retro` reads.

`init` also writes `permissions.deny` rules into the project's `.claude/settings.json`, which Claude Code enforces itself: its tools neither read nor write the secrets files above. The same file declares the plugin, so that anyone who opens a clone is offered the install. It holds what the team shares: put personal settings in `.claude/settings.local.json`, which `.claude/.gitignore` keeps out of git.

## Project security

- `scripts/check.sh` looks for secrets with `gitleaks` in the branch's commits that are not on the main branch, before checking the components. When `gitleaks` is missing, it prints the install command for the current system (`winget install gitleaks.gitleaks` on Windows, `brew install gitleaks` on macOS, the releases page elsewhere). A false positive is set aside in `.gitleaks.toml`, with its reason.
- The CI's `audit` job audits the dependencies of each component. A high or critical vulnerability fails the pull request (`cargo audit`, `npm audit`). For Python, `pip-audit` does not filter by severity: any known vulnerability fails the pull request.
- `.github/workflows/security.yml` runs the audit and `gitleaks` on the whole history again every Monday. On failure, it opens a `security` issue or comments on the open one.
- The CI's `analysis` job runs Semgrep CE with the registry's rules (`p/default`). It prints every finding, and a finding of severity ERROR fails the pull request. A false positive is set aside with a `# nosemgrep: <rule>` comment on its line, with the reason just above. `security.yml` also runs this analysis again every Monday.
- The CI's actions are pinned by SHA. Every Monday, `.github/dependabot.yml` proposes their updates and those of each component's dependencies (`cargo`, `npm`, `uv`). The minor and patch updates of a component are grouped into one pull request, and each major one has its own. The CI checks them like the other pull requests, and you merge them. A major update that breaks the verification goes through `/izanagi:task`, on Dependabot's pull request.
- At the high risk level, a third reviewer, `reviewer-security`, looks in the diff for the vulnerabilities that the application type's sheet lists.
