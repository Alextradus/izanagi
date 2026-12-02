# Izanagi 0.2 generic: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

The names of commands, files, keys and printed messages are those of that version.

**Goal:** `/izanagi:init` starts any project, whatever the language or the application type, and sets up a harness (verification, CI, settings) that meets a single contract.

**Architecture:** `scripts/install.sh` (formerly `pose.sh`) assembles `scripts/check.sh` and the CI from a common skeleton and one fragment per stack and per component. `scripts/check-contract.sh` checks a set-up harness, whether it comes from a template or was written by Claude. The `init` skill runs the interview, chooses the stack, runs the creation tool, calls both scripts and returns a report with the next steps.

**Tech Stack:** Bash (Git Bash on Windows, bash on Linux), GitHub Actions, Claude Code skills in Markdown.

**Spec:** `docs/specs/2026-11-09-izanagi-generic-design.md` (the numbers "D1" to "D19" point to its decisions).

## Global Constraints

- New or internal file names in English; content, messages and comments in French (D16).
- Unchanged: `docs/agents/jalon.md`, `/izanagi:jalon`, the keys `projet`, `projet_dossier`, `spec`, `decisions`, `plans`, `branche`, `verification`, `test_manuel`, `lieu_test`, `taille_tranche`, `fichier_version`, `vault`, `hors_revue` (D17).
- No mention of another real project in the repository (D18).
- `install.sh` never overwrites an existing file and writes nothing if a value is missing.
- The set-up scripts keep LF line endings (existing `.gitattributes`).
- Final version: `0.2.0` in `.claude-plugin/plugin.json`.
- Each task ends with `bash tests/install.sh` (and, from task 5 on, `bash tests/check-contract.sh`) passing, then `claude plugin validate .`.

## Review Focus

- A component path with a space (`apps/mon front`): the `check.sh` section must `cd` correctly. Test added at task 2.
- A component name with a character outside `[a-z0-9-]`: `install.sh` refuses before any write. Test added at task 2.
- Two components of the same stack: the stack's `ci-setup.yml` fragment only enters the CI once. Test added at task 4.
- `systemes` contains an unknown value (`bsd`): `install.sh` refuses before any write. Test added at task 2.
- A file deleted from the project stays in the WSL copy and skews the tests: the sync must remove it. Not testable without WSL, so checked by hand in task 9's Rust scenario.

---

## Files

| File | Role |
|---|---|
| `scripts/install.sh` | sets up and compares the templates; assembles `check.sh`, the CI and `dev.sh` |
| `scripts/check-contract.sh` | checks a set-up harness against the contract |
| `templates/core/` | files set up in every project (unchanged, plus `docs/agents/harness.md`) |
| `templates/code/scripts/check.sh` | skeleton of `check.sh`, set up if there is at least one component |
| `templates/code/.github/workflows/ci.yml` | skeleton of the CI, set up if there is at least one component |
| `templates/multi/scripts/dev.sh` | starts all the components, set up from two on |
| `templates/<stack>/defaults.env` | default values of the stack |
| `templates/<stack>/fragments/check-section.sh` | `check.sh` section of a component of this stack |
| `templates/<stack>/fragments/ci-setup.yml` | install steps of the stack in the CI |
| `templates/core/fragments/` | `# À ÉCRIRE` fallback fragments for a stack without a template |
| `references/verification-contract.md` | the contract (D6 to D8) |
| `references/interview.md` | interview questions, choice of the stack, creation tools |
| `references/types/*.md` | one sheet per application type (D12) |
| `references/finding.md` | formerly `constat.md` |
| `skills/init/SKILL.md` | rewritten |
| `tests/install.sh` | formerly `tests/pose.sh`, extended |
| `tests/check-contract.sh` | tests of the contract check |

`install.sh` never sets up a file of `fragments/` nor `defaults.env`.

---

### Task 1: Renames and removal of the mentions of a real project

**Files:**
- Rename: `scripts/pose.sh` → `scripts/install.sh`, `tests/pose.sh` → `tests/install.sh`, `templates/core/valeurs.defaut` → `templates/core/defaults.env`, `templates/rust/valeurs.defaut` → `templates/rust/defaults.env`, `references/constat.md` → `references/finding.md`
- Modify: `skills/jalon/SKILL.md:127`, `skills/init/SKILL.md` (paths only), `README.md:3`

