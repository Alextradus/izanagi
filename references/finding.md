# Shape of a finding

Read by every reviewer of the convergent review, together with the project's rules (`docs/CODING_STANDARDS.md`). It sets the shape of what the reviewer returns; the substance comes from the project's rules.

- **Evidence.** Each finding cites a file and a line, and says what breaks: the input, then the wrong result. A guess without a location is not a finding.
- **A label.** **Important**: a bug, or a broken project rule. **Nit**: style or naming, with no effect on behaviour; a Nit never blocks. **Pre-existing**: a defect the diff did not introduce, which the touched code exposes or sits next to; it does not block the PR and becomes an issue. **Judgment**: a code smell or a scope gap, with no bug and no broken rule; the user decides.
- **The bug class.** When a defect can repeat elsewhere (same rule, same pattern), name it as a class and cite every occurrence found, so that one fix covers them all.
- **No repeats.** On a re-review, do not bring back a finding already handled in an earlier round, fixed or dismissed with a reason.
- **The summary starts with a count.** For example "2 Important, 1 Nit, 1 Pre-existing". If there is nothing to fix, write "Nothing to fix."
- **Language.** Write the findings in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The labels stay as written here.
