# Starting interview

Read by `init` on an empty folder. It asks about ten questions at most, in two AskUserQuestion calls at most. The project's spec is not written here: it comes at the framing of the first milestone.

## Language first

Before the interview, ask in one short question which language the user wants Izanagi to speak and write in (the `language` key, an ISO 639-1 code), and propose the language of their first message. From that answer on, ask every question and write every file in that language.

Then ask the team question: "Will other people take slices of milestones in this project, each from their own machine?" Yes gives `team=group`, no gives `team=solo`.

## Questions

First call, the need:

- the problem to solve;
- the application type (see `references/types/`);
- the users and their devices;
- the constraints: performance, offline, hosting, budget.

Second call, the technique:

- the languages the user knows or wants to learn;
- the target systems (Windows and Linux through WSL are proposed by default, macOS as an option);
- the project name, and whether `init` creates the GitHub repository (private by default);
- for an api or a web front end, the command that deploys a tag, which the user can leave undecided;
- for a game, the engine (see below);
- with several components, the one that carries the project's version;
- the security domains, proposed from the type sheet's `Domains:` line, `supply-chain`, and `llm-agents` when the project calls a model (section 2 of `init`, "Security domains").

Do not ask again a question whose answer is already in the user's message.

## The engine of a game

For the `game` type only, ask for the engine among the sheets of `references/engines/` (`godot`, `bevy`, `phaser`, `unity`, `unreal`) and `none`, a home-made engine. Recommend one from the languages the user knows and the platforms of the game, and say what each costs: Godot, Bevy and Phaser have tested stacks; Unity and Unreal have a sheet only, and the project writes its `# TO WRITE` section from it. The answer goes in the value `engine=<identifier>`. Other types get no engine question and no `engine=` line.

The engine gives the component's stack: `godot` gives `godot`, `bevy` gives `rust`, `phaser` gives `typescript`, `unity` gives `unity`, `unreal` gives `unreal`. With `none`, choose the stack as below. With `phaser`, the functional layer uses Playwright: write `browser=yes`, and ask the deployment question as for a web front end. Read the engine's sheet before creating the project: it gives the verification commands, the export and the prerequisites.

## Choosing the stack

Recommend a stack and justify it in one or two sentences. The user decides. The criteria, by weight:

1. The languages the user knows or wants to learn.
2. The application type: a web front end calls for TypeScript, a CLI or a system tool suits Rust, a data or ML tool suits Python.
3. The targeted platforms. A mobile app or a game often imposes the engine or the SDK.
4. The constraints: performance, offline, binary size.

The reference stacks (Rust, TypeScript with npm, Python with uv) have tested templates. A stack outside these three is allowed. The verification contract (`references/verification-contract.md`) then governs it: the `# TO WRITE` section is filled with the stack's official commands.

## Creating the project

`init` runs the official tool after the user agrees, in the component's folder.

| Stack | Command |
|---|---|
| Rust | `cargo init` |
| TypeScript, front end | `npm create vite@latest . -- --template <react-ts\|vue-ts\|svelte-ts\|vanilla-ts>` |
| TypeScript, API | `npm init -y`, then `typescript`, `tsx` and a framework of choice |
| Python | `uv init` |
| Godot | no creation command: `init` writes the files of the `**Godot.**` paragraph below |

## What `init` adds after creation

