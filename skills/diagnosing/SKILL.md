---
name: diagnosing
description: Diagnosis of a hard bug or a performance regression in an Izanagi project, from a reproduction loop that goes red to the regression test. Loaded when a test breaks with no obvious cause, a behaviour is wrong or a slowdown appears.
user-invocable: false
---

# Diagnosing

A six-phase method for a hard bug. You only skip a phase by saying why.

Before reading the code, read `CONTEXT.md` if it exists, to picture the modules involved, and the spec decisions that touch the area.

**Language.** Speak to the user and write the commit messages in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing.

## Masking secrets

This skill makes you show commands, outputs and captures. First mask every secret: write `<MASKED>` in its place. Build your loops with environment variables, so the credential stays in the environment and not in what you show. A capture contains authentication headers: only quote the lines that carry the signal.

If the masked output is not enough to diagnose, say so and ask the user.

## Phase 1: build a feedback loop

Everything else depends on it. If you have a pass or fail signal that goes red on this exact bug, you will find the cause: bisection, hypotheses and instrumentation only consume that signal. Without it, reading the code will not save you. Put the largest share of your effort here.

The ways to build one, to try in this order:

1. A failing test, at the seam that reaches the bug.
2. A `curl` script against a running development server.
3. A CLI call with a fixed input, whose output you compare to a known good output.
4. A headless browser script (Playwright) that drives the screen and checks the DOM, the console or the network.
5. Replaying a captured trace: a real request or a real event log, saved to disk and replayed into the isolated code path.
6. Throwaway scaffolding: a minimal subset of the system that exercises the bug's path through a single function call.
7. A random-input loop, if the bug is "the output is sometimes wrong": run a thousand inputs and look for the failure mode.
8. A bisection: if the bug appeared between two known states (commit, dataset, version), automate the check for `git bisect run`.
9. A differential loop: the same input into the old and the new version, or into two configurations, then compare the outputs.
10. As a last resort, the user in the loop. If a human action is needed, write numbered steps for them, ask them to replay them and paste what they see, and keep the same steps from one try to the next.

### Tightening the loop

Once you have the loop, tighten it:

- **Faster**: cache the setup, skip the unrelated initialisation, reduce the scope of the test.
- **Sharper**: check the precise symptom, not "it did not crash".
- **More deterministic**: freeze the time, fix the random seed, isolate the file system, cut the network.

A flaky thirty-second loop is barely better than no loop. A deterministic two-second loop is enough.

### Non-deterministic bug

The goal is not a clean reproduction, but a higher reproduction rate. Repeat the trigger a hundred times, run in parallel, add load, narrow the timing windows, inject waits. A bug that shows one time in two can be diagnosed. A bug that shows one time in a hundred cannot: raise the rate.

### When no loop is possible

Stop and say so. List what you tried. Ask the user for access to the environment that reproduces the bug, a masked capture (HAR file, log excerpt, timestamped screen recording), or permission to add temporary instrumentation. Do not move on to hypotheses without a loop.

### End criterion

Phase 1 is done when you can name a single command, which you have already run at least once and whose call and output you show, and which is:

- **able to go red**: it exercises the bug's real path and checks the user's exact symptom, so it is red on this bug and green once the bug is fixed;
- **deterministic**: the same verdict on every run, or a high and fixed reproduction rate for a flaky bug;
- **fast**: seconds, not minutes;
- **runnable without anyone**, except in case 10.

If you catch yourself reading the code to build a theory before this command exists, stop. Jumping to a hypothesis is the mistake this skill prevents.

## Phase 2: reproduce and reduce

Run the loop and watch it go red. Check three points:

- The loop produces the failure the user described, not another nearby failure. A wrong bug gives a wrong fix.
- The failure reproduces over several runs.
- You noted the exact symptom (error message, wrong output, duration), to check later that the fix handles it.

Then reduce the reproduction to the smallest scenario that stays red. Remove inputs, callers, configuration, data and steps one by one, running the loop again after each removal. The reduction is done when removing any remaining element makes the loop go green.

A reduced reproduction leaves fewer suspects for phase 3 and becomes the regression test of phase 5. Do not continue before reproducing and reducing.

## Phase 3: hypotheses

Write three to five ranked hypotheses before testing one. A single hypothesis anchors you to the first plausible idea.

Each hypothesis says what it predicts: "If <X> is the cause, then <changing Y> makes the bug disappear, or <changing Z> makes it worse." A hypothesis without a prediction gets sharpened or dropped.

Show the ranked list to the user before testing. They often know something that re-ranks it ("we just deployed a change to the third one") or what they already ruled out. Do not wait for their answer to move on: follow your ranking if they are absent.

## Phase 4: instrument

Each probe matches a prediction of phase 3. Change a single variable at a time.

Prefer, in this order:

1. a debugger or an interactive console, if the environment allows it. A breakpoint is worth ten logs;
2. targeted logs at the boundaries that tell the hypotheses apart.

Never log everything to search afterwards.

Mark each diagnostic log with a unique prefix, for example `[DEBUG-a4f2]`. The final cleanup is then a single search.

**Performance.** For a performance regression, logs rarely help. First establish a reference measurement (benchmark, profiler, query plan), then bisect. Measure before fixing.

## Phase 5: regression test and fix

Write the regression test before the fix, provided a correct seam exists.

A correct seam is a seam where the test exercises the bug's real pattern, as it happens at the call site. If the only available seam is too narrow, for example a single-caller test when the bug needs several callers, a regression test there gives false confidence.

If no correct seam exists, that is a result of the diagnosis. Note it: the architecture prevents pinning this bug with a test, and the user must know.

If a correct seam exists:

1. Turn the reduced reproduction into a failing test at that seam (`izanagi:tdd`).
2. See it fail.
3. Apply the fix.
4. See it pass.
5. Run the phase 1 loop again on the original, unreduced scenario.

## Phase 6: cleanup

Before saying it is done, check that:

- the original reproduction no longer reproduces, phase 1 loop run again;
- the regression test passes, or the lack of a seam is noted;
- all the `[DEBUG-...]` instrumentation is removed, with a search of the prefix as proof;
- the throwaway scaffolding is deleted;
- the commit message or the PR says which hypothesis was the right one.
