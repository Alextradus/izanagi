---
name: merge-conflicts
description: Resolve a merge or rebase conflict in progress in an Izanagi project, keeping the intent of both sides, then verify and finish the operation.
user-invocable: false
---

# Merge conflicts

You resolve a merge or rebase conflict in progress.

**Language.** Speak to the user and write the commit message in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing.

1. **Read the state.** Look at where the merge or the rebase stands (`git status`), the history of both sides and the conflicting files.

2. **Find the reason for each change.** For each conflict, read the commit messages, the PR and the original issue, and the plan's task if the change comes from a milestone. You must be able to say why each side made its change.

3. **Resolve each block.** Keep both intents when possible. When they exclude each other, keep the one that serves the purpose of the merge and note what you give up. Invent no new behaviour. Always resolve: do not abandon the operation with `--abort`.

4. **Verify.** Run the command of the `verification` key of `.izanagi/config.env`. Fix what the merge broke.

5. **Finish.** Stage everything and commit. During a rebase, continue until all commits are replayed.

Then return the list of conflicting files and, for each intent given up, what you kept and why.