- **TypeScript.** `prettier`, `vitest` and `@vitest/coverage-v8` as development dependencies. The CI `coverage` job runs `vitest --coverage`, which needs `@vitest/coverage-v8`. In `package.json`, the scripts `format:check` (`prettier --check .`), `lint`, `test` (`vitest run`) and one script per declared layer: `test:unit` (`vitest run --project unit`), `test:integration` (`vitest run --project integration`) and `test:functional` (`vitest run --project functional`, or `playwright test` when the functional layer uses Playwright). The Vitest configuration (`vitest.config.ts`, or `vite.config.ts` for a Vite front end) declares in `test.projects` one project named per declared layer: `unit` with `include: ['src/**/*.test.ts']`, `integration` with `include: ['tests/integration/**/*.test.ts']`, `functional` with `include: ['tests/functional/**/*.test.ts']`. For a front end, add the `.tsx` extension to the patterns, and the `integration` project takes `environment: 'jsdom'`, with `jsdom` and the framework's Testing Library (`@testing-library/react`, `@testing-library/vue`, `@testing-library/svelte`) as development dependencies. When the functional layer uses Playwright, add `@playwright/test` and a `playwright.config.ts` whose `testDir` is `tests/functional` and whose `webServer` runs `npm run dev`. If the creation template already has a `lint` script (Vite provides `oxlint`), keep it. Otherwise, add `eslint` with `typescript-eslint` and an `eslint.config.js`. Write a `.prettierrc.json` containing `{ "endOfLine": "auto" }`: with `core.autocrlf`, a Windows clone receives CRLF line endings, which prettier refuses by default. `package-lock.json` must exist and be committed, because the verification runs `npm ci`.
- **Python.** `ruff` and `pytest` as development dependencies (`uv add --dev ruff pytest`). One folder per declared layer: `tests/unit/`, `tests/integration/` and `tests/functional/`. The verification runs `pytest` on each. Two test files in different folders do not share a name: without `__init__.py`, pytest refuses that duplicate in its default import mode. `uv.lock` must be committed.
- **Godot.** Godot has no command that creates a project, so `init` writes it, in GDScript. `project.godot` holds `config/name`, `config/version="0.1.0"` (the version file) and `run/main_scene` under `[application]`, and the main scene `main.tscn` with its script `main.gd`. `.godot-version` holds the installed version, from `godot --version` (`4.7.2.stable.official.<hash>` gives `4.7.2`). With the user's agreement, `init` downloads the GUT version that `bash "${CLAUDE_PLUGIN_ROOT}/scripts/game.sh" gut <the version of .godot-version>` prints, from `https://github.com/bitwes/Gut/archive/refs/tags/v<GUT version>.zip`, and copies its `addons/gut/` folder into `addons/gut/`: GUT has no lock file, the committed copy stands in for it. Each GUT version runs on some Godot versions only (the "GUT versions" table of `references/engines/godot.md`). When `game.sh gut` fails, the Godot version is not in the table: tell the user, and pick the GUT version with them from GUT's own table. One folder per declared layer: `test/unit/`, `test/integration/` and `test/functional/`, each test a `test_*.gd` file that extends `GutTest`. The main script reads `OS.get_cmdline_user_args()`: with `--version`, it prints `ProjectSettings.get_setting("application/config/version")` and quits before any window. The first functional test runs the game through `OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--", "--version"], output)` and checks the exit code and the printed version. `.gitignore` gets `.godot/`, the import cache. `install.sh` writes `export_presets.cfg`, with a Linux and a Windows preset for those target systems: commit it with the project, since the release exports its presets. A macOS target needs its preset made in the editor.
- **Rust.** `cargo fmt`, `clippy` and `cargo test` are already there. The unit layer lives in the `#[cfg(test)]` modules, the integration layer in `tests/<name>.rs`. A test in `tests/` only imports the package's library: for a binary, put the logic in `src/lib.rs`. For a functional layer, add to `Cargo.toml` the feature `functional = []` in `[features]`, and one `[[test]]` entry per file `tests/functional_<name>.rs`, with `name = "functional_<name>"`, `path = "tests/functional_<name>.rs"` and `required-features = ["functional"]`. For a cli or a game, add `assert_cmd` as a development dependency (`cargo add --dev assert_cmd`). `Cargo.lock` must be committed.
- **Other stack.** The format, lint and test tools chosen to fill the `# TO WRITE` section, with one command per declared layer.
- **Any stack, `.gitignore`.** The root `.gitignore` ignores `node_modules/`, `.venv/`, `target/` and `dist/`. `init` adds the missing lines, without removing any. In an existing git repository, `cargo init <folder>` and `npm init -y` do not write a `.gitignore`, and the WSL copy of `check.sh` takes every file that is not ignored.
- **Any stack, first test.** A first real test per declared layer of each component, in the layer's folder, that asserts a result of the created code. For the unit and integration layers, it calls a function of the example or imports the package. For the functional layer, it runs `--help` for a cli and checks the exit code, runs `--version` for a game and checks the exit code and the printed version, without a window (`init` adds this flag to the entry point if it is missing, handled before the window opens), calls a health route for an api, and loads the page for a front end. A layer step does not tolerate an empty folder: `pytest` exits with 5 when it finds no test, `vitest` with 1 when it finds no test file, and `check.sh` fails on a Rust layer without a test.

