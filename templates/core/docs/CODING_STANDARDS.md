# Review rules

Read by the review agent, with the diff. They cover the judgements that no tool checks. What can be checked mechanically goes through `{{verification}}` and the CI. The shape of a finding (evidence, label Important, Nit or Pre-existing) comes from `/izanagi:milestone`: this file only holds the project's rules.

This file holds the rules common to every language. A rule specific to one language goes in `docs/standards/<language>.md`.

## What a bug is in {{project}}

Look for these failures first. They are the ones that cost the most once shipped.

- **Gap with the spec.** A behaviour that contradicts the spec or the milestone's plan, even if the code is clean.

<!-- Add one line per failure class specific to the project: data loss, state left half-written, difference between platforms… -->

## Tests

- **Real behaviour.** Each test asserts an observable result. A test that only runs without asserting is not a test.

## Code

<!-- The design rules the project keeps: one source for a rule, boundaries between modules, language of the messages… -->

## Out of review

Do not review these paths, even if they are in the diff: {{review_excluded}}.
