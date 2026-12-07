---
name: doctor
description: Check the machine, the agent configuration (project and user files) and, in an Izanagi project, the framework (tools, Playwright browsers, mutation tools, hooks, settings, framework version, verification contract, audit folder and security domains, CVE thresholds and Dependabot alerts, consistency of the state with git) and propose the fix of each gap. Runs in any git repository. Run it when a flow behaves unexpectedly or after changing machines.
---

# Doctor

You check the machine and the framework of the current project, then you propose the fix of each gap. You fix nothing without the user's agreement, and you never uninstall anything.

**Language.** Speak to the user in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The script's lines are quoted as they are.

## 1. Run the check

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" <project root>
```

The script returns one line per check: `ok      <check>`, `gap     <check>: <detail>`, `warn    <check>: <detail>` or `skip    <check>: <detail>`. It exits with 1 if there is a gap, and a `warn` line never changes the code. It runs in any git repository. Outside an Izanagi project it checks the machine (`git`, `bash`, `gh`, `gh logged in`) and the command of each `.mcp.json` server, then prints `skip    framework: not an Izanagi project, /izanagi:init sets it up`. If it exits with 2, the call was wrong or the folder is not in a git repository (`not in a git repository`): say so and stop.

The script also reads the agent configuration: `.claude/settings.json`, `.claude/settings.local.json` and `.mcp.json` of the project (`agent project <file>`, reported as gaps), and the `~/.claude/settings.json` and the `mcpServers` of `~/.claude.json` of the user (`agent user <file>`, reported as `warn` lines). It runs in every git repository, with or without Izanagi.

Outside an Izanagi project, skip the checks of section 2 that read `CLAUDE.md` (the priority line). End the report by saying that `/izanagi:init` would set up the framework: the hooks, `.izanagi/config.env`, `docs/agents/harness.md` and the permissions of `.claude/settings.json`.

## 2. Add what the script does not see

**Plugin hooks.** Outside an Izanagi project, skip this paragraph: the `hook_*` keys do not exist there. In a project, the script checks the setting of the `hook_push`, `hook_verification` and `hook_destructive` keys, not the loading of the hooks by Claude Code. Tell the user that `/hooks` lists the loaded hooks, and that they should see `session-start.sh`, `guard-push.sh`, `guard-destructive.sh` and `verify-implementer.sh` there.

**Duplicate skills.** Look at your list of skills. A skill from another plugin that has the role of an Izanagi skill is a duplicate: `superpowers:brainstorming`, `superpowers:writing-plans`, `superpowers:subagent-driven-development`, `superpowers:test-driven-development`, `superpowers:systematic-debugging`, `mattpocock-skills:grilling`, `mattpocock-skills:tdd`, `mattpocock-skills:code-review`, `mattpocock-skills:diagnosing-bugs`, `mattpocock-skills:domain-modeling`. Report those you see, one line each. The project's `CLAUDE.md` already says the `izanagi:*` skills take precedence, so a duplicate is not a failure. If Superpowers is active, say that its startup hook pushes its own skills at each session, and that the user can disable it for this project.

**Priority line.** Check that `CLAUDE.md` contains the line saying the `izanagi:*` skills take precedence. If it is missing, it is a gap.

## 3. Report

Return the script's output in a code block, then the list of gaps. For each, give the command or the action that fixes it:

| Gap | Fix |
|---|---|
| `tool <name>` | the tool's official install command |
| `gh logged in` | `gh auth login`, which the user runs themselves |
| `wsl` | `wsl --install`, or remove `linux` from the target systems of `docs/agents/harness.md` |
| `hook pre-push` | `git config core.hooksPath .githooks` |
| `config.env` | fill the cited keys in `.izanagi/config.env` |
| `framework version`, `jalon.md` | `/izanagi:upgrade` |
| `hook_push`, `hook_verification` | set `block` again in `.izanagi/config.env`. It is the user's choice: remind them without insisting |
| `hook_destructive` | set `ask` again in `.izanagi/config.env`. Same remark |
| `team` | set `team` to `solo` or `group` in `.izanagi/config.env`, then run `/izanagi:upgrade` |
| `plugin declared` | add the template's `extraKnownMarketplaces` and `enabledPlugins` keys to `.claude/settings.json`, with the Edit tool, without touching the other keys. When the line says the file sets `izanagi@izanagi` to false, it is the user's choice: remind them without insisting |
| `gh write access` | in `group`, the user must be able to push to the repository: ask a repository admin for write access, or run `gh auth login` when the line says `gh` is not logged in |
| `permissions` | add the cited rules to the `permissions.deny` list of `.claude/settings.json`, with the Edit tool, without touching the other keys |
| `pinned actions` | replace the tag of each cited action with its commit's SHA, the tag as a comment (`uses: <action>@<SHA> # v1.2.3`). The SHA is read with `gh api repos/<owner>/<action>/commits/<tag> --jq .sha` |
| `tool gitleaks` | `winget install Gitleaks.Gitleaks` on Windows, `brew install gitleaks` on macOS, the binary from https://github.com/gitleaks/gitleaks/releases on Linux |
| `Playwright browsers`, `Playwright browsers (WSL)` | `npx playwright install chromium`, run in the TypeScript component's folder, or in WSL for the second line. The script reads `browser` in `.izanagi/config.env` and checks nothing as long as the key is missing or is `no` |
| `cargo-mutants`, `stryker`, `mutmut` | the command the line gives: `cargo install cargo-mutants`, `npm install --save-dev @stryker-mutator/core @stryker-mutator/vitest-runner` in the component's folder, `uv add --dev mutmut` in the component's folder. The script reads `mutation` in `.izanagi/config.env` and checks nothing as long as the key is missing or is `no` |
| `contract` | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-contract.sh" <root>` for the detail, then the fix of each rule |
| `audit ignored` | add the line `audit/` to `.izanagi/.gitignore`, so that the runs of `/izanagi:audit` stay out of git |
| `security domains` | `/izanagi:upgrade`, which proposes the domains as `init` does, when the line is missing. For an unknown domain, replace it in the `**Security domains**` line of `docs/agents/harness.md` with one of the files of `${CLAUDE_PLUGIN_ROOT}/references/security/domains/` |
| `cve thresholds` | set `cve_score` to a number between 0 and 10 and `cve_epss` to a number between 0 and 1 in `.izanagi/config.env`, written with a dot (8.0 and 0.10 by default) |
| `dependabot alerts` | when they are disabled, propose `gh api -X PUT repos/{owner}/{repo}/vulnerability-alerts` (admin role of the repository) or the repository's settings, and run it only with the user's agreement. When they cannot be read, check that `gh` is logged in with access to the repository's alerts (`security_events` scope). `no GitHub remote` means the project has no repository on GitHub yet: the check stays a gap until `gh repo create` adds the remote |
| `git lfs` | in a game, install Git LFS from https://git-lfs.com, then `git lfs install --local --skip-repo` in the project: the project's `.githooks/pre-push` uploads the LFS files itself |
| `tool <name>` of a `tool:` line of `harness.md` | the install command the line gives, from the tool's sheet in `${CLAUDE_PLUGIN_ROOT}/references/tools/`. Run it only with the user's agreement. A paid tool (Aseprite) is bought by the user: pass it to `mattpocock-skills:wizard`. A version that differs: install the version of the `tool:` line, or change the line with the user's agreement |
| `mcp <name>` | a server of `.mcp.json` whose command is missing: install it from the `## MCP` section of the engine or tool sheet (`${CLAUDE_PLUGIN_ROOT}/references/engines/`, `references/tools/`), with the user's agreement, or remove the server from `.mcp.json`. No check depends on a server, so the gap blocks nothing |
| `godot`, `godot (WSL)` | install the Godot version of `.godot-version` (https://github.com/godotengine/godot-builds/releases) and put it on the `PATH` as `godot`, in WSL for the second line; or change `.godot-version` with the user's agreement |
| `state` | git wins. On a flow branch, `/izanagi:milestone` fixes the state. On the main branch, delete `.izanagi/state.env` through a PR |
| `agent project <file>` | a `gap` on a project file (`.claude/settings.json`, `.claude/settings.local.json`, `.mcp.json`). Each line names the key and the fix: remove the `Bash(*)` or the `Edit`/`Write` rule that reaches outside the project, set `defaultMode` back to `default`, pin the package to an exact version (`pkg@1.2.3`), use `https://` for a remote MCP server, replace a downloaded script run in a hook by a local copy you have read. A token in a tracked file: move it out, revoke it, and use `${NAME}` in the file. `cannot read it as JSON`: repair the file. Show the change and make it with the user's agreement, with the Edit tool |
| `agent user <file>` | a `warn` on `~/.claude/settings.json` or `~/.claude.json`, with the same fixes as the project row. These files belong to the user: never edit them, show the change for the user to make |

The `warn` lines come after the gaps, in a second list. They are not gaps: they do not change the exit code and do not count in the number of gaps. Give each `warn` line with its fix, as for a gap. A project file is changed with the user's agreement. The skill never edits `~/.claude/` or `~/.claude.json`: it shows the change and the user makes it.

Wait for the user's agreement before running a fix.

Finally propose two longer checks, which the script does not run: `bash scripts/check.sh --host`, which says whether the verification passes on this machine, and `/izanagi:upgrade`, which shows the project's gaps to the template.