## Recording the answers

`init` writes a values file, one `key=value` line per answer, and passes it to `scripts/install.sh`.

- `language=<code>`: the language of the flows and of what they write in the project, an ISO 639-1 code (`en`, `fr`…). Without this line, the value is `en`.
- `team=<solo|group>`: whether other people take slices of milestones from their own machine. Without this line, the value is `solo`.
- `type=<identifier>`: the name of a file in `references/types/`, without `.md` (`cli`, `api`, `web-frontend`, `desktop`, `mobile`, `library`, `game`, `data-ml`, `plugin`). For a type outside the list, take the identifier of the closest sheet.
- `systems=<list>`: a subset of `linux,windows,macos`, separated by commas.
- `component=<name>|<path>|<stack>|<launch>|<layers>`: one line per component. `<name>` and `<stack>` follow `[a-z0-9-]+`. `<stack>` is `rust`, `typescript`, `python` or the name of the chosen stack (`go`, `java`), except `none`, `core`, `code`, `vault` and `multi`, which `install.sh` refuses. `<launch>` is the command that starts the component (`npm run dev`), empty if there is none. `<layers>` lists the declared layers, separated by commas, among `unit`, `integration` and `functional`. They come from the "Test layers" section of the component's type sheet: a layer marked "not applicable" is not listed. A front end gives `unit,integration,functional`, a library `unit,integration`. Empty, the field is `unit`.
- `browser=yes`: when a functional layer uses Playwright (a front end, a Phaser game). Without this line, the value is `no`.
- `engine=<identifier>`: for a game only, the name of a file in `references/engines/` without `.md`, or `none`. Without this line, a game gets `none`. `install.sh` refuses an unknown engine, and an `engine=` line for another type, with code 2.
- `functional_project=<folder>|<command>`: for a project with several components where one component's type sheet has a functional layer. It is the entry for the scenarios that cross several components (a front end and its api), run at the root after the components. With a front end, the value is `tests/functional|npx playwright test`. The root then gets a `package.json` with `@playwright/test`, its `package-lock.json`, and a `playwright.config.ts` whose `testDir` is `tests/functional` and whose `webServer` runs `bash scripts/dev.sh`. Without a front end, take the test command of a project stack that runs from the root (`uv run --project api pytest tests/functional` for a Python api in `api/`). `init` writes a first scenario in the folder.
- `manual_test=<command>`: with one component, the command the user gives, otherwise the one from the "Default manual test" section of the type sheet, taken between backticks for the component's stack. With at least two components, the value is `scripts/dev.sh` and the line is omitted.
- `test_location=<phrase>`: where the user tries things, as a phrase completing a sentence ("in a terminal", "in their browser"), taken from the "Default manual test" section of the type sheet. No default provides it.
- `deployment=<command>`: for an api, a web front end or a Phaser game, the command that deploys a tag, written by the user. It fits on one line. GitHub does not put the repository's secrets in its environment, so it writes them as `${{ secrets.NAME }}` expressions, for example `FLY_API_TOKEN=${{ secrets.FLY_API_TOKEN }} flyctl deploy`. Without this line, or if the user does not know it, the value is `to define` and `deploy.yml` is not set up. The other types do not get this question.
- `version_component=<name>`: with several components, the name of the one that carries the project's version, read by `release.yml`. Without this line, it is the first component. A name that is not a component's makes `install.sh` exit with code 1.
- `security_domains=<names>`: the security domains the user confirmed, names of `references/security/domains/` separated by commas. Without this line, the value is `supply-chain`. An unknown name makes `install.sh` exit with code 2.
- `sensitive_paths=<patterns>`: the paths whose every change calls for the deepest review, separated by commas (`db/migrations/*, src/auth/*`). Ask the user where the project's data, security, migrations and public API are. In an empty folder, the key stays empty: remind the user to fill it when those folders exist.

The other keys (`project`, `branch`, `spec`) need no question: `init` derives them.
