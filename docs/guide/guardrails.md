# Guardrails

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

Izanagi enforces its rules in two ways: four Claude Code hooks, which watch what the agent does during the session, and the security set up in the project (local verification and CI), which watches what goes into a pull request.

## Hooks

The plugin installs four hooks. Each one exits without doing anything outside an Izanagi project.

- **When a session starts**, the first one adds the state of the current branch's flow to the context. It also warns when the project's framework lags behind the plugin.
- **Before a `git push`**, the second one refuses a push aimed at the main branch, `git push --all` and `git push --mirror` included. A tag push and a branch deletion go through. So does the first push of the main branch to a remote that does not have it yet (no remote-tracking branch `origin/<main branch>`, and `git ls-remote` finds no such branch on the remote), with a message: a repository created during a milestone needs it before its first pull request. The remote must be named, not given as a URL.
- **Before a Bash command**, the third one asks you to confirm a destructive action: `git reset --hard`, `git clean -f`, `git push --force` without `--force-with-lease`, `git branch -D`, `git checkout .` or `git restore .` on a modified tree, `rm -rf` on the repository's root or outside it. A folder under the system temporary folder (`/tmp`, `/var/tmp`, `$TMPDIR`), or under a variable the same command sets from `mktemp` (`T=$(mktemp -d); … rm -rf "$T"`), is removed without a question (unless the temporary folder holds the repository): the temporary folder itself, `..` and any other variable still ask. It also asks before a Bash command reads a secrets file (`cat`, `source`, `cp`…): `.env*` except `.env.example`, `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`, `id_ecdsa*`, `credentials*`. The `.env*` pattern also covers `.envrc`.
- **When the implementer stops**, the fourth one runs the project's verification again. A failure sends the implementer back to work, with the end of the output. The hook lets through an implementer that declares itself blocked, and stops blocking after two refusals.

The push and Bash command hooks guard against an action done out of habit: they only see the typed command, and a command built to fool them (variable, alias, `eval`) gets through. They do not watch the network.

The push and verification hooks block by default, and the destructive command hook asks. For a hook to warn instead of blocking, write `hook_push=warn`, `hook_verification=warn` or `hook_destructive=warn` in `.izanagi/config.env`. `hook_destructive=block` refuses instead of asking.

Each refusal, warning or request of a hook is appended to `.izanagi/refusals.log`, which git ignores and `/izanagi:retro` reads.

`init` also writes `permissions.deny` rules into the project's `.claude/settings.json`, which Claude Code enforces itself: its tools neither read nor write the secrets files above. The same file declares the plugin, so that anyone who opens a clone is offered the install. It holds what the team shares: put personal settings in `.claude/settings.local.json`, which `.claude/.gitignore` keeps out of git.

## Project security

- `scripts/check.sh` looks for secrets with `gitleaks` in the branch's commits that are not on the main branch, before checking the components. When `gitleaks` is missing, it prints the install command for the current system (`winget install gitleaks.gitleaks` on Windows, `brew install gitleaks` on macOS, the releases page elsewhere). A false positive is set aside in `.gitleaks.toml`, with its reason.
- The CI's `audit` job audits the dependencies of each component. A high or critical vulnerability fails the pull request (`cargo audit`, `npm audit`). For Python, `pip-audit` does not filter by severity: any known vulnerability fails the pull request. When no component has a dependency audit (a project with Godot components only), `ci.yml` and `security.yml` have no `audit` job, and a comment says why.
- `.github/workflows/security.yml` runs the audit and `gitleaks` on the whole history again every Monday. On failure, it opens a `security` issue or comments on the open one.
- The CI's `analysis` job runs Semgrep CE with the rules of the `semgrep/semgrep-rules` repository for the project's languages, taken at a fixed commit whose archive is checked against its SHA-256. Semgrep and its dependencies install from `tools/python/semgrep.txt`, where each package carries its hash, and `setup-uv` pins the version of uv. The CI runs gdtoolkit and pip-audit the same way, from their own file in `tools/python/`, and Dependabot proposes the updates of these files. It prints every finding, and a finding of severity ERROR fails the pull request. A false positive is set aside with a `# nosemgrep: <rule>` comment on its line, with the reason just above. `security.yml` also runs this analysis again every Monday.
- The CI's actions are pinned by SHA. Every Monday, `.github/dependabot.yml` proposes their updates and those of each component's dependencies (`cargo`, `npm`, `uv`). The minor and patch updates of a component are grouped into one pull request, and each major one has its own. The CI checks them like the other pull requests, and you merge them. A major update that breaks the verification goes through `/izanagi:task`, on Dependabot's pull request.
- At the high risk level, a third reviewer, `reviewer-security`, looks in the diff for the vulnerabilities that the application type's sheet and the project's security domains list, and a `security-verifier` tries to refute each of its Important findings (see [the convergent review](flows.md#the-convergent-review)).
- The **security domains** are the `**Security domains**` line of `docs/agents/harness.md`: the files of the plugin's `references/security/domains/` that apply to the project (`supply-chain`, `llm-agents`, `auth-sessions`, `data-isolation`, `resource-exhaustion`, `cloud-deployment`, `native-memory`). `init` proposes them from the type and from what the repository contains, and `doctor` reports an unknown name.
- `/izanagi:audit` audits the whole project, or the changes since a reference, by reading its source (see [the audit](flows.md#the-audit-izanagiaudit)).

## CVE alerts

The flows read the open Dependabot alerts of the repository through `scripts/cve.sh`, and sort them with two thresholds of `.izanagi/config.env`: `cve_score` (8.0 by default) and `cve_epss` (0.10 by default).

- An alert is **blocking** when its CVSS score reaches `cve_score` and an exploitation is known: the CVSS vector says the vulnerability is exploited, the CVE is in the CISA catalogue of known exploited vulnerabilities (KEV), or its EPSS reaches `cve_epss`. The score is the CVSS 4 one when GitHub gives it, the CVSS 3 one otherwise.
- An alert is **watched** when its score reaches `cve_score`, it can be reached from the network without a privilege, and no exploitation is known.
- Other alerts do not count.

`milestone`, `task` and `fix` list these alerts at their start and propose to publish each one: a draft security advisory on a public repository, an issue labelled `security` (and `blocking` for a blocking alert) on a private one. An alert is published once.

The **gate** runs at the closing of a milestone and before the tag of a fix. A blocking alert stops the flow until one of two ways out:

- a fix through `/izanagi:fix` or `/izanagi:task` that moves the dependency to a patched version, at the high risk level;
- the dismissal of the alert on GitHub, when no fix exists and you accept the risk (`tolerable_risk`) or the project never calls the vulnerable code (`not_used`), with a comment in your words. The flow runs the dismissal only with your agreement, and it stays visible on GitHub with its author and its comment.

When the alerts cannot be read (alerts disabled, a token without the `security_events` scope, `gh` failing), the gate stops and gives the reason. It goes on only if you say so, and the journal keeps the line `CVE gate: skipped, <your reason>`. `/izanagi:doctor` checks the thresholds and whether the alerts can be read, and gives the command that enables them. `/izanagi:status` prints the count of blocking and watched alerts. The KEV catalogue is kept for a day in `.izanagi/cache/`, which git ignores.
