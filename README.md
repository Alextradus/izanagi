<p align="center">
  <img src="docs/assets/logo-wordmark.svg" alt="Izanagi" width="480">
</p>

# Izanagi

A Claude Code plugin that sets up a project's working framework, drives each change from the idea to the merged pull request, and enforces its rules with hooks.

Izanagi does three things:

- **It sets up the framework** of a project, in any stack: conventions, settings, one verification script (`scripts/check.sh`), CI, release and hooks.
- **It drives the work** through three flows: a milestone for a feature, `task` for a small change, `fix` for a bug. Each flow goes through tests written first, a review by independent reviewers, a pull request and your own manual test.
- **It learns.** At the end of a flow, the retrospective turns what was costly (review rounds, hook refusals, your corrections) into project rules, which you accept one by one.

You stay in control: nothing is merged, published or opened on GitHub without your approval.

**Language.** Izanagi is written in English. `/izanagi:init` asks first which language you want: Claude then speaks it during the flows and writes the project's files in it (spec, plan, project rules, commit messages, pull requests, changelog). The setting is the `language` key of `.izanagi/config.env`, an ISO 639-1 code (`en`, `fr`…).

## Installation

You need the `gh` CLI logged in to your account, bash 4 or later (Git Bash on Windows, `brew install bash` on macOS), and the tools of your stack. The details are in [Getting started](docs/guide/getting-started.md#prerequisites).

```bash
claude plugin marketplace add Alextradus/izanagi
```

```bash
claude plugin install izanagi@izanagi
```

To try Izanagi on a repository first, run `/izanagi:review`, `/izanagi:audit` or `/izanagi:doctor` there without `init`. [Getting started](docs/guide/getting-started.md#trying-izanagi-without-init) says what each one writes.

## Starting a project

In the project folder, empty or not, run:

```
/izanagi:init
```

- **In an empty folder**, `init` asks a few questions (what you are building, for whom, on which systems), recommends a stack, runs its official generator and sets up the framework with a first test per test layer. It then offers to create the GitHub repository.
- **In an existing project**, it detects the components and sets up the framework without touching the code.

Then `/izanagi:doctor` checks that the machine and the framework are ready. The project now has:

- `.izanagi/config.env`, its settings: language, team (`solo` or `group`), main branch, verification, manual test, sensitive paths;
- `scripts/check.sh`, the verification: format, lint, then the tests layer by layer;
- GitHub CI, release, Dependabot and security analysis;
- `CLAUDE.md`, `docs/CODING_STANDARDS.md` and `docs/agents/`, the conventions the agent reads;
- `.claude/settings.json`, which declares the plugin: whoever clones the project is offered the install. Personal settings go in `.claude/settings.local.json`, which git ignores.

`init` asks one more question after the language: whether other people will take slices of milestones, each from their own machine. Yes sets `team=group`, no sets `team=solo`. To change it later, edit the key in `.izanagi/config.env` and run `/izanagi:upgrade`.

To work on the project from another machine, or to join it as a contributor, clone it, accept the plugin install prompt, install the tools of the verification, run `/izanagi:doctor`, then `/izanagi:milestone`. [Getting started](docs/guide/getting-started.md#joining-a-project-on-another-machine) has the steps.

## The basic workflow

```mermaid
flowchart TD
    I["/izanagi:init<br/>sets up the framework"] --> Q{"Which change?"}
    Q -->|"a feature"| J1
    Q -->|"a small change"| T["/izanagi:task<br/>short framing, tested code,<br/>review, PR"]
    Q -->|"a bug"| F["/izanagi:fix<br/>red test, fix,<br/>review, PR"]

    subgraph J["/izanagi:milestone"]
        J1["Framing"] --> J2["Plan in slices"]
        J2 --> J3["Slices<br/>tested code, review, PR, your test"]
        J3 --> J4["Milestone review"]
        J4 --> J5["Your milestone test"]
        J5 --> J6["Closing<br/>changelog, retro, merge, tag"]
    end

    J3 -. "bug found" .-> F
    J6 --> R["GitHub release<br/>and deliverable"]
    J6 --> RE["/izanagi:retro"]
    T -. "a lesson?" .-> RE
    F -. "a lesson?" .-> RE
    RE -->|"new rules"| Q
```

1. **Pick the flow** from the size of the change. A change that fits in one pull request and is tested in one place is a `task`. Several pull requests make a milestone. Broken behaviour is a `fix`.
2. **A milestone** starts with framing: Claude questions you until every decision is settled, and writes the decisions into the spec. It then writes a plan in slices, which you approve. A subagent codes each slice test-first. The slice is reviewed, opened as a pull request, then tested by you before it merges into the milestone branch. Then come a review of the whole milestone, your final test, and the closing: changelog, retrospective, merge and tag, which triggers the release.
3. **`task` and `fix`** follow the same path, shorter: a branch, a few questions, the tested code (for `fix`, a test that shows the bug first), the review, the pull request, your test, the merge.
4. **Each pull request waits for its CI**: the flow offers the merge only once the checks are green.
5. **The retrospective** closes a milestone, and `task` and `fix` offer it when they were costly. Once you accept its rules, the next flows read them.

In `group`, the milestone's owner (the person who opened it) has a GitHub issue created for each slice at the end of the plan phase, assigned to one person. Each contributor's `/izanagi:milestone` proposes only their own slices, and the flow closes a slice's issue after its merge. The owner keeps the framing, the plan, the milestone review, the test and the closing. [Flows](docs/guide/flows.md#working-as-a-group) describes it.

Each change gets a risk level (low, normal or high), which sets the depth of the review and whether you test by hand. The hooks refuse a push to the main branch and ask for confirmation before a destructive command.

The details of each flow are in [Flows](docs/guide/flows.md).

## How Izanagi is designed

An agent forgets between sessions, grades its own work generously and follows an instruction most of the time, not every time. Each design choice of Izanagi answers one of these limits.

**The rules live in the repository.** `init` writes the framework into the project: `CLAUDE.md`, `docs/CODING_STANDARDS.md`, `docs/agents/`, `.izanagi/config.env`, `scripts/check.sh` and the CI. These files are committed and reviewed like code, so every clone and every contributor works under the same rules, and a rule changes through a pull request. `config.env` records the framework's version, and `/izanagi:upgrade` brings an older project up to date, also as a pull request. The plugin holds the flows; the project holds its own rules.

**A flow keeps its state on its branch.** Each flow writes its phase, slice and review round to `.izanagi/state.env`, and its decisions and review rounds to a journal, both committed on the flow's branch. When a session ends or its context is compacted, the next one reads these files: the session start hook puts the state in the context, and the flow resumes at the step it reached. `/izanagi:status` lists the open flows from the same files.

**Tests come first.** An implementer writes a failing test at the agreed seam, then the code that makes it pass. A fix starts with a red test that shows the bug. The tests are written before the code, so they check what was asked for, not what the code happens to do. In a milestone, a fresh implementer takes each task. It never receives the session's history, only a brief with the task, the interfaces it touches and the project's constraints.

**Reviewers are independent and read-only.** The reviewers are separate subagents that start without the implementer's context and have only the `Read`, `Grep` and `Glob` tools. They judge the diff against the spec and the project's rules, and cannot change the code they judge. The review repeats in rounds until a round finds nothing Important, three rounds at most, and a security finding has to survive a verifier that tries to refute it.

**The risk level sets the effort.** A low-risk change gets one reviewer and no manual test; a high-risk one gets three reviewers, the mutation pass and your reading of the diff. A diff that touches a path of `sensitive_paths` is raised to high by `scripts/risk.sh`, not by the model's judgement.

**You approve what leaves the machine.** Nothing is merged, published or opened on GitHub without your agreement. At the normal and high risk levels, a change ends with your own test before its merge, and the flow offers a merge only once the CI is green.

**Hooks enforce what must always hold.** An instruction in a prompt can be skipped; a hook runs on every matching event. The hooks refuse a push to the main branch, ask before a destructive command or the reading of a secrets file, and run the verification again when an implementer says it is done. [Guardrails](docs/guide/guardrails.md) describes them.

**The retrospective turns costs into rules.** At the end of a flow, `/izanagi:retro` reads what the flow cost: review rounds, hook refusals, your corrections and the branch's git history. It proposes one rule per lesson, in the project file where it belongs, and writes only the rules you accept. The next flows read them, so the same mistake costs less the second time. A lesson about Izanagi itself becomes an issue draft for the plugin.

## Skills

| Command | What it does |
|---|---|
| `/izanagi:init` | sets up the framework of a project, in an empty folder or an existing project |
| `/izanagi:milestone [phase]` | drives a milestone: framing, plan, slices, milestone review, test, closing. In `group`, it proposes the slices assigned to you. `/izanagi:milestone convergent` runs the review alone, for a pull request outside any flow |
| `/izanagi:task [issue]` | drives a small change, from the issue to the pull request, with no spec or plan. If the change is too big, it stops and suggests a milestone |
| `/izanagi:fix [issue]` | drives a fix: the cause proven by a red test, then the fix, the review and the pull request. Started during a milestone, it branches from it and returns to it |
| `/izanagi:retro [branch]` | draws the lessons of a flow (journal, reviews, hook refusals, git history) and suggests one rule per lesson |
| `/izanagi:grilling [topic]` | questions you in rounds about a plan or a decision, until every point is settled |
| `/izanagi:contribute [language]` | proposes to the plugin, as a pull request, the language rules that the retrospective judged general |
| `/izanagi:upgrade` | updates the framework of a project already set up, and applies a change of `team`, as a pull request |
| `/izanagi:status` | lists the open flows, with their phase, slice and review round, and in `group` the slice issues of each milestone |
| `/izanagi:audit [--since <ref> or paths]` | audits the security of the project by reading its source, with a coverage registry and a verifier per finding, and proposes to publish each confirmed finding privately and to fix it |
| `/izanagi:review [<pull request number> or <base>]` | reviews a branch or a pull request with the convergent review, in any git repository. For a pull request you cannot push to, it only reports findings |
| `/izanagi:doctor` | checks the machine and, in any git repository, the agent configuration (permissions, hooks, MCP servers, tokens in tracked files). In an Izanagi project, it also checks the framework (in `group`, also `gh` and the write access), and it suggests a fix for each gap |

The flows also use seven internal skills (spec, glossary, plan, task loop, TDD, diagnosis, merge conflicts) and seven subagents (an implementer, three read-only reviewers, a security hunter, a security verifier, a diagnostician). [Flows](docs/guide/flows.md#internal-skills-and-subagents) describes them.

## Documentation

The [guide](docs/guide/README.md) goes into the details:

- [Getting started](docs/guide/getting-started.md): prerequisites, `init`, trying Izanagi without `init`, the team, joining a project from another machine, the files set up, the stacks, `upgrade`, `doctor` and `status`;
- [Flows](docs/guide/flows.md): the milestone phase by phase, working as a group, `task`, `fix`, the convergent review, the risk levels, the retrospective;
- [Tests](docs/guide/tests.md): the test layers, the double loop, mutation testing, the rules per language;
- [Guardrails](docs/guide/guardrails.md): the hooks, the checks of the agent configuration, the project's security, the security domains and the CVE alerts;
- [Release](docs/guide/release.md): changelog, release, deliverable and deployment;
- [Games](docs/guide/games.md): the GDD, the engines, the tools and assets, Git LFS and the MCP servers of a game.

The decisions behind each behaviour are in `docs/specs/`, and the plans of each version in `docs/plans/`.

## Roadmap

### Shipped

| Version | What it adds |
|---|---|
| 0.1 | `init` for Rust, and the milestone with a convergent review of three rounds at most |
| 0.2 | `init` in an empty folder, tested templates for Rust, TypeScript and Python, the application type sheets and the verification contract |
| 0.3 | the plugin's own skills and subagents, with no external skill required |
| 0.4 | the flow state and journal, the hooks, `upgrade` and `status` |
| 0.5 | the risk levels, `task` and `fix` |
| 0.6 | the project's security (secrets, dependency audit, Dependabot) and the retrospective |
| 0.7 | the test layers, coverage and mutation testing |
| 0.8 | the changelog, the release, the deliverable per type, the deployment and the Semgrep analysis |
| 0.9 | the 1.0 criterion, the wait for the CI before a merge, and the git history in the retrospective |
| 0.10 | English as the plugin's language, and the `language` setting for each project |
| 0.11 | the `team` setting for work in a group, one journal per slice, and the plugin declared in the project |
| 0.12 | a verifier per security finding, the security domains, `/izanagi:audit` and the CVE gate |
| 0.13 | the `game` type: the GDD, engine and tool sheets, a full Godot stack, the asset export, Git LFS and MCP servers |
| 0.13.1 | the fixes found by the reception of 0.13 on two games |
| 0.14 | `/izanagi:review` on any branch or pull request, `/izanagi:doctor` in any git repository with the agent configuration checks, and a CI for the plugin's own suites on Linux and Windows |
| 1.0 | the 1.0 criterion met on a Rust reference project, and the validation of the decisions taken without agreement |

Each version has its spec in `docs/specs/` and its plan in `docs/plans/`. [CHANGELOG.md](CHANGELOG.md) lists every change.

### 1.0

1.0 is the version where the plugin takes a project from its framing to a published, delivered release. Its criterion is in [`docs/specs/2026-11-26-izanagi-1.0-criterion.md`](docs/specs/2026-11-26-izanagi-1.0-criterion.md): a real reference project on the Rust stack has run a full milestone, a `task`, a `fix` and a first release whose deliverable ran on a system without the toolchain.

1.0.0 meets it. The fifteen required reception issues are closed, as are #49 to #52 and #13, the validation of decisions 38, 40 and 41.

### After 1.0

- the real-world reception of the TypeScript and Python stacks, whose templates `tests/` already covers;
- the receptions moved to 1.x: `contribute` (#22), the migration of an old project (#31), the cli and registry deliverables (#39), the deployment (#40);
- plugin evals on a reference project;
- database migrations, observability and the Go stack.

## Contributing

Questions and ideas go to [Discussions](https://github.com/Alextradus/izanagi/discussions). Bugs and feedback from a flow go to an issue, with one of the two templates. To propose a change, read [CONTRIBUTING.md](CONTRIBUTING.md): it describes how to load the plugin from a clone, which tests to run and the shape of a pull request.

## License

Izanagi is distributed under the GNU GPL, version 3 or later ([LICENSE](LICENSE)). A modified version that you redistribute stays under this license.

The security references, the security parts of the type sheets, the `security-hunter` subagent and `/izanagi:audit` adapt content of [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill), under the MIT license. [references/security/NOTICE.md](references/security/NOTICE.md) lists the files adapted and gives that license.

The skills and subagents derive from Matt Pocock's skills and from Superpowers, both under the MIT license. `NOTICE` credits both sources and their license.
