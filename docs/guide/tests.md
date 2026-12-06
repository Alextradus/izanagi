# Tests

[Guide](README.md) · [Getting started](getting-started.md) · [Flows](flows.md) · [Tests](tests.md) · [Guardrails](guardrails.md) · [Release](release.md)

Each project set up by Izanagi has a verification, `scripts/check.sh`, which runs the format, the lint and the tests layer by layer. The flows run it at each step, so do the pre-push hook and the implementer's stop hook, and the CI runs it again on each target system.

## Test layers

A project has three test layers, defined by what the test goes through:

- the unit layer tests a module or a function in the process, without network, disk or database;
- the integration layer tests the component with its real dependencies (test database, file system, local HTTP), through its code interface or its routes;
- the functional layer tests the product as the user touches it: the launched binary, the launched HTTP service, or the browser with Playwright.

The layers are separated by folder:

| Stack | Unit | Integration | Functional |
|---|---|---|---|
| Rust | `#[cfg(test)]` modules of `src/` | `tests/*.rs` | `tests/functional_*.rs`, with the `functional` feature |
| TypeScript | Vitest project `unit` | Vitest project `integration` | `npm run test:functional`, Vitest or Playwright |
| Python | `tests/unit/` | `tests/integration/` | `tests/functional/` |

`scripts/check.sh` runs the unit and integration layers of each component. `scripts/check.sh --full` also runs the functional layers, then the project's functional entry, a scenario that goes through several components. Each layer is a step announced as `-- <component>: <layer>`. The pre-push hook and the implementer's stop hook run the short version. The pre-push hook skips it when the push sends no code: every reference deleted, or a tag whose commit a remote-tracking branch of that remote already contains. The end of each slice, `task` and `fix` before their review, and the CI run `--full`.

The CI runs `bash scripts/check.sh --host --full` on each target system. The Playwright tests only run there on `ubuntu-latest`. Its `coverage` job, on `ubuntu-latest` only, runs the full verification again with coverage measurement (`cargo llvm-cov`, `vitest --coverage`, `pytest-cov`) and writes each component's rate into the job summary. It has no threshold and never fails the pull request.

Each sheet of `references/types/` says what each layer tests for its application type, or that a layer does not apply. `init` only declares the layers that make sense for the type, and writes a first test in each. For a game, the functional layer runs the binary through its inputs outside play (`--version`, a file passed as an argument); actual play stays with the manual test.

## The double loop

A slice that changes a visible behaviour carries in the plan an `**Acceptance:**` line, a scenario written at the functional layer. The `tdd` skill has it written first and seen failing. Then come the red, green, refactor cycles of the unit and integration layers, until the scenario passes at the end of the slice. That is the double loop: the outer loop says when the slice is finished, the inner loop moves the code forward.

In a game, a slice whose behaviour can only be seen by playing carries a `**Playtest:**` line instead: the actions to perform and the feedback expected for each, taken from the GDD. The targeted test goes through it with you, by hand. [Games](games.md#the-game-design-document) describes it.

A slice does not have this line when the project has no functional layer, or when the behaviour can only be seen through a path this layer does not go through (actual play in a game). The plan then says why, and the manual test takes its place.

The `reviewer-spec` reviewer checks that each test is at the layer its seam asks for. A test slipped into the wrong layer is an Important finding.

## Mutation testing

The plugin's `scripts/mutation.sh` mutates the code of the diff and lists the mutants that the tests of the unit and integration layers let survive, with `cargo-mutants`, Stryker or `mutmut` depending on the stack. The pass runs before the milestone review, and before the review of `task` and `fix` at the high risk level only. `reviewer-standards` classifies each survivor: Important if it touches an agreed seam, Minor otherwise. The pass never fails the verification or the CI.

Two keys of `.izanagi/config.env` set it. `mutation=yes` turns it on, and `init` writes it when every component's stack has a template. `init` also checks the tool, gives its install command and installs it with your agreement; if you refuse, it writes `mutation=no`. `mutation_timeout` bounds its duration, in minutes (15 by default). Its report names what was not mutated, for lack of a tool or of time. `/izanagi:doctor` checks each stack's tool and gives its install command.

## Rules per language

`docs/CODING_STANDARDS.md` holds the rules common to every language. Each language of the components has its `docs/standards/<language>.md` file, for the project's own rules. The plugin holds general rules for Rust, TypeScript and Python, in `references/languages/`. The reviewer and the implementer read both. An `Exclude: R<n>, because <reason>` line in the project's file turns off a rule of the plugin.

`/izanagi:retro` files a rule valid outside the project under `## For the plugin`, and `/izanagi:contribute` proposes it to the plugin as a pull request.

Since the main branch no longer receives direct pushes, a milestone goes through pull requests from start to end: the framing and the plan on a `milestone/<name>-framing` branch, then the milestone itself.
