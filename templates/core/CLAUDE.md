# {{project}}

- Spec, the reference: `{{spec}}`. Plans per milestone: `{{plans}}`.
- Verify before pushing or handing in a task: `{{verification}}`. The `.githooks/pre-push` hook runs `scripts/check.sh --host` (enable it once per clone: `git config core.hooksPath .githooks`).
- Review: `docs/CODING_STANDARDS.md` for every language, and `docs/standards/<language>.md` for each language.
- Milestones: `/izanagi:milestone`, set by `.izanagi/config.env`.
- If no izanagi:* skill is available in this session, say so in your first message and give the install commands: /plugin marketplace add Alextradus/izanagi, then /plugin install izanagi@izanagi.
- In this project, the `izanagi:*` skills take precedence over any other skill with the same role (framing, plan, TDD, review, diagnosis). Do not run a skill from another plugin in their place.
{{vault_line}}

## Agent skills

### Issue tracker

Issues live in GitHub Issues (`gh`). See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single context: `CONTEXT.md` at the root, decisions in the spec. See `docs/agents/domain.md`.
