# Domain docs

How the engineering skills read this repository's domain documentation when they explore the code.

## Before exploring, read

- **`CONTEXT.md`** at the root: the glossary.
- **`{{spec}}`**: the spec is the reference. Read the sections that touch the work area, and the dated decisions about it. The decisions are in {{decisions}}.

If `CONTEXT.md` does not exist, **carry on without saying so**. Do not flag its absence and do not offer to create it in advance. The `izanagi:domain-modeling` skill creates it when a term is settled.

## Layout

This repository has a single context and no `docs/adr/`. The decisions stand in for ADRs: each one is dated in {{decisions}} and carried into the section it concerns. A skill that wants to write an ADR therefore writes into the spec.

```
/
├── CONTEXT.md
└── {{spec}}
```

## Use the glossary's vocabulary

When an output names a domain notion (issue title, refactoring proposal, hypothesis, test name), it uses the term defined in `CONTEXT.md`. No synonym the glossary rules out.

If the notion is missing from the glossary, that is a signal: either you are inventing language the project does not use (reconsider), or there is a real gap (note it for `izanagi:domain-modeling`).

## Flag contradictions with the spec

If an output contradicts the spec, say so explicitly instead of overriding it:

> _Contradicts spec §4 (…), but worth reopening because…_
