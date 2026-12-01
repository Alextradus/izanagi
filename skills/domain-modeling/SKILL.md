---
name: domain-modeling
description: Build and sharpen a project's domain vocabulary during a framing. Keeps `CONTEXT.md` up to date term by term and carries the decisions into the spec.
user-invocable: false
---

# Domain modeling

You build the domain model while the user and you frame a piece of work. This skill is for when the model changes: you challenge a term, you invent an edge case, and you write the glossary and the decisions as they settle. Reading `CONTEXT.md` to use the right vocabulary does not need this skill.

**Language.** Write `CONTEXT.md`, the decisions and your questions in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing.

## Files

The project has a single context and two files:

- `CONTEXT.md` at the root is the glossary.
- The spec, at the path of the `spec` key of `.izanagi/config.env`, receives the decisions.

The project has no `docs/adr/`. `docs/agents/domain.md` describes this layout for the other skills.

Create `CONTEXT.md` when the first term is settled, not before.

## During the interview

**Check against the glossary.** When the user uses a term in a sense that `CONTEXT.md` contradicts, say so at once: "The glossary defines cancellation as X, and you seem to mean Y. Which one?"

**Sharpen a fuzzy term.** When a term is vague or carries two senses, propose a canonical term: "When you say account, do you mean the Customer or the User? They are two notions."

**Test with scenarios.** When you discuss the relations between two notions, invent precise scenarios that aim at the edge cases and force you to say where the boundary between them lies.

**Cross-check with the code.** When the user states a behaviour, check that the code says the same. If it contradicts, show it: "The code cancels a whole Order, and you just said a partial cancellation exists. Which is right?"

## Writing the glossary

As soon as a term is settled, write it in `CONTEXT.md`. Do not keep terms for the end.

`CONTEXT.md` has this shape (headings in the project's language):

```md
# {Context name}

{One or two sentences: what this context is and why it exists.}

## Language

**Order**:
{One or two sentences that define the term.}
_Avoid_: purchase, transaction

**Invoice**:
A payment request sent to a customer after delivery.
_Avoid_: bill, payment request
```

Its rules:

- **Choose.** When several words name the same notion, keep the best and list the others under `_Avoid_`.
- **Define briefly.** Two sentences at most. The definition says what the notion is for the user, not what it does in the code.
- **Only the project's terms.** A general programming notion (timeout, error type, utility) does not go in, even if the project uses it everywhere.
- **No implementation detail.** `CONTEXT.md` is a glossary. It is neither a spec, a draft nor a decision log.
- **Group the terms** under subheadings when families appear. A flat list is fine as long as the terms form a single set.

## Writing a decision

A settled decision goes to the place named by the `decisions` key of `.izanagi/config.env`, with its date, then into the section of the spec it touches. Write the decision itself and its reason in one sentence when it is not obvious.

When a decision is at once hard to undo, surprising to a future reader and the result of a real trade-off between several options, also write the options set aside and why. If the project has a vault, this decision gets its note there (`docs/agents/vault.md`).
