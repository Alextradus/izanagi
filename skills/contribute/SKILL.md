---
name: contribute
description: Propose to the Izanagi plugin, through a PR, the language rules a project set aside under "For the plugin". Only run it when the user asks with /izanagi:contribute.
argument-hint: "[language]"
disable-model-invocation: true
---

# Contribute

You propose to the Izanagi plugin the general rules of a language that this project learned. They wait in the `## For the plugin` section of `docs/standards/<language>.md` (`## À proposer au plugin` in a project set up before 0.10), where `/izanagi:retro` puts them. You rewrite them without anything that comes from the project, you prepare a PR to Izanagi's repository, and you only send it with the user's agreement.

A PR to a public repository publishes its content. Nothing leaves without an explicit yes from the user, given after they have seen the full diff.

**Language.** Speak to the user in the language of the `language` key of `.izanagi/config.env`, `en` when the key is missing. The rules, the PR title and its body are written in English, the plugin's language.

## 1. Read the rules

The language is the argument. Without an argument, list the `docs/standards/*.md` files whose `## For the plugin` section has at least one rule, and ask which one to handle.

Read the section. If it is empty, say so and stop.

## 2. Rewrite without the project

Each rule must hold for any project of the language. Rewrite it without:

- the name of the project, of its components or of its organisation;
- a path of the repository;
- a type, function or module name of the project;
- an excerpt of its code: replace the example with a neutral example, written for the occasion.

Give each rule the shape of `${CLAUDE_PLUGIN_ROOT}/references/languages/<language>.md`: a heading `## R<n>. <rule in a few words>` that continues the numbering after the file's last rule, one sentence, an `Example:` line, a `Source:` line. A rule without a public source gets `Source: experience from a project`. A rule a common lint already checks does not go in.

A rule that loses its meaning once generalised stays in the project. Tell the user, and do not propose it.

End: each rule of the section is rewritten or left to the project, and the user knows which.

## 3. Prepare the PR

1. Read the target repository in the `repository` field of `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`, and bring it to the form `owner/name`.
2. Clone it in a temporary folder outside the project: `gh repo clone <repository> "$(mktemp -d)/izanagi"`. Everything that follows happens in this clone, never in the project.
3. Create the branch `language/<language>-<YYYY-MM-DD>`, at today's date. Its name does not contain the project's.
4. Add the rewritten rules at the end of `references/languages/<language>.md`. For a language without a file, create the file with the header of the other language files, and replace its `none` line in the table of `references/languages/index.md` with the file name, or add the language's line with its extensions.
5. Stage the changed and created files, and only them, by naming them: `git -C <clone> add references/languages/<language>.md references/languages/index.md`. A created file only shows in the diff once staged.
6. Check whether the user can write to the repository: `gh api repos/<repository> --jq .permissions.push`. If the answer is not `true`, the sending will go through a fork on their account. Do not create that fork yet: it will only exist after the agreement.
7. Write the PR title and body in two files of the temporary folder. The title: `docs: <language> rules proposed by a project`. The body says the rules come from a project's lessons, without naming it, and lists the titles of the rules.

## 4. Agreement

**Agreement.** Show the user, in full: the staged diff of the clone (`git -C <clone> diff --cached`), the PR title and body, the target repository, and if applicable the fork that will be created on their account. Ask whether they want to open the PR.

Without an explicit yes, delete the clone and stop: nothing is created on GitHub, nothing is committed, nothing is pushed, and the rules stay in the project.

## 5. Send

On the user's yes, and only then:

1. Commit in the clone what is staged, with the PR title as message.
2. Without write access to the repository, create the fork now: `gh repo fork <repository> --clone=false --remote`, run in the clone, adds the fork as a remote.
3. Push the branch, to the repository or to the fork: `git push -u <remote> language/<language>-<YYYY-MM-DD>`.
4. Open the PR to the target repository's main branch: `gh pr create --repo <repository> --title "$(cat <title file>)" --body-file <body file>`, with `--head <fork owner>:<branch>` when the sending goes through a fork.
5. Give the user the PR link, then delete the temporary folder.

The rules stay in the project's `## For the plugin` section until the merge: the reviewer keeps applying them. After the merge, `/izanagi:upgrade` proposes to remove them, since the plugin carries them.

## 6. PR closed without merge

If the user runs `contribute` again for a language whose PR was closed without merge (`gh pr list --repo <repository> --state closed --search "head:language/<language>-"`, or `head:langage/<language>-` for a PR opened before 0.10), propose to move its rules from `## For the plugin` to `## Project rules`, where they stay rules of this project. Move them with their agreement, and commit on a `task/rules-<language>` branch with a PR, since the main branch receives no direct push.
