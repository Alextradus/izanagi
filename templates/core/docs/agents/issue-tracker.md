# Issue tracker: GitHub

The issues and specs of this repository live in GitHub Issues. Every operation goes through the `gh` CLI.

## Body text

Any multi-line body (issue, PR, comment, long commit message) is first written to a scratchpad file with the Write tool, then passed with `--body-file <file>` (or `git commit -F <file>`). A heredoc or an inline string breaks on backticks, quotes and newlines. After each `gh` command, read its output (URL or error) before taking it as done.

## Conventions

- **Create an issue**: `gh issue create --title "..." --body-file <file>`.
- **Create a PR**: `gh pr create --base <branch> --title "..." --body-file <file>`.
- **Read an issue**: `gh issue view <number> --comments`, filtering the comments with `jq` and also fetching the labels.
- **List issues**: `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'`, with the `--label` and `--state` filters you need.
- **Comment on an issue**: `gh issue comment <number> --body-file <file>`
- **Add or remove labels**: `gh issue edit <number> --add-label "..."` or `--remove-label "..."`
- **Close**: `gh issue close <number> --comment "..."`

`gh` infers the repository from `git remote -v` when it runs in a clone.

## PRs as a triage queue

**PRs as a request surface: no.** _(Set to `yes` if this repository treats external PRs as requests; `/triage` reads this flag.)_

With `yes`, PRs go through the same labels and states as issues, with the `gh pr` equivalents:

- **Read a PR**: `gh pr view <number> --comments`, and `gh pr diff <number>` for the diff.
- **List external PRs to triage**: `gh pr list --state open --json number,title,body,labels,author,authorAssociation,comments`, then keep the `authorAssociation` values `CONTRIBUTOR`, `FIRST_TIME_CONTRIBUTOR` or `NONE` (drop `OWNER`, `MEMBER` and `COLLABORATOR`).
- **Comment, label, close**: `gh pr comment`, `gh pr edit --add-label` or `--remove-label`, `gh pr close`.

GitHub numbers issues and PRs in the same sequence: a bare `#42` can mean either. Try `gh pr view 42`, then `gh issue view 42`.

## When a skill says "publish to the issue tracker"

Create a GitHub issue.

## When a skill says "fetch the relevant ticket"

Run `gh issue view <number> --comments`.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue, its tickets are **child** issues.

- **Map**: an issue labelled `wayfinder:map`, whose body carries the Notes, Decisions-so-far and Fog parts. `gh issue create --label wayfinder:map`.
- **Child ticket**: an issue linked to the map as a GitHub sub-issue (`gh api` on the sub-issues endpoint). If sub-issues are not enabled, add the child to a task list in the map's body and put `Part of #<map>` at the top of the child's body. Labels: `wayfinder:<type>` (`research`, `prototype`, `grilling` or `task`). Once claimed, the ticket is assigned to the developer who drives it.
- **Blocking**: GitHub's **native issue dependencies**, the official representation, visible in the interface. Add an edge with `gh api --method POST repos/<owner>/<repo>/issues/<child>/dependencies/blocked_by -F issue_id=<blocker-base-id>`, where `<blocker-base-id>` is the blocker's numeric **base id** (`gh api repos/<owner>/<repo>/issues/<n> --jq .id`, _not_ the `#number` nor the `node_id`). GitHub exposes `issue_dependencies_summary.blocked_by`, which counts only the open blockers. If dependencies are not available, put a `Blocked by: #<n>, #<n>` line at the top of the child's body. A ticket is unblocked when all its blockers are closed.
- **Frontier query**: list the open children of the map (`gh issue list --state open`, limited to the sub-issues or the map's task list), drop those with an open blocker (`issue_dependencies_summary.blocked_by > 0`, or an open issue in the `Blocked by` line) or an assignee. The first in the map's order comes first.
- **Claim**: `gh issue edit <n> --add-assignee @me`, first write of the session.
- **Resolution**: `gh issue comment <n> --body-file <file>`, then `gh issue close <n>`, then add a context pointer (summary and link) to the map's Decisions-so-far.