**Interfaces:**
- Produces: `scripts/install.sh <project> <values-file>`, same output as `pose.sh` today, error messages prefixed `install.sh :`.

- [ ] **Step 1:** `git mv` the five files. In `install.sh`, replace `valeurs.defaut` with `defaults.env` and the `pose.sh :` message prefix with `install.sh :`. Replace the example of line 68 with "(`Mon Projet` gives `mon-projet`)".
- [ ] **Step 2:** In `tests/install.sh`, replace the `projet` and `projet_dossier` values of a real project with `projet=Atelier\nprojet_dossier=atelier-editeur` and the WSL cache expectation with `cache/atelier-editeur-target"`. Update the path of the tested script.
- [ ] **Step 3:** Update the references: `references/finding.md` in `skills/jalon/SKILL.md`, `scripts/install.sh` and `defaults.env` in `skills/init/SKILL.md`. In `README.md:3`, remove the sentence that names the original project; the sentence becomes "Toute valeur propre à un projet se lit dans ses fichiers `docs/agents/`."
- [ ] **Step 4:** Check: `bash tests/install.sh` prints `install.sh : tous les cas passent`, and searching the repository for the project's old name returns nothing.
- [ ] **Step 5:** Commit `refactor: noms anglais pour les fichiers internes, plus de projet réel cité`.

### Task 2: Several components and skeleton of `check.sh` (current system)

**Files:**
- Modify: `scripts/install.sh`
- Create: `templates/code/scripts/check.sh`, `templates/code/.github/workflows/ci.yml` (moved from `templates/rust/`, then rewritten), `templates/rust/fragments/check-section.sh`, `templates/rust/fragments/ci-setup.yml`, `templates/core/fragments/check-section.sh`, `templates/core/fragments/ci-setup.yml`
- Delete: `templates/rust/scripts/check.sh`, `templates/rust/.github/workflows/ci.yml`
- Test: `tests/install.sh`

