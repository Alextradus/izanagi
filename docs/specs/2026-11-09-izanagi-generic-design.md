# Izanagi 0.2: a harness for any stack and any application type

Decisions taken on 2026-11-09 during an interview (grilling). They are the reference for 0.2.0. The names of commands, files and keys are those of that version.

## Goal

Every project starts with `/izanagi:init`. In an empty folder, `init` helps choose the stack, creates the project with the stack's official tool and sets up a harness tuned to the application type. In an existing project, it detects the stack and sets up or compares the harness, as in 0.1.

## Decisions

### Start

1. `/izanagi:init` stays the only command. It takes the "empty folder" or "existing project" path depending on what it finds. The empty folder is the main case.
2. In an empty folder, `init` runs an interview of about ten questions at most, asked in groups. It covers the problem to solve, the application type, the users and their devices, the constraints (performance, offline, hosting, budget), the languages the user knows or wants to learn, and the target systems. Windows and Linux (WSL) are proposed by default. The project's spec is not written here: it stays with the framing of the first milestone.
3. `init` recommends a stack and justifies its choice. The user decides. `init` then runs the stack's official creation tool (`cargo init`, `npm create vite`, `uv init`…). The plugin has no application skeleton of its own.
4. In an empty folder, `init` offers `gh repo create` (private by default) and runs it if the user agrees. The CI stays on GitHub Actions only.
5. When a tool is missing (rustup, node, uv, Playwright…), `init` gives the install command and waits for the user's approval before running it. It never installs anything on its own.

### Verification contract

6. `references/verification-contract.md` sets what `scripts/check.sh` must do:
   - without an argument, check on all the target systems reachable from the machine; with `--host`, on the current system only (the pre-push hook's mode); a current system outside the targets is skipped, and on Windows `--host` then checks the WSL copy if `linux` is a target; with `--clean`, empty the project's WSL cache; any other argument makes the script exit with code 2;
   - ask no question and request no input;
   - for each component, run the format (in check mode, without rewriting), the lint, then the tests, and stop at the first failure;
   - exit with 0 if everything passes, with another code otherwise;
   - install the dependencies from the lock file.
7. The CI runs `bash scripts/check.sh --host` in a matrix that has one job per target system. It copies no verification command.
8. On Windows, when Linux is a target system, `check.sh` copies the working tree into WSL, in `~/.cache/<projet_dossier>-wsl`, then checks this copy. The copy takes the tracked files and the untracked files that are not ignored, and removes from the copy the files that disappeared. The installed dependencies (`node_modules`, `.venv`, `target`) stay in the cache from one verification to the next. This rule applies to every stack.

### Harness

9. The reference stacks, with tested templates, are Rust, TypeScript/Node (with npm) and Python (with uv). For any other stack, Claude writes the stack-specific part following the contract.
10. `check.sh` is assembled from a common skeleton and one section per component, taken from the fragment of that component's stack. The CI follows the same principle: a skeleton, then the install steps of each stack. For a stack without a template, the setup script writes a section marked `# À ÉCRIRE`, which `init` then fills.
11. A repository can have several components, for example a front end and an API. It keeps a single `scripts/check.sh`. When there are at least two components, `scripts/dev.sh` starts them all, and `test_manuel` is `scripts/dev.sh`. `jalon` does not change.
12. Each application type has a sheet in `references/types/<type>.md`. The sheet gives the test layers, the default manual test, the sections of `CODING_STANDARDS.md` and the type's prerequisites. The starting list is: CLI, API or service, web front end, desktop application, mobile, library, game, data/ML, plugin or extension. For a type outside the list, Claude starts from the closest sheet. Deployment is not part of this version.
13. `docs/agents/harness.md` keeps the choices made at the interview: type, components (name, path, stack, launch command), target systems, test layers. On a rerun, `init` reads this file again instead of asking the questions again. It compares to the templates what comes from a template, and checks the rest with the contract check script.
14. For a project set up in 0.1, which has no `harness.md`, `init` writes this file from what it detects (stack, systems visible in the CI, values of `jalon.md`). It only asks for the application type.

### End of `init`

15. The report ends with an ordered list of the next steps, specific to the project, with the exact command of each step. The order is: commit of the framework, tools to install, sections of `CODING_STANDARDS.md` to fill, then the first `/izanagi:jalon`. `init` offers to run right away the first step that needs no approval.

### Naming

16. The new files and the plugin's internal files have English names. `scripts/pose.sh` becomes `scripts/install.sh`, `valeurs.defaut` becomes `defaults.env`, `references/constat.md` becomes `references/finding.md`. The content stays in French.
17. What is already set up in projects keeps its name: `docs/agents/jalon.md`, `/izanagi:jalon`, and the French value keys (`projet`, `branche`…).
18. The plugin no longer mentions any real project.

### Delivery

19. The version is 0.2.0. Its acceptance criteria are:
    - on a rerun over a project set up in 0.1, the only gaps are `scripts/check.sh` and `.github/workflows/ci.yml` as `différent`, and `docs/agents/harness.md` as `créé`; `init` presents the first two as the 0.2 template update and offers to take them;
    - three scenarios pass in a sandbox: a Rust CLI, a front end and an API in TypeScript, a data tool in Python;
    - an automatic test checks that a set-up harness meets the contract.
