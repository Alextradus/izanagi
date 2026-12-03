# Contributing to {{project}}

## Preparing a machine

Do this once per clone.

1. Install the Izanagi plugin in Claude Code: `/plugin marketplace add Alextradus/izanagi`, then `/plugin install izanagi@izanagi`.
2. Install the tools of the verification (`{{verification}}`). It prints the missing tool and its install command.
3. Run `/izanagi:doctor`. It checks the machine and the project and proposes a fix for each gap.
4. Enable the git hooks: `git config core.hooksPath .githooks`.
