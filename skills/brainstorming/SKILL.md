---
name: brainstorming
description: Find out what the user wants and why, compare the approaches with them, then write the spec. Started by the framing of a milestone when the spec does not exist yet.
user-invocable: false
---

# Brainstorming

You build what you believe the user wants, and that belief often rests on less than you think. This skill finds out what they want and why, before writing the spec. When you know the reason, you take the decisions they do not mention the way they would.

You write no product code, create no project and install nothing before the user has approved the spec. Reading and searching are allowed.

**Language.** Speak to the user and write the spec in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing.

## Read before asking

Before your first message, read what the user cited (a note, a plan, files, the conversation) and the code it touches. Keep going until you can explain how the parts involved work today and what the change would touch. Also read `CONTEXT.md` and `docs/agents/harness.md` if they exist.

Never ask what the project or these documents already say, and do not reopen a decision already taken.

**Questions of the type.** `docs/agents/harness.md` gives the application type (the `Type` line, one or several identifiers). Read the `## Framing questions` section of each type sheet, `${CLAUDE_PLUGIN_ROOT}/references/types/<type>.md`. Cover in the conversation each of its questions that the request, the spec or the GDD does not already answer. A sheet without this section adds nothing.

**For a game** (`type` is `game` in `harness.md`), the game design document (GDD) comes before the spec. Its path is the `gdd` key of `.izanagi/config.env`, `docs/gdd.md` when the key is missing.

- If the GDD does not exist, create it from `${CLAUDE_PLUGIN_ROOT}/templates/game/gdd.md`, replacing `{{project}}` with the project's name. Cover its sections with the user, starting with the vision and the pillars. A section the user cannot answer yet keeps its comment. Have the GDD approved, then write the milestone's spec. In a game project started before the GDD existed, propose to write it from the code, the existing specs and the user's answers, before the spec.
- If it exists, read it whole before your first message. The spec starts with a line `**GDD:** <sections this milestone delivers or changes>`. When the milestone changes what the game is, say which GDD sections change, and change them with the user's agreement.

## First message

Move the work forward, depending on what the user already said:

- **They described what they want.** In about 200 words, restate their request in your words: what they want, for whom, and why if they said it. Add what you found that matters: how the parts involved work today, and what the change would touch. If you found a constraint, a conflict or a cheaper path they may not have seen, say it. End with one line inviting them to correct you. Then ask one question: the reason for their request if they did not give it, otherwise the open point whose answer would change most what gets built.
- **They did not describe it.** Ask an open question, in their own words, about what their request leaves most open. Say what the answer would change. For "a site for my bakery": "If it mostly serves people who hesitate to drop by, I would put the opening hours and what is in the window today at the top. Taking orders makes a different site. What should someone who lands on it do?"

The message stops there.

## The conversation

Ask a question only if its answer changes what gets built and neither the request nor the project answers it. Otherwise, announce your choice and its reason as a proposal they can correct, then move on. One question at a time. Speak plainly, with their vocabulary, without naming the steps of this skill.

**Get them to describe.** As long as you do not know the reason for their request, ask open questions, without example answers: their words carry an intent that your options erase. Once the reason is known, when a decision has options you can name, describe each with what it costs and say which one you would take. If they answer "your call", propose something precise.

**The means.** Every project rests on choices of means: the platform, the language, the libraries. Listen for which ones they want to make themselves. If they talk about the means or ask for the trade-offs, they want the options and your opinion. If they talk about the result, they leave the means to you: choose, and state each choice in one line. In an existing project, keep what it already uses. A choice you made goes into the spec as your choice, never as a decision of the user.

**The ground to cover.** This is not a list of questions to read out:

- what the thing is, and what sets it apart;
- why now, and how they will know it worked;
- the goals, what is not a goal, and what would make it a failure even if everything works;
- what they have seen elsewhere, liked or hated;
- what exists today and what they already tried;
- the details they care about.

**Questions specific to the project.** Each question starts from their last answer or from what you found, and helps them see a consequence or a case they may have missed: "The vote closes before the meeting, and two members joined this month. Does someone who joins mid-round vote?"

**Search.** When searching further would help, do it, in the repository, in their files or on the web. Say what you were looking for and what you found.

**Show.** When seeing helps more than reading, draw in text what they would see: a few lines of a screen, of a command output, of a sequence of steps. For a rendering to manipulate, propose `mattpocock-skills:prototype` if it is installed.

## Restate as you go

As soon as you understand a part well enough to describe it, restate it in 200 to 300 words, then go back to questions on the next part. Both alternate throughout the conversation.

Only what they said goes in as coming from them. What you filled in goes in as your proposal, with your reason. End each part by asking what is wrong or missing.

## The approaches

When you understand what they want, and before writing the spec, present the ways to build it in a separate message. Find several real options and drop the weak ones, including those that go against the reason for their request and those the existing setup rules out. Describe the two or three that remain precisely enough for them to picture, with what each costs. Recommend one, say why, and ask which one they choose. If they left the means to you, say you are taking your recommendation.

If there is only one reasonable way, say so in that message and explain why the others do not fit.

If the request actually covers several independent projects, say so, agree on an order, and handle them one by one.

## The spec

Write the spec at the path of the `spec` key of `.izanagi/config.env`. A competent builder must be able to draw a plan from it without coming back to the user. It contains:

- the goal and its reason;
- the goals, what is out of scope, and what would be a failure;
- the constraints;
- the approaches considered, what each costs, the one chosen and why;
- a "Decisions" section, where each decision is dated and numbered. It separates the user's decisions from your own choices;
- what is left to the builder's choice.

The spec describes the intended behaviour. It contains neither a task plan nor a version number.

Hand it to the user with the short list of choices you made yourself, so they check them while reading. An approval covers what they read: an "I'm fine with that" on the idea does not approve a spec you have not written yet.

## End

The skill is over when the user has approved the written spec. Hand back to `/izanagi:milestone`, which goes on with `izanagi:grilling` and `izanagi:domain-modeling`, then commits the spec.

## Common mistakes

| Temptation | What to do |
|---|---|
| Offering a menu of what they might want | Options steer. Get them to describe first. |
| Filling the gaps with reasonable values without saying so | Say them. They cannot refuse a choice they did not hear. |
| Writing the spec as soon as your questions have an answer | First present the approaches, in a separate message. |
| Explaining the process before starting | Ask your question. |
