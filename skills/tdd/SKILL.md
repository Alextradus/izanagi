---
name: tdd
description: Rules of test-driven development in an Izanagi project, one red then green cycle at a time, at the seams agreed in the plan. Loaded by the implementer of a task and by a fix.
user-invocable: false
---

# TDD

TDD is the red then green loop. This skill says what a good test is, where tests go, the anti-patterns and the rules of the loop. Each section applies to every cycle: consult them before and during the loop, not after.

Before writing a test, read `CONTEXT.md` if it exists, so that the test names and the vocabulary of the interfaces are the domain's. Follow the spec decisions that touch the work area.

**Language.** Test names, comments and commit messages follow the `language` key of `.izanagi/config.env` (`en` when missing), unless the project's existing code uses another language for identifiers.

## A good test

A test checks a behaviour through a public interface, never an implementation detail. The code can change entirely without the test changing. A good test reads like a requirement: "the user can check out a valid basket" says which capability exists, and survives a rewrite because it ignores the internal structure.

The examples are in [tests.md](tests.md), the mocking rules in [mocking.md](mocking.md).

## Seams: where tests go

A **seam** is the public boundary where you test: the interface where you observe the behaviour without looking inside. A test lives at a seam, never against the inside of a module.

**Test only at the agreed seams.** The plan lists the seams the user approved, and your task names its own. Write no test elsewhere. Nobody can test everything: the agreed seams direct the effort to the critical paths and the hard logic.

If your task names no seam, the tests it cites stand in for them. If it cites neither seam nor test, stop and ask.

If the work shows that an agreed seam cannot observe the requested behaviour, do not move it on your own. Report it: choosing a seam is the user's call.

## Layers

A project has three test layers. Each is defined by what the test crosses, not by the tool.

- **Unit.** The test stays in the process, without network, disk or database. It targets a module or a public function.
- **Integration.** The test targets the component with its real dependencies (test database, file system, local HTTP), called through its code interface or its routes.
- **Functional.** The test targets the product as the user touches it (binary run, HTTP service run, browser), without access to the inside. Others call this e2e.

A test goes at its seam's layer, in that layer's folder. The plan gives the layer of each seam, and `harness.md` gives the folder and the command in the lines `- couche : <component> | <layer> | <folder> | <command>`. By default:

- Rust: `#[cfg(test)]` for unit, `tests/` for integration, `tests/fonctionnel_*.rs` with the `fonctionnel` feature for functional.
- TypeScript: one Vitest project per layer, and `tests/fonctionnels` for functional (Playwright for a front end).
- Python: `tests/unitaires`, `tests/integration` and `tests/fonctionnels`.

Do not put an integration test in the unit test folder so it runs faster. If the plan's layer does not suit the seam, report it as for a seam: the layer is the user's call.

## Double loop

When the task carries the acceptance scenario of its slice (the plan's `**Acceptance:**` line), the loop has two levels.

1. Write the scenario first, at the functional layer.
2. Run it with the full verification, `bash scripts/check.sh --full`, because the ordinary verification does not run the functional layer. It must fail for the expected reason: the behaviour is missing, not a setup or command error.
3. Do the red then green cycles of the lower layers, seam by seam, as usual.
4. Run the scenario again at the end of the slice. It must pass. If it still fails, a seam is missing: go back to the lower cycles, do not change the scenario.

A task that does not carry the scenario follows the simple loop, with `bash scripts/check.sh`.

## Properties

A property test states a rule that holds for every input of a domain, and the library generates the inputs. Prefer it to examples in these cases:

- an invariant (sorting keeps the length, a total never goes negative);
- a round trip (`decode(encode(x)) == x`);
- a parser, which receives inputs you do not imagine;
- a computation over a wide domain, where a few examples leave holes.

Keep examples for a precise behaviour whose expected value comes from the spec. A property does not recompute the result the way the code does: that is the tautological test.

The library depends on the stack: `proptest` in Rust, `fast-check` in TypeScript, `hypothesis` in Python. `init` does not install it. Add it at the first need, as a development dependency, in the commit of the first property test.

## Anti-patterns

- **Test coupled to the implementation.** It mocks an internal collaborator, tests a private method or checks through a side channel, for example by querying the database instead of going through the interface. The sign: the test breaks during a refactor although the behaviour did not change.
- **Tautological test.** The assertion recomputes the expected value the way the code computes it (`expect(add(a, b)).toBe(a + b)`, a snapshot derived by hand the same way). The test passes by construction and can never contradict the code. An expected value comes from an independent source: a known literal, an example computed by hand, the spec.
- **Horizontal slicing.** Writing all the tests, then all the code. Tests written in bulk check an imagined behaviour, and they freeze the structure of the tests before you understand the implementation. Work in cycles: one test, its implementation, then the next test, which the previous cycle helps you choose.

## Rules of the loop

- **Red before green.** First write the failing test, run it and read the failure: it must fail for the expected reason. Then write the minimal code that makes it pass. Do not anticipate the next tests.
- **One cycle at a time.** One seam, one test, one minimal implementation per cycle.
- **No refactoring in the loop.** Refactoring belongs to the review (`izanagi:review`), not to the red then green cycle.
- **A red test is not worked around.** You do not delete a test, mark it as skipped or weaken its assertion so it passes. If a test breaks with no obvious cause, stop the loop and report it: the diagnosis goes through `izanagi:diagnosing`.
