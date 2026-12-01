# Risk levels

A slice, a small change (`task`) or a fix (`fix`) carries a risk level. The level sets the depth of the review and says whether the user tests by hand.

| Level | Written value | Examples | Reviewers | Rounds | Manual test | User reads the diff |
|---|---|---|---|---|---|---|
| low | `low` | documentation, renaming, configuration | Standards only | one, unless that round returns an Important: the level then goes up to `normal` | no | no |
| normal | `normal` | new behaviour | Standards and Spec | three at most | yes | no |
| high | `high` | data, security, migration, public API | Standards, Spec and Security, with the mutation pass on the diff | three at most | yes | yes, after the review |

The written value is the one files and scripts use: `state.sh set risk=high`.

## Who sets the level

- **In a milestone**, the plan gives the level of each slice, on its `**Risk:**` line. A slice without that line, in a plan from before 0.5, is at the normal level.
- **In `task` and `fix`**, the flow proposes a level at the start, from the examples in the table, and the user confirms it.
- **The user** can change the level at any time. Apply their answer and write it with `state.sh set risk=<value>`.
- **The milestone review** takes the highest level of its slices and its fixes, with `normal` at minimum: it looks for gaps to the spec across the whole milestone, and it needs the Spec reviewer.
- **A fix born from a milestone** does not write its level into the state, which is the milestone's. Its level goes into the milestone journal.

When in doubt between two levels, propose the higher one.

## An Important at the low level

The low level bets that the change cannot break much: one reviewer, one round, no manual test. An Important finding in the single round shows the bet is lost. The retained level goes up to `normal`, and the review continues as at that level: Spec reviewer, further rounds, manual test. Otherwise the fix of the Important would leave without review or trial. `review` raises the level; the user can still change it afterwards.

## Sensitive paths

The `sensitive_paths` key of `.izanagi/config.env` lists path patterns, separated by commas (`db/migrations/*, src/auth/*`). A diff that touches one of these paths is at the high level, whatever level was declared.

Do not decide yourself that a path is sensitive. Run the script, which reads the key and the diff:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/risk.sh" <base> <declared level>
```

It prints the retained level on its standard output, and one line `risk.sh : chemin sensible : <path>` per sensitive file on its error output. Tell the user the retained level and, if it went up, the paths that raised it.

If a file looks sensitive to you without being in the key, tell the user and propose to add the pattern to `sensitive_paths`. Only the user changes this key.
