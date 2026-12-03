# Obsidian vault

The vault `{{vault}}` is the project's second brain. It lives outside the repository and stays private even if the repository becomes public. It keeps the decisions and the history of the milestones, and points to the spec and the issues without copying them: the spec and the tracker are the reference.

## Structure

- `Home.md`: current version, milestone in progress, links to the rest.
- `Milestones/`: one note per milestone, and the index `Milestones.md`. A milestone note has the sections Shipped, Measures, Manual test and Postponed.
- `Decisions/`: one note per notable decision (context, decision, consequences) and the index `Decisions.md`. `Decisions/Journals/` receives the decisions of each milestone's journal, one heading per decision.
- `Open issues.md`: snapshot of the tracker.
- `Notes/To sort.md`: the user's notes, to reread and attach.

Create a missing note or folder when a rule below needs it.

## As you go

In any session on the project, without waiting to be asked:

- at the start of the session, sync `Open issues.md` with the tracker: the user also creates issues without you;
- issue created or closed: `Open issues.md`, and the note of the milestone concerned;
- PR merged: the milestone note (content, measures);
- notable decision, from the user or noted in the journal during a slice: its note in `Decisions/` and its line in `Decisions.md`;
- new version or tag: `Home.md`, `Milestones.md` and the milestone note;
- manual test feedback: the Manual test section of the milestone note.

## End of milestone

Before the commit that deletes the milestone's journal, at closing:

1. Read the milestone journal, then the slice journals `<plan name>-t<N>.md` in slice order. Copy into `Decisions/Journals/Decisions <milestone>.md` their `Decision:` lines and their dismissed findings, each with its reason. In a journal from before 0.3, these are the `Ruling:` lines; in a journal from before 0.10, the `Décision :` lines.
2. Finish the milestone note: shipped, measures, manual test feedback, postponed.
3. Add a note per notable decision, and its line in `Decisions.md`.
4. Regenerate `Open issues.md`.
5. Reread `Notes/To sort.md` and attach each note.

## Form

- Note names have no `#`: it breaks Obsidian links.
- The `.obsidian` folder belongs to the user: leave its settings as they are.
