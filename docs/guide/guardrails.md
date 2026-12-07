# Guardrails

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

Izanagi enforces its rules at two levels. Four Claude Code hooks watch what the agent does during the session, and `/izanagi:doctor` [checks the configuration](#agent-configuration) that sets what the agent may do. The security set up in the project (the local verification, the CI, a weekly workflow and Dependabot) watches what goes into a pull request and what the project depends on. The flows add a third check on top: they read the open Dependabot alerts and stop the closing of a milestone, and the tag of a fix, on a blocking one.

```mermaid
flowchart LR
    subgraph S["During the session"]
        H1["session start<br/>flow state in context"]
        H2["before a Bash command<br/>push guard, destructive guard"]
        H3["implementer stops<br/>verification again"]
    end
    subgraph P["In the project"]
        C["scripts/check.sh<br/>and .githooks/pre-push"]
        CI["ci.yml on each PR<br/>check, audit, analysis"]
        W["security.yml<br/>every Monday"]
        D["Dependabot<br/>updates and alerts"]
    end
    G["CVE gate<br/>closing of a milestone,<br/>tag of a fix"]
    H2 -->|"push allowed"| C --> CI
    D -->|"open alerts"| G
```

## Hooks

### How the hooks run

The plugin declares its hooks in [`hooks/hooks.json`](../../hooks/hooks.json). Claude Code runs each one as a bash script and passes it the event as JSON on standard input. Every script first moves into the `cwd` folder of that input, then looks for the root of the git repository. It does nothing and exits with 0 when that root has no `.izanagi/config.env`: outside an Izanagi project, the hooks are silent.

| Hook | Event | Script | Setting in `.izanagi/config.env` | Default |
|---|---|---|---|---|
| Flow state | `SessionStart` | `session-start.sh` | none | informs, never blocks |
| Push guard | `PreToolUse` on `Bash`, filtered on `Bash(git *)` | `guard-push.sh` | `hook_push` | `block` |
| Destructive command guard | `PreToolUse` on `Bash` | `guard-destructive.sh` | `hook_destructive` | `ask` |
| Implementer verification | `SubagentStop` of `izanagi:implementer`, 900 s timeout | `verify-implementer.sh` | `hook_verification`, `verification` | `block` |

`hook_push` and `hook_verification` take `block` or `warn`. `hook_destructive` takes `ask`, `block` or `warn`. With `warn`, the hook lets the action through and shows a message to you. `/izanagi:doctor` reports a hook setting that does not block or ask.

### Flow state at session start

`session-start.sh` writes one line on standard output, and Claude Code adds it to the context of the session:

1. It reads `.izanagi/state.env` on the current branch. With a flow in progress, the line gives the flow, its name, its phase, and when they are set the slice, the review round and the risk level, then the command that resumes it (`Resume with /izanagi:milestone.`). A fix opened from a milestone says `Resume with /izanagi:fix.`.
2. Without a flow on the branch, the line is `Izanagi: no flow in progress on this branch.`.
3. It compares the `izanagi_version` key of `config.env` with the plugin's version. When the project lags behind, it adds a line that asks you to run `/izanagi:upgrade`.

In a repository without `config.env` but with `docs/agents/jalon.md`, the hook says the framework dates from before 0.4 and points to `/izanagi:upgrade`. It never blocks and always exits with 0.

### Push guard

`guard-push.sh` refuses a `git push` aimed at the main branch, the `branch` key of `config.env`. Its decision goes through these steps:

1. It reads the command from the JSON input. A command without `git` and `push` in it goes through at once. A command longer than 20,000 characters goes through too, with the message `push not checked`: the split below takes about two seconds for 20 KB under Git Bash.
2. It splits the command into simple commands, at `;`, `&`, `|`, parentheses, backticks and newlines outside quotes. A `;` inside a quoted commit message cuts nothing.
3. In each simple command, it skips git's own options (`-C <folder>`, `-c <key=value>`…) and looks for the `push` subcommand.
4. It reads the words after `push`:
   - `--delete` or `-d` deletes a branch: the push goes through.
   - `--all`, `--mirror` or `--branches` push every branch, the main one with them: the push is aimed.
   - `--tags` without a reference pushes tags only: the push goes through.
   - Without a reference, git pushes the current branch: the push is aimed when the current branch is the main one.
   - With references, each destination is read after the `:`, without a leading `+` or `refs/heads/`. `HEAD` stands for the current branch, and a `refs/tags/…` destination is skipped. The push is aimed when a destination is the main branch.
5. One case of an aimed push goes through: the first push of the main branch to a remote that does not have it yet. The remote must be named (`origin`), not given as a URL. It counts as "not having it" when there is no remote-tracking branch `<remote>/<main branch>` and `git ls-remote` finds no such branch on the remote. A network error counts as "has it". The hook lets this push through with a message, because a repository created during a milestone needs its main branch before its first pull request.
6. An aimed push is written to `refusals.log`. With `hook_push=block`, the hook exits with 2 and tells the agent to go through a pull request. With `warn`, it lets the push through with a message.

```mermaid
flowchart TD
    A["Bash command"] --> B{"contains git and push?"}
    B -->|no| OK["goes through"]
    B -->|yes| L{"over 20,000 characters?"}
    L -->|yes| OKM["goes through,<br/>'push not checked'"]
    L -->|no| S["split into simple commands"]
    S --> P{"a git push aimed<br/>at the main branch?"}
    P -->|no| OK
    P -->|"yes, first push to a<br/>remote without it"| OKF["goes through,<br/>with a message"]
    P -->|yes| R["line in refusals.log"]
    R --> M{"hook_push"}
    M -->|block| X["refused, exit 2:<br/>go through a PR"]
    M -->|warn| W["goes through,<br/>with a message"]
```

### Destructive command guard

`guard-destructive.sh` reads every Bash command the agent runs. It aims at two kinds of commands.

The destructive actions:

| Command | Aimed when |
|---|---|
| `git reset` | with `--hard` |
| `git clean` | with `-f` or `--force` |
| `git push` | with `--force`, `-f` or a `+` reference, and without `--force-with-lease` |
| `git branch` | with `-D`, or `--delete` with `--force` |
| `git checkout .`, `git restore .` | the targeted repository has modified tracked files, or the hook cannot tell which repository |
| `rm` | recursive and forced (`-rf`, `-r -f`, `--recursive --force`), with a target that is the repository's root, is outside the repository, or does not resolve |

The reading of a secrets file: `cat`, `less`, `more`, `head`, `tail`, `grep`, `source`, `.`, `cp`, `mv`, `base64`, `xxd` or `strings` on a file named `.env*` (`.envrc` included, `.env.example` excluded), `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`, `id_ecdsa*` or `credentials*`.

To decide on an `rm -rf` target, the hook resolves the path without reading the disk:

1. It follows the command's own `cd` and `pushd`, in order. After `cd -`, `popd` or a `cd` to a variable, the current folder is unknown, and a relative target then counts as outside the repository.
2. It skips the prefixes that do not change the command (`sudo`, `env`, `command`, `time`, `nohup`, `exec`, and `FOO=1` assignments).
3. A target under a system temporary folder (`/tmp`, `/var/tmp`, `/private/tmp`, `$TMPDIR`) is removed without a question. So is a target under a variable that the same command sets from `mktemp` (`T=$(mktemp -d); … rm -rf "$T"`). The temporary folder itself, a path with `..` and any other variable still count as outside. When the repository itself lives in a temporary folder, that folder no longer counts as temporary.
4. A last segment with a wildcard counts as its folder: `rm -rf *` aims at the current folder.
5. `rm -rf` with no visible target (a target computed by a substitution) is aimed.

What the hook does with an aimed command depends on `hook_destructive`:

- `ask` (default): Claude Code asks you to confirm, and shows the reason (`Izanagi: git reset --hard. Confirm that this command is intended.`). In non-interactive mode (`claude -p`), nobody answers, so the call is refused and the agent reads the reason.
- `block`: the hook refuses with exit code 2.
- `warn`: the command runs, with a message to you.

In each case the hook first writes a line to `refusals.log`.

### Verification when the implementer stops

`verify-implementer.sh` runs each time the `izanagi:implementer` subagent stops. The implementer is the subagent that writes a task's code; this hook keeps it from returning a report on a red verification.

1. It reads the `verification` key of `config.env` (`scripts/check.sh` by default). Without it, the hook lets the implementer stop.
2. It looks for `Status: blocked` or `Status: question` in the implementer's last message, and in the last three lines of its transcript. An implementer that declares itself blocked, or that asks a question, stops without a verification.
3. It runs the verification from the project's root.
4. Green: the implementer stops.
5. Red, with `hook_verification=warn`: the implementer stops, and you get a message.
6. Red, with `block`: the hook exits with 2. Claude Code passes its error output back to the implementer as its next instruction: the command that failed, the last 40 lines of its output, and the request to fix it or to return a blocked report.
7. The hook counts its refusals per subagent in a file of the temporary folder (`izanagi-verify-<agent id>`). After two refusals, the third red verification lets the implementer stop, with a message to you. A green verification resets the count.

```mermaid
sequenceDiagram
    participant I as izanagi:implementer
    participant H as verify-implementer.sh
    participant V as scripts/check.sh
    I->>H: stops with its report
    alt Status: blocked or question
        H-->>I: stops, no verification
    else otherwise
        H->>V: runs the verification
        alt green
            H-->>I: stops
        else red, under two refusals
            H-->>I: exit 2, end of the output: fix it
            I->>I: goes back to work
        else red, after two refusals
            H-->>I: stops, message to you
        end
    end
```

### What the hooks do not see

The push guard and the destructive command guard protect against an action done out of habit. They read the typed command as text: they expand no variable, no alias and no `eval`, and they do not open a script the command runs. A command built to fool them gets through. They do not watch the network: `curl` and `wget` are not aimed at. The protection of the main branch on GitHub, which you set in the repository's settings, is the barrier the hooks are not.

### The refusal log

Each refusal, warning or request of a hook appends one line to `.izanagi/refusals.log`:

```text
<UTC date>|<branch>|<hook>|<pattern>
2026-12-05T14:02:11Z|task/login-form|destructive|git reset --hard
```

`<hook>` is `push`, `destructive` or `verification`. A `|` or a newline in the branch or the pattern becomes a space. Git ignores the file (`.izanagi/.gitignore`), so it stays on your machine. A failed write never changes a hook's decision.

The flows read it through `scripts/refusals.sh <branch>`, which prints the lines of one branch:

- At the closing of a `task` or a `fix`, a line for the branch makes the flow ask whether there is a lesson to keep, as a second review round does.
- `/izanagi:retro` takes each line as a cost of the flow, and can turn a repeated refusal into a project rule. Once you have decided on its proposals, it clears the branch's lines with `refusals.sh <branch> --clear`.

### Permissions written by `init`

`init` writes `permissions.deny` rules into the project's `.claude/settings.json`. Claude Code enforces them itself: its `Read` and `Edit` tools refuse the secrets files listed above, `.env.example` excepted. The same file declares the plugin's marketplace and enables the plugin, so that anyone who opens a clone is offered the install. It holds what the team shares: put personal settings in `.claude/settings.local.json`, which `.claude/.gitignore` keeps out of git.

## Agent configuration

`/izanagi:doctor` reads the configuration that sets what the agent may do, in any git repository, with or without the Izanagi framework. `doctor.sh` writes no file. The skill changes a project file only with your agreement, and never edits your user files.

### What it reads

| Scope | Files | Reported as |
|---|---|---|
| Project | `.claude/settings.json`, `.claude/settings.local.json`, `.mcp.json` | `gap` |
| User | `~/.claude/settings.json`, and the `mcpServers` of `~/.claude.json` | `warn` |

A `gap` is a finding in a file the project controls, and it makes `doctor.sh` exit with 1. A `warn` is a finding in your own files, which `doctor` reports after the gaps. A `warn` is not a gap and never changes the exit code. It comes with a fix that you apply yourself, because `doctor` never edits your user files. A file that is missing gives no line. A file that is not valid JSON gives one line saying so.

### What counts as a finding

- **`permissions.allow`**: `Bash`, `Bash(*)` or `Bash(:*)`, which allow every command. `Edit` or `Write` without a pattern, or with a pattern that leaves the project: one that starts with `//` (absolute from the filesystem root), with `~` or `~/` (the home folder), or with a drive letter.
- **`permissions.defaultMode`** set to `bypassPermissions`, which skips every permission prompt.
- **Hooks**: a `command` that downloads a script and pipes it into a shell (`curl … | bash`, `wget … | sh`), or a PowerShell download run with `iex` or `Invoke-Expression`.
- **A package started without an exact version**, in a hook or an MCP server: `npx`, `bunx`, `uvx`, `pnpm dlx` or `pipx run` with a package that has no `@1.2.3` or `==1.2.3`. A local path is not a package.
- **An MCP server with a `url` that starts with `http://`**, unless its host is `localhost`, `127.0.0.1` or `[::1]`.
- **A token in a tracked file**: a value under an `env` key of a project file that git tracks and that starts with `sk-ant-`, `ghp_`, `gho_`, `github_pat_`, `glpat-`, `xoxb-`, `xoxp-`, `AKIA` or `AIza`. A file that git does not track, such as `.claude/settings.local.json`, is not checked for tokens.

Each line names the file and the key path, and says what to change. In a user file, the same line is a `warn`.

### Tokens are masked

`doctor` never prints a token. A value that holds one of the prefixes above is printed as `a value starting with <prefix>`, in every line. The word after an option that `doctor` does not know is printed as `an argument`, because it can be the option's value. For a token in a tracked file, the line gives the prefix and says to move the token out of the file and revoke it. Revoking matters because git history keeps the old value. For an MCP `url`, the line gives the scheme and the host only: the user part, the path and the query can hold a token.

```text
gap     agent project .mcp.json: mcpServers.search runs example-mcp without a pinned version: pin an exact version
gap     agent project .claude/settings.json: permissions.defaultMode bypassPermissions skips every permission prompt: set defaultMode to default
warn    agent user ~/.claude/settings.json: permissions.allow[2] Bash(*) allows every command: remove the rule or allow commands one by one
ok      agent project .claude/settings.local.json
```

## Project security

`init` sets up the security checks of a project with the rest of its framework. They run at four moments.

```mermaid
flowchart LR
    A["scripts/check.sh<br/>(local, pre-push hook)"] -->|"secrets of the branch"| B["ci.yml on each PR"]
    B --> B1["check: check.sh --full"]
    B --> B2["audit: dependency audit"]
    B --> B3["analysis: Semgrep"]
    W["security.yml<br/>every Monday"] --> W1["secrets, whole history"]
    W --> W2["audit"]
    W --> W3["analysis"]
    W1 & W2 & W3 -. "on failure" .-> I["issue labelled security"]
    D["Dependabot<br/>every Monday"] --> PR["update PRs,<br/>checked by the CI"]
```

### Secrets before the push

`scripts/check.sh` looks for secrets before it checks the components. It runs `gitleaks git --redact` on the commits of the branch that are not on the main branch (`<main>..HEAD`, or `origin/<main>..HEAD` when the local main branch is missing, or the whole history when neither exists). `--redact` keeps the secret's value out of the output. A false positive is set aside in `.gitleaks.toml`, with its reason. When `gitleaks` is missing, the step fails and prints the install command for the current system (`winget install gitleaks.gitleaks` on Windows, `brew install gitleaks` on macOS, the releases page elsewhere).

The project's `.githooks/pre-push` runs `check.sh --host` before each push that sends code. Enable it once per clone with `git config core.hooksPath .githooks`; `doctor` reports a clone where it is not enabled.

### The CI on each pull request

`.github/workflows/ci.yml` runs on each pull request and on each push to the main branch, with a read-only token. Every action is pinned by SHA, with its tag in a comment.

- **`check`** runs `check.sh --host --full` on each target system, the secret search included (the checkout takes the whole history for it).
- **`audit`** audits the dependencies of each component, in its folder: `cargo audit` and `npm audit` fail on a high or critical vulnerability. `pip-audit` does not filter by severity, so any known vulnerability of a Python component fails the pull request. `pip-audit` installs from `tools/python/` with hashes, like Semgrep below. When no component has a dependency audit (a project with Godot components only), `ci.yml` and `security.yml` have no `audit` job, and a comment says why.
- **`analysis`** runs Semgrep CE with the rules of the `semgrep/semgrep-rules` repository for the project's languages. Nothing is resolved at run time:
  - Semgrep and each of its dependencies install from `tools/python/semgrep.txt`, where each package carries its hash (`--require-hashes`).
  - `setup-uv` pins the version of uv.
  - The rules come from a fixed commit of `semgrep-rules`, whose archive is checked against its SHA-256 before use. Dependabot does not follow this commit: to update the rules, change `RULES_COMMIT` and `RULES_SHA256` together.

  A first step prints every finding and never fails. A second step fails the pull request on a finding of severity ERROR. A false positive is set aside with a `# nosemgrep: <rule>` comment on its line, and the reason in a comment just above.

### The weekly check

`.github/workflows/security.yml` runs every Monday at 06:00 UTC, and on demand. Its jobs run independently: `gitleaks` on the whole history, the dependency audit (when the project has one) and the Semgrep analysis. When one of them fails, a last job opens an issue labelled `security` (`Security: weekly check failing`), or comments on the open one, with a link to the run. That last job is the only one allowed to write issues, and it runs no third-party tool.

The weekly run catches what a pull request cannot: a vulnerability published after the merge, and a secret in an older commit.

### Dependabot updates

`.github/dependabot.yml` proposes every week:

- the updates of the actions pinned by SHA in `.github/workflows/`;
- the updates of the hashed Python tools in `tools/python/` (Semgrep, and gdtoolkit or pip-audit for their stacks);
- the updates of each component's dependencies (`cargo`, `npm`, `uv`). The minor and patch updates of a component are grouped into one pull request, and each major update has its own.

The CI checks these pull requests like any other, and you merge them. A major update that breaks the verification goes through `/izanagi:task`, on Dependabot's pull request.

### The security review

At the high risk level, the convergent review adds a third reviewer, `reviewer-security`. It reads the diff against the vulnerability classes of the application type's sheet (`references/types/<type>.md`, its "Security" section) and of the project's security domains. A fresh `security-verifier` then tries to refute each of its Important findings from the source, and only a finding that survives counts. [The convergent review](flows.md#the-convergent-review) and [the risk levels](flows.md#risk-levels) describe when this happens.

### Security domains

A security domain is a family of vulnerability classes that applies to some projects only. The project's domains are the `**Security domains**` line of `docs/agents/harness.md` (also kept in the `security_domains` key of `config.env`). A `harness.md` without the line counts as `supply-chain` only. `reviewer-security` and `/izanagi:audit` read the file of each domain in [`references/security/domains/`](../../references/security/domains/).

| Domain | It applies when the project |
|---|---|
| `supply-chain` | always: it has dependencies, and its CI builds and publishes it |
| `llm-agents` | builds prompts, calls a model, runs an agent with tools, serves or uses an MCP server (a Claude Code plugin is one) |
| `auth-sessions` | signs users in, issues or checks sessions, tokens or API keys, or delegates sign-in to OAuth, OIDC or SAML |
| `data-isolation` | keeps the data of several users or tenants in shared stores, caches or files |
| `resource-exhaustion` | lets untrusted input spend a shared resource: CPU, memory, disk, connections, or a paid quota |
| `cloud-deployment` | holds infrastructure as code, container images, Kubernetes manifests or IAM policies |
| `native-memory` | has C or C++ code, Rust `unsafe` blocks, FFI bindings or hand-written binary parsers |

`init` proposes the list: the domains of the type sheet's `Domains:` line, `supply-chain` always, `llm-agents` when a manifest depends on a model SDK or the repository is a plugin or an MCP server, `cloud-deployment` when it has a `Dockerfile`, Terraform files or Kubernetes manifests, and `native-memory` when Rust code has `unsafe` or a component is C or C++. You confirm or change it. `doctor` reports a name that matches no domain file, and `/izanagi:upgrade` proposes the line when it is missing.

### The audit

`/izanagi:audit` reads the source of the whole project, or of the files changed since a reference, and looks for vulnerabilities with one `security-hunter` per unit of a registry and one `security-verifier` per candidate. It never runs or changes the project's code, and it publishes a confirmed finding only with your agreement. The milestone proposes it before its pull request, and you can run it at any time. [The audit](flows.md#the-audit-izanagiaudit) describes its steps.

## CVE alerts

The flows read the open Dependabot alerts of the repository through [`scripts/cve.sh`](../../scripts/cve.sh), and sort them with two thresholds of `.izanagi/config.env`: `cve_score` (8.0 by default) and `cve_epss` (0.10 by default). [`references/cve-alerts.md`](../../references/cve-alerts.md) tells the flows what to do with the result.

### How an alert is sorted

The score of an alert is its CVSS 4 base score when GitHub gives one, its CVSS 3 score otherwise.

```mermaid
flowchart TD
    A["open Dependabot alert"] --> S{"score ≥ cve_score?"}
    S -->|no| N["does not count"]
    S -->|yes| E{"exploitation known?<br/>maturity, kev or epss"}
    E -->|yes| B["blocking"]
    E -->|no| R{"AV:N and PR:N<br/>in the vector?"}
    R -->|yes| W["watched (remote)"]
    R -->|no| N
```

An exploitation is known when the first of these applies, which becomes the alert's reason:

- `maturity`: the CVSS vector says the vulnerability is exploited (`E:A` in CVSS 4, `E:H` or `E:F` in CVSS 3);
- `kev`: the CVE is in the CISA catalogue of known exploited vulnerabilities (KEV);
- `epss`: the EPSS of the CVE reaches `cve_epss`.

A watched alert can be reached from the network without a privilege (`AV:N` and `PR:N`), with no known exploitation. Other alerts do not count. `cve.sh list` prints one line per alert that counts, blocking alerts first, then by score.

The KEV catalogue is kept for a day in `.izanagi/cache/kev.json`, which git ignores. `cve.sh` downloads it only when an alert above the score has no exploit maturity in its vector. When the download fails and no copy exists, it says so and decides without the catalogue.

### At the start of a flow

`milestone`, `task` and `fix` run `cve.sh list` once they have read their state:

1. With no alert that counts, they say nothing.
2. Otherwise they show the alerts as a table (id, package, manifest, score, status, reason) and propose to publish each one with `cve.sh publish <number>`, run only with your agreement. On a public repository, it prepares a draft security advisory, visible to the repository's administrators only. On a private one, it opens an issue labelled `security`, and `blocking` for a blocking alert. An alert is published once: a second call answers `already published`.
3. When the alerts cannot be read, they give the reason in one line, point to `/izanagi:doctor`, and go on.

The start of a flow never stops on an alert. Only the gate does.

### The gate

The gate runs at the closing of a milestone (its first step), before the tag of a fix, and next to the audit proposal before a milestone's pull request. It runs `cve.sh check`:

```mermaid
flowchart TD
    C["cve.sh check"] --> Z{"exit code"}
    Z -->|0| G["no blocking alert:<br/>the flow goes on"]
    Z -->|1| B["the flow stops on<br/>the blocking alerts"]
    Z -->|3| U["alerts unreadable:<br/>the flow stops, gives the reason"]
    B --> F["fix through /izanagi:fix or /izanagi:task<br/>at the high risk level"]
    B --> D["dismissal on GitHub<br/>tolerable_risk or not_used,<br/>with your comment and agreement"]
    F --> C
    D --> C
    U -->|"you say go on"| J["journal: CVE gate: skipped, your reason"]
    J --> G
```

A blocking alert has two ways out:

- a fix through `/izanagi:fix` or `/izanagi:task` that moves the dependency to a patched version, at the high risk level;
- the dismissal of the alert on GitHub, when no fix exists and you accept the risk (`tolerable_risk`), or when the project never calls the vulnerable code (`not_used`). You give the reason and a comment in your words (280 characters at most). The flow writes the comment to a temporary file outside the repository, shows you the `gh api` command, and runs it only with your agreement. The dismissal stays visible on GitHub with its author and its comment.

The flow runs `cve.sh check` again after each way out, and goes on once it returns 0.

When the alerts cannot be read (alerts disabled, a token without the `security_events` scope, `gh` failing), the gate stops and gives the reason. It goes on only if you say so, and the flow's journal keeps the line `CVE gate: skipped, <your reason>`.

`/izanagi:doctor` checks the two thresholds and whether the alerts can be read, and gives the command that enables them. `/izanagi:status` prints the count of blocking and watched alerts.
