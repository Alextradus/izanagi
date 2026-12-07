# Izanagi guide

The [README](../../README.md) gives the basics: installing the plugin, setting up a project, the everyday workflow. This guide goes into the details.

| Page | What it covers |
|---|---|
| [Getting started](getting-started.md) | prerequisites, installation, `/izanagi:init` in an empty folder or an existing project, trying `review`, `audit` and `doctor` without `init`, the language, the team, joining a project from another machine, the files set up, the stacks, `upgrade`, `doctor` and `status` |
| [Flows](flows.md) | the workflow diagram, the milestone phase by phase, working as a group, `task`, `fix`, the security audit, the convergent review, the risk levels, waiting for the CI, the retrospective, the internal skills and the subagents |
| [Tests](tests.md) | the three test layers, the double loop, mutation testing, the rules per language |
| [Guardrails](guardrails.md) | the four hooks, the checks of the agent configuration, the security set up in the project, the security domains and the CVE alerts |
| [Release](release.md) | the changelog, the GitHub release, the deliverable per application type, the deployment |
| [Games](games.md) | the `game` type: the GDD and its `**Playtest:**` lines, the engines and the Godot stack, the tools and the asset export, Git LFS and its quota, the MCP servers |

## Vocabulary

- **Framework**: what `init` sets up in a project (settings, verification, CI, hooks, conventions).
- **Flow**: a piece of work driven by Izanagi on its branch, up to the merged pull request: a milestone, a small change (`task`) or a fix (`fix`).
- **Milestone**: a feature shipped in several slices, from framing to tag.
- **Slice**: a part of a milestone, with its branch, its review, its pull request and your test.
- **Seam**: the interface through which a test proves a behaviour (a public function, a route, the command line).
- **Test layer**: unit, integration or functional, depending on what the test goes through.
- **Convergent review**: reviewers in parallel, then correction rounds until a round without an Important finding.
- **Risk level**: low, normal or high; it sets the depth of the review and the manual test.
- **Journal**: the trace of a flow, versioned on its branch, which the retrospective reads. A milestone has one journal per slice.
- **Team**: the `team` key, `solo` or `group`. In `group`, several people take slices of the same milestone.
- **Owner**: the person who opened a milestone. In `group`, they carry the framing, the plan, the milestone review, the test and the closing.
- **Security domain**: a family of vulnerability classes that applies to some projects only (supply chain, LLM agents, native memory…), named in `docs/agents/harness.md`.
- **Audit**: a read-only security review of the project's source by `/izanagi:audit`, with a registry of what it covered.
- **Blocking alert**: a Dependabot alert with a high score and a known exploitation, which stops the closing of a milestone and the tag of a fix.

## The decisions

Each behaviour of the plugin comes from a numbered decision of a spec in `docs/specs/`. The 1.0 criterion is in [`2026-11-26-izanagi-1.0-criterion.md`](../specs/2026-11-26-izanagi-1.0-criterion.md).