**Interfaces:**
- Consumes: `install.sh` of task 1.
- Produces:
  - new values: `composant=<name>|<path>|<stack>|<launch>`, repeatable, in the file's order; `<name>` follows `^[a-z0-9-]+$`, `<path>` is relative to the root (`.` for the root), `<launch>` can be empty. `systemes=<list>`, subset of `linux,windows,macos` separated by commas, default `linux,windows` in `templates/core/defaults.env`.
  - 0.1 compatibility: without a `composant=` line and with `pile=<p>` other than `aucune`, `install.sh` creates the component `<p>|.|<p>|`.
  - computed values for the templates: `{{sections}}` (sections of all the components, one after another), `{{appels}}` (one `verifier_<name_with_underscores>` line per component), `{{ci_os}}` (YAML list `[ubuntu-latest, windows-latest]`, with `linux` → `ubuntu-latest`, `windows` → `windows-latest`, `macos` → `macos-latest`), `{{ci_setup}}` (the stacks' `ci-setup.yml` fragments, once per stack, in order of appearance).
  - section fragment: defines `verifier_{{id}}()`; variables `{{composant}}`, `{{id}}` (the name with `-` replaced by `_`), `{{chemin}}`. It starts with the line `# --- composant {{composant}} ({{pile}}) ---`.
  - output: after the `créé`/`identique`/`différent` lines, one `à écrire   <component> (<stack>)` line per component without a stack template, then `composants : <name>(<stack>), …` (or `composants : aucun`) instead of the `pile : …` line, then `rapport : <folder>`.
  - `templates/code/` is set up if there is at least one component.

- [ ] **Step 1: failing tests** in `tests/install.sh`:
  - setup with `composant=cli|.|rust|cargo run` and `systemes=linux,windows`: `check.sh` contains `# --- composant cli (rust) ---` and `verifier_cli`, `ci.yml` contains `os: [ubuntu-latest, windows-latest]` and `run: bash scripts/check.sh --host`, and no longer contains `cargo test`;
  - setup with `pile=rust` without `composant=`: same `check.sh` as the previous case, except for the component's name (`rust`);
  - setup with `composant=outil|.|zig|`: output with `à écrire   outil (zig)`, `check.sh` containing `# À ÉCRIRE : outil (zig)`;
  - on this `zig` project, replace the `# À ÉCRIRE` line with `true` then run `scripts/check.sh --host`: exit 0; with `false`: an exit other than 0; `scripts/check.sh --inconnu`: exit 2;
  - path with a space: `composant=web|apps/mon front|zig|` with `true` instead of `# À ÉCRIRE` and a `pwd > "$racine/vu"` added: `vu` holds the path `apps/mon front` (create the folder first);
  - refusal before writing: `composant=Web|.|rust|`, then `systemes=linux,bsd`; in both cases, an exit other than 0, a message containing `refusé`, an empty target folder;
  - without a component or a stack: neither `scripts/check.sh` nor `ci.yml` set up, output `composants : aucun`;
  - adjust the existing `créé`/`identique` counts to the new number of files.
- [ ] **Step 2:** run `bash tests/install.sh`. Expected: failure on the first new case.
- [ ] **Step 3: skeleton `templates/code/scripts/check.sh`.** Keep the usage header, the `cd` to the root, the argument parsing (`--host`, `--clean`, none; otherwise usage and `exit 2`) and the `windows`/`linux`/`macos` detection by `uname -s`. Then `{{sections}}`, a `verifier_tout` function that contains `{{appels}}`, the call of `verifier_tout` on the current system with the line `== <system>` before and `<system> : tout passe` after. At this task, `--clean` prints `rien à vider` and exits with 0, and the WSL path is missing: task 3 adds them. The script stops at the first failure (`set -euo pipefail`).
- [ ] **Step 4: Rust fragment `check-section.sh`.** `verifier_{{id}}()` runs in a subshell `cd "{{chemin}}"`, then `cargo fmt --all --check`, `cargo clippy --workspace --all-targets --locked -q -- -D warnings`, `cargo test --workspace --locked`, each preceded by `echo "-- {{composant}} : <step>"`. The fallback fragment `templates/core/fragments/check-section.sh` has the same structure, but replaces the three cargo commands with the single line `# À ÉCRIRE : {{composant}} ({{pile}}), format, lint, tests` in the subshell after the `cd`.
- [ ] **Step 5: CI skeleton.** Keep `on`, `permissions`, `concurrency` and the quoted branch of the current `ci.yml`. A single `check` job with `strategy.matrix.os: {{ci_os}}`, `fail-fast: false`, `runs-on: ${{ matrix.os }}`, then `actions/checkout@v4`, `{{ci_setup}}`, and the step `run: bash scripts/check.sh --host`. Rust fragment `ci-setup.yml`: `dtolnay/rust-toolchain@stable` with `rustfmt, clippy`, then `Swatinem/rust-cache@v2`, indented to fit into `steps`. Fallback fragment: `      # À ÉCRIRE : installation de {{pile}}`.
- [ ] **Step 6: `install.sh`.** Reading of the repeatable `composant=` lines (the associative array keeps the last value for the other keys), validation of the name and of `systemes` before any write, computation of the four values above, `templates/code/` added to the sources if there is a component, files of `fragments/` and `defaults.env` never set up.
- [ ] **Step 7:** `bash tests/install.sh` passes.
- [ ] **Step 8:** Commit `feat: check.sh et CI assemblés par composant`.

### Task 3: Verification in WSL by copy, and `--clean`

**Files:**
- Modify: `templates/code/scripts/check.sh`
- Test: `tests/install.sh`

**Interfaces:**
- Consumes: task 2's skeleton, values `{{projet_dossier}}` and `{{systemes}}`.
- Produces: the behaviour of contract D6 and D8.

- [ ] **Step 1: failing tests**:
  - the rendered `check.sh` contains `.cache/<projet_dossier>-wsl` and no longer contains `CARGO_TARGET_DIR`;
  - with `systemes=windows` alone, the rendered `check.sh` does not start WSL: a `cibles="windows"` variable is present;
  - `bash -n` passes on the rendered `check.sh` for `projet=Élan d'été & Co/x` (hostile case already present, adapted).
- [ ] **Step 2:** run the tests. Expected: failure.
- [ ] **Step 3: implement in the skeleton**
  - `cibles="{{systemes}}"`; without an argument, on Windows and if `linux` is in `cibles`, `verifier_wsl` after the local verification; `wsl.exe` missing: `wsl : absent, étape sautée` and exit 0;
  - `verifier_wsl`: the list `git ls-files -z --cached --others --exclude-standard` goes to `tar --null -T - -cf -`, and the archive is extracted by `wsl.exe --exec bash -lc` into `$HOME/.cache/{{projet_dossier}}-wsl`. The same call reads the previous list `.izanagi-files`, deletes the files that are no longer in it, writes the new one, then runs `bash scripts/check.sh --host` again in the copy;
  - `--clean`: on Windows, `wsl.exe --exec rm -rf "\$HOME/.cache/{{projet_dossier}}-wsl"` and `cache WSL vidé`; elsewhere, `rien à vider`. Exit 0.
- [ ] **Step 4:** `bash tests/install.sh` passes.
- [ ] **Step 5:** Commit `feat: vérification WSL sur une copie du projet, check.sh --clean`.

### Task 4: TypeScript and Python stacks, `dev.sh`

**Files:**
- Create: `templates/typescript/defaults.env`, `templates/typescript/fragments/check-section.sh`, `templates/typescript/fragments/ci-setup.yml`, `templates/python/defaults.env`, `templates/python/fragments/check-section.sh`, `templates/python/fragments/ci-setup.yml`, `templates/multi/scripts/dev.sh`
- Modify: `scripts/install.sh`, `templates/rust/defaults.env`
- Test: `tests/install.sh`

**Interfaces:**
- Consumes: fragments and values of task 2.
- Produces:
  - TypeScript: the section runs `npm ci`, `npm run format:check`, `npm run lint`, `npm test`. `init` must guarantee these three scripts in `package.json` (task 7). `ci-setup.yml`: `actions/setup-node@v4` with `node-version: lts/*` and `cache: npm`. `defaults.env`: `fichier_version=` `version` of `package.json`, with `package-lock.json` committed; `hors_revue=` `package-lock.json` plus the core's two paths.
  - Python: the section runs `uv sync --locked`, `uv run ruff format --check`, `uv run ruff check`, `uv run pytest`. `ci-setup.yml`: `astral-sh/setup-uv@v6`. `defaults.env`: `fichier_version=` `version` of `pyproject.toml`, with `uv.lock` committed; `hors_revue=` `uv.lock` plus the core's two paths.
  - Rust `defaults.env`: remove `verification` (same as the core).
  - `dev.sh`: set up from two components on. For each component with a non-empty `lancement`, it runs `(cd "<path>" && <launch>) &`, closes all the started processes on exit (`trap 'kill 0' EXIT`), then waits with `wait`. Computed value `{{lancements}}`.
  - `test_manuel` value: default `scripts/dev.sh` if there are at least two components, unless the values file gives it.
  - with several components, `{{chemin}}` changes nothing in the `defaults.env` read: `install.sh` reads each stack's `defaults.env`, in the components' order, then the values file.

- [ ] **Step 1: failing tests**:
  - `composant=api|api|typescript|npm run dev` and `composant=web|web|typescript|npm run dev`: a single `actions/setup-node` in `ci.yml`, two sections in `check.sh`, `scripts/dev.sh` set up and executable, with `(cd "api" && npm run dev) &`;
  - `composant=outil|.|python|` alone: `uv sync --locked` in `check.sh`, `astral-sh/setup-uv` in `ci.yml`, no `dev.sh`;
  - `jalon.md` of the two-component case: `scripts/dev.sh` as the manual test.
- [ ] **Step 2:** run the tests. Expected: failure.
- [ ] **Step 3:** write the fragments, `defaults.env`, `dev.sh` and the two rules of `install.sh`.
- [ ] **Step 4:** `bash tests/install.sh` passes.
- [ ] **Step 5:** Commit `feat: piles TypeScript et Python, dev.sh pour plusieurs composants`.

### Task 5: `harness.md` and the contract check

**Files:**
- Create: `templates/core/docs/agents/harness.md`, `scripts/check-contract.sh`, `tests/check-contract.sh`
- Modify: `scripts/install.sh`, `templates/core/defaults.env`

**Interfaces:**
- Consumes: values of tasks 2 and 4.
- Produces:
  - values: `type` (identifier of a sheet, for example `web-frontend`), `couches` (a sentence, for example "unitaires et e2e navigateur (Playwright)"). Defaults in the core: `type=à préciser`, `couches=à préciser`.
  - rendered `harness.md`: type, target systems, test layers, manual test, then a table of the components (name, path, stack, launch) from the computed value `{{tableau_composants}}`. It also contains one line per component in the exact format `- composant : <name> | <path> | <stack> | <launch>`, which `init` reads again on a rerun and which `check-contract.sh` parses.
  - `check-contract.sh <project>`: exit 0 and `contrat : respecté`, or one `contrat : <file> : <broken rule>` line per gap and exit 1. The rules are:
    1. `scripts/check.sh` exists, is executable and passes `bash -n`;
    2. `scripts/check.sh --inconnu` exits with code 2;
    3. it handles `--host` and `--clean` (patterns `--host)` and `--clean)`);
    4. no `À ÉCRIRE` in `scripts/check.sh`, `.github/workflows/ci.yml` or `scripts/dev.sh`;
    5. each component of `harness.md` has its `# --- composant <name> (` line in `check.sh`;
    6. no install without a lock file: `npm install`, `pip install`, `uv sync` without `--locked`, `cargo (build|test|clippy)` without `--locked`;
    7. `ci.yml` contains `bash scripts/check.sh --host`, and its `os:` line matches the systems of `harness.md`;
    8. `harness.md` exists.

- [ ] **Step 1: failing tests** in `tests/check-contract.sh`. They set up projects with `install.sh`, then:
  - Rust set up: `contrat : respecté`, exit 0;
  - `zig` set up without filling: exit 1, one line with `À ÉCRIRE` for `check.sh` and one for `ci.yml`;
  - `zig` filled with `true` and the CI install filled: exit 0;
  - `npm install` added to a section: exit 1, a line that names the lock file;
  - `os:` line changed by hand: exit 1;
  - `harness.md` deleted: exit 1.
  - `tests/install.sh`: the rendered `harness.md` contains `- composant : cli | . | rust | cargo run`.
- [ ] **Step 2:** run both test scripts. Expected: failure.
- [ ] **Step 3:** write the template, the computed value and `check-contract.sh`.
- [ ] **Step 4:** both test scripts pass.
- [ ] **Step 5:** Commit `feat: docs/agents/harness.md et contrôle du contrat`.

### Task 6: References (contract, interview, types)

**Files:**
- Create: `references/verification-contract.md`, `references/interview.md`, `references/types/{cli,api,web-frontend,desktop,mobile,library,game,data-ml,plugin}.md`
- Modify: `references/versions.md` (generic "Fichier de verrouillage" line: `Cargo.lock`, `package-lock.json`, `uv.lock`)

**Interfaces:**
- Produces: the valid type identifiers for the `type` value are exactly the file names without `.md`.

- [ ] **Step 1: `verification-contract.md`.** Rules D6, D7 and D8 of the spec, the list of the rules of `check-contract.sh` (task 5) and the shape of a component section (`# --- composant` marker, subshell, `cd`, format then lint then tests). It ends with the procedure to fill a `# À ÉCRIRE` section of a stack without a template: look for the stack's official format, lint and test commands, with their lock option.
- [ ] **Step 2: `interview.md`.** The questions of D2, asked in two AskUserQuestion calls at most. It gives the criteria for choosing the stack (known languages, type, platforms, constraints) and the table of creation tools: Rust `cargo init`; TypeScript, front end `npm create vite@latest . -- --template <react-ts|vue-ts|svelte-ts|vanilla-ts>`; TypeScript, API `npm init -y` then `typescript`, `tsx` and a framework of choice; Python `uv init`. It then lists what `init` adds after the creation: for TypeScript, `prettier`, `eslint`, `vitest` and the `format:check`, `lint` and `test` scripts; for Python, `ruff` and `pytest` as development dependencies.
- [ ] **Step 3: type sheets.** Each sheet has four sections, in this order: "Couches de test", "Test manuel par défaut" (command and place), "Sections de CODING_STANDARDS.md" (two to four failure classes specific to the type, in the format of the template's lines), "Prérequis". Example for `web-frontend`: unit (vitest) and browser e2e (Playwright); `npm run dev`, "dans son navigateur"; state lost on reload, accessibility regression, gap between browsers; `npx playwright install`. The CI only runs the e2e tests if `check.sh` includes them.
- [ ] **Step 4:** reread each file with the unslop rules (no em dash, no filler vocabulary). `git grep -n '—' references/` returns nothing.
- [ ] **Step 5:** Commit `docs: contrat de vérification, entretien de départ, fiches de type`.

### Task 7: Rewriting the `init` skill

**Files:**
- Modify: `skills/init/SKILL.md`

**Interfaces:**
- Consumes: `install.sh` and its values (tasks 2, 4, 5), `check-contract.sh` (task 5), `references/interview.md`, `references/types/*.md`, `references/verification-contract.md` (task 6).

- [ ] **Step 1: write the skill** in numbered sections:
  1. **Locate.** There are four cases, to recognise in this order: empty folder (no file outside `.git`); `docs/agents/harness.md` present (0.2 rerun); `docs/agents/jalon.md` present without `harness.md` (0.1 project); otherwise, an existing project without Izanagi. Without a git repository, propose `git init -b main`.
  2. **Interview** (empty folder only), according to `references/interview.md`. **Existing project**: detect the components (`Cargo.toml`, `package.json`, `pyproject.toml` at the root and one level below) and only ask for the type. **0.1 project**: components by detection, systems worked out from `ci.yml`, other values taken from `jalon.md`.
  3. **Stack and creation** (empty folder): recommend the stack with a one-sentence justification, wait for the choice, check the tools (install command and approval before any run, D5), run the creation tool, then add the tools and scripts listed in `interview.md`. Propose `gh repo create <name> --private --source . --remote origin` and only run it with approval.
  4. **Values**: 0.1's table, plus `composant` (repeatable), `systemes`, `type` and `couches`, taken from the type's sheet. A 0.2 rerun takes everything from `harness.md` and `jalon.md` without asking anything.
  5. **Set up**: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/install.sh" <root> <values file>`.
  6. **Write the `À ÉCRIRE` sections**: for each `à écrire` line of the output, fill the `check.sh` section and the CI install according to `references/verification-contract.md`.
  7. **Check**: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/check-contract.sh" <root>`, fix each gap and run again until `contrat : respecté`. Then run `scripts/check.sh --host` once, and report a failure without hiding it.
  8. **Gaps**: take section 4 of 0.1. For a 0.1 project, present `check.sh` and `ci.yml` as `différent` as the 0.2 template update, and offer to take them with approval (D19).
  9. **Enable**: take section 5 of 0.1, including `scripts/dev.sh` for the executable bit.
  10. **Report and next steps**: created, identical and different files; missing prerequisites. Then the ordered list of D15, each step with its exact command, skipping those already done. Offer to run the first step that needs no approval.
- [ ] **Step 2:** `claude plugin validate .` passes.
- [ ] **Step 3:** Commit `feat(init): entretien de départ, choix de la pile, harnais générique`.

### Task 8: README and version

**Files:**
- Modify: `README.md`, `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`

- [ ] **Step 1:** README: describe the new `init` (empty folder, existing project, rerun) and the reference stacks, point to the contract for the other stacks, cite `scripts/check.sh --clean`, remove 0.1's "Piles" paragraph and the Rust/WSL line, remove from the roadmap what 0.2 ships. In "Contribuer", the test command becomes `bash tests/install.sh && bash tests/check-contract.sh`.
- [ ] **Step 2:** `plugin.json`: version `0.2.0`, keywords `["workflow", "jalon", "revue", "harnais"]`, a description that says `init` starts a project in any stack.
- [ ] **Step 3:** `claude plugin validate .` passes, and both test scripts pass.
- [ ] **Step 4:** Commit `chore: 0.2.0`.

### Task 9: Reception (manual)

No code. Each scenario is played in a scratchpad folder, with the plugin loaded from this worktree (`claude plugin marketplace add <worktree path>`).

- [ ] **Step 1: 0.1 project.** Set up a project with the `pose.sh` of the `v0.1.1` tag (`git show v0.1.1:scripts/pose.sh`), then run `/izanagi:init`. Expected: only `scripts/check.sh` and `ci.yml` are `différent`, `harness.md` is `créé`, and only the type is asked.
- [ ] **Step 2: Rust CLI** from an empty folder. Expected: `cargo init`, `contrat : respecté`, `scripts/check.sh` passes on Windows then WSL. Then delete a test file, run `scripts/check.sh` again and check that it is no longer in `~/.cache/<project>-wsl`. Finally run `scripts/check.sh --clean`.
- [ ] **Step 3: front end and API in TypeScript** from an empty folder. Expected: two components, `scripts/dev.sh` starts both, and `check.sh` passes on both systems.
- [ ] **Step 4: data tool in Python** from an empty folder. Expected: `uv init`, ruff and pytest added, `check.sh` passes.
- [ ] **Step 5:** note each defect found. Fix it in the task concerned, with a test if the fix touches a script, then replay the scenario.
