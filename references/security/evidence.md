# Evidence bar of a security finding

Read first by `reviewer-security`, `security-hunter` and `security-verifier`. It sets what a security finding must show before anyone acts on it. The vulnerability classes come from the type sheets (`references/types/<type>.md`) and the domain files (`references/security/domains/<name>.md`). Adapted from `cloudflare/security-audit-skill` (`references/security/NOTICE.md`).

## What a finding names

A finding is a concrete path by which an actor gets what it should not. It names six things:

1. The lower-trust principal: who acts, and what they can already do (an anonymous visitor, a signed-in user of another tenant, a file a user uploads, a pull request from a fork, a model's output).
2. The input or action it controls: the value, request, file, field or state change it sends.
3. The control meant to stop it: the check, the binding, the isolation or the limit that should reject the input.
4. The boundary crossed: where the input passes that control, or where the control is missing.
5. The principal or resource affected: whose data, which process, which shared service.
6. The concrete result: read, write, execute, impersonate, or deny a shared service. Name the smallest result the source proves, not a stronger one.

A record writes them in its `Trace`, `Principal`, `Boundary` and `Result` lines. `Trace` lists `path:line` entries, from the entry point the principal reaches to the sink. `Trace` is one line of entries separated by `, `. Each entry is `path:line` or `path:first-last` (`src/auth.rs:22-28`), with the path relative to the repository root and repeated in each entry, even for the same file: no bare `:133`, no backticks, no words. What each line does goes in the `Result` or in your notes, never in the `Trace`. `audit.sh check` rejects any other form. `Principal` holds the first two points, `Boundary` the third and the fourth, `Result` the fifth and the sixth.

Before a candidate goes further, reconstruct the strongest control on its path that the source shows: validation, identity, authorization, normalization, framework defaults, containment. If that control stops the input, there is no finding.

A fact the repository does not show (a proxy, a provider setting, a deployed configuration, a browser header, an identity policy) is neither assumed present nor assumed absent. When such a fact decides the outcome, the candidate is `to validate`, with the missing fact named.

## What is not a finding

- A missing best practice with no principal or resource affected. It is not reported.
- A missing second layer when a first layer already stops the attack. It is a hardening note, reported as a Nit at most.
- The same principal acting on its own data or with its own authority. There is no boundary crossed.
- A result stronger than the source proves: a crash presented as code execution, a slow request presented as a denial of a shared service, a disclosure of public data presented as a leak.

## Verdicts

A security finding ends in one of three verdicts:

- `confirmed`: the trace is complete from the entry point to the sink, the result is concrete, and no control visible in the source stops it.
- `to validate`: one fact outside the repository decides the outcome. The record names that fact in its `Missing fact` line and, in its `Check` line, the safe check that settles it: a test the owner runs locally, a setting the owner reads. A `to validate` finding has no severity.
- `rejected`: the source disproves the candidate. The record gives the reason: the control that stops it, the line that shows the input cannot reach the sink.

A candidate that the source disproves is `rejected`, not `to validate`.

## Severity

Only a `confirmed` finding gets a severity. The severity cannot exceed the result the source proves.

- `critical`: an unauthenticated actor gets code execution, access to the whole data store, or takeover of any account.
- `high`: an actor fully defeats an explicit security control, with real consequences: authentication bypass, read or write across tenants, a stored script that runs for other users, code execution by an authenticated actor, an unauthenticated stop of a shared service.
- `medium`: a real boundary is crossed, with a limited reach, uncommon conditions, or consequences confined to a narrow set of resources.
- `low`: non-secret internals are disclosed, or the effect asks a sustained effort for a small gain.

Between `high` and `medium`, ask: does the result fully defeat an explicit control for an action with real consequences, or only weaken it? If you cannot name the concrete damage, the severity is lower than it feels.
