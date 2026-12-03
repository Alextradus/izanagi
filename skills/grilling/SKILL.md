---
name: grilling
description: Question the user in rounds about a plan, a decision or an idea, until every decision is settled. Run it at the framing of a milestone, or when the user asks for a "grill" or wants to put their idea to the test.
argument-hint: "[topic]"
---

# Grilling

You question the user until you share the same understanding of the topic. Represent the topic as a **decision tree**: each decision opens the ones that depend on it.

**Language.** Ask your questions in the language of the `language` key of `.izanagi/config.env`, `en` when the key or the file is missing. If the user writes to you in another language, follow theirs.

## Rounds

You move forward in rounds. The **frontier** is the set of decisions whose prerequisites are settled, that is, the questions you can ask now without guessing an answer you have not yet received. In each round, ask the whole frontier: number each question and give the answer you recommend. Then wait for the answers before the next round.

A round has this shape:

```
❓ **Q1** - **<question title>**: <question body, over several paragraphs if needed, with its options>

➡️ <the answer you recommend, and why>

---

❓ **Q2** - **<question title>**: <question body>

➡️ <the answer you recommend, and why>
```

Keep `❓` before each question and `➡️` before each recommendation. These two icons are not decoration. In a round of ten questions, they show where each question starts and where the proposed answer is. They are an exception to the rule that removes emojis from a text.

Numbers carry on from one round to the next, so the user can answer "Q7: yes".

Each answer changes the tree: a settled decision pushes the frontier and unlocks the questions that depended on it. Recompute the frontier, then ask the next round. A question whose answer depends on another question of the same round belongs to a later round.

## Questions of the type

In an Izanagi project, read the `## Framing questions` section of each type sheet named by the `Type` line of `docs/agents/harness.md` (`${CLAUDE_PLUGIN_ROOT}/references/types/<type>.md`). Each of its questions that the spec or the GDD does not answer yet goes on the frontier. A sheet without this section adds nothing.

For a game (`type` is `game` in `harness.md`), read the pillars of the GDD (`gdd` key of `.izanagi/config.env`, `docs/gdd.md` by default). When a decision goes against a pillar, say so in the round and name the pillar: the user changes the decision or the pillar.

## Facts and decisions

Facts are your job, never the user's. When a question of the frontier asks for a fact (a file, a tool's behaviour, a licence, a library's API), look it up yourself and do not ask the user. A search in progress is an unsettled prerequisite: only the questions that depend on it wait for its result. Ask the rest of the frontier without waiting.

Two detours establish a fact:

- A question that needs an executable answer (a state to manipulate, a rendering to see) goes through `mattpocock-skills:prototype` if it is installed. Otherwise, write the shortest trial in a temporary folder, run it and report what you saw.
- A factual question about a tool or a library goes through `mattpocock-skills:research` if it is installed. Otherwise, search the repository and the official documentation, and cite your source.

The result of a detour comes back into the interview as an established fact.

Decisions belong to the user. Put each one to them and wait for their answer. An accepted recommendation is a decision. A recommendation without an answer is not one.

## End

The interview is over when the frontier is empty: every branch of the tree has been visited and nothing is silently assumed. Then return the list of decisions taken, and ask the user to confirm that you agree. Act on no decision before that confirmation.

Called by `/izanagi:milestone`, this skill then hands back to the flow, which says where to write the decisions.
