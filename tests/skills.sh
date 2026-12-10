#!/usr/bin/env bash
# Checks the plugin's structure: built-in skills, subagents, external references, NOTICE.
#
# Frontmatter fields, read on 2026-11-12 in the Claude Code documentation:
# - `user-invocable: false` removes a skill from the command menu; the model can
#   still load it. Applies to a plugin's skills.
#   https://code.claude.com/docs/en/skills.md
# - `skills` (YAML list of names) preloads skills into a subagent.
#   https://code.claude.com/docs/en/sub-agents.md
#   Tried on 2026-11-12 with Claude Code 2.1.321 and `--plugin-dir`: the bare name (`tdd`)
#   loads the plugin's skill, and the subagents are called `izanagi:<name>`.
# - `tools` (comma-separated list, or YAML list) limits a subagent's tools. This
#   test expects the one-line form.
#   https://code.claude.com/docs/en/sub-agents.md
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
cd "$racine"

echoue() { echo "FAILED: $*" >&2; exit 1; }

# Prints the value of a frontmatter key of a file, or nothing if it is missing.
champ() {
  awk -v cle="$2" '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    index($0, cle ":") == 1 { sub("^" cle ":[ \t]*", ""); print; exit }
  ' "$1" | tr -d '\r'
}

skills=(grilling domain-modeling brainstorming planning tdd task-loop review diagnosing merge-conflicts milestone init upgrade status doctor task fix retro contribute audit)
commandes=" init milestone grilling upgrade status doctor task fix retro contribute audit review "

for s in "${skills[@]}"; do
  f="skills/$s/SKILL.md"
  [[ -f $f ]] || echoue "$f missing"
  [[ $(champ "$f" name) == "$s" ]] || echoue "$f: name differs from \"$s\""
  [[ -n $(champ "$f" description) ]] || echoue "$f: empty description"
  invocable="$(champ "$f" user-invocable)"
  if [[ $commandes == *" $s "* ]]; then
    [[ $invocable != false ]] || echoue "$f: user command hidden"
  else
    [[ $invocable == false ]] || echoue "$f: internal skill without \"user-invocable: false\""
  fi
done

# A skills/ folder outside the list is checked nowhere.
for d in skills/*/; do
  s="$(basename "$d")"
  [[ " ${skills[*]} " == *" $s "* ]] || echoue "skills/$s missing from this test's list"
done

for a in implementer reviewer-standards reviewer-spec reviewer-security security-verifier security-hunter diagnostician; do
  f="agents/$a.md"
  [[ -f $f ]] || echoue "$f missing"
  [[ $(champ "$f" name) == "$a" ]] || echoue "$f: name differs from \"$a\""
  [[ -n $(champ "$f" description) ]] || echoue "$f: empty description"
done

for a in reviewer-standards reviewer-spec reviewer-security security-verifier security-hunter; do
  f="agents/$a.md"
  outils="$(champ "$f" tools)"
  [[ -n $outils ]] || echoue "$f: tools field missing or not in the one-line form"
  for interdit in Edit MultiEdit Write NotebookEdit Bash Agent Task; do
    grep -qw "$interdit" <<<"$outils" && echoue "$f: the reviewer has the $interdit tool"
  done
done

externes="$(grep -rnoE '(mattpocock-skills|superpowers):[a-z*-]+' skills agents references templates 2>/dev/null |
  grep -vE ':(mattpocock-skills|superpowers):(codebase-design|prototype|research|wizard)$' |
  grep -v '^skills/doctor/' || true)" # doctor nomme les skills en double pour les signaler
[[ -z $externes ]] || echoue "reference to a required external skill:
$externes"

# Since 0.4, the settings are in .izanagi/config.env. Only `jalon`, `init` and
# `upgrade` still name docs/agents/jalon.md, to point to the migration.
anciens="$(grep -rnF 'docs/agents/jalon.md' skills agents references templates 2>/dev/null |
  grep -vE '^skills/(milestone|init|upgrade)/' || true)"
[[ -z $anciens ]] || echoue "reference to docs/agents/jalon.md, replaced by .izanagi/config.env:
$anciens"

# Only scripts/state.sh writes the state: `jalon` and `review` must name it.
for s in milestone review task fix; do
  grep -qF 'scripts/state.sh' "skills/$s/SKILL.md" || echoue "skills/$s does not go through scripts/state.sh"
done
# Risk levels: the table is in references/risk.md, and only risk.sh says that a
# path is sensitive.
[[ -f references/risk.md ]] || echoue "references/risk.md missing"
for s in review planning milestone task fix; do
  [[ -f skills/$s/SKILL.md ]] || continue
  grep -qF 'references/risk.md' "skills/$s/SKILL.md" || echoue "skills/$s does not point to references/risk.md"
done
grep -qF 'scripts/risk.sh' skills/review/SKILL.md || echoue "skills/review does not run scripts/risk.sh"
grep -qF '**Risk:**' skills/planning/SKILL.md || echoue "the plan template has no Risk line"
# Decision 141: the milestone review keeps the Spec reviewer, even if all its
# slices were at the low level.
for f in skills/milestone/SKILL.md references/risk.md; do
  grep -qF 'with `normal` at minimum' "$f" || echoue "$f: the milestone review does not have the normal level at least"
done
# Decision 142 (replaces 39): an Important in the single round of the low level
# raises the kept level to normal.
for f in skills/review/SKILL.md references/risk.md; do
  grep -qF 'goes up to `normal`' "$f" || echoue "$f: an Important at the low level does not raise the level"
done
grep -qF 'fixes were not reviewed' skills/review/SKILL.md && echoue "skills/review still leaves an Important of the low level without a review"
# The middle level is called normal, never moyen.
for f in .github/pull_request_template.md templates/core/.github/pull_request_template.md; do
  grep -qF 'moyen' "$f" && echoue "$f: level \"moyen\" instead of normal"
done

# The closing stages the deletion of the state, which `state.sh clear` does not do.
grep -qF 'git add -u -- .izanagi' skills/milestone/SKILL.md || echoue "the milestone closing does not remove state.env from the index"
# `task` stops at framing when the change is too big, and closes like `jalon`.
grep -qF '**Guardrail.**' skills/task/SKILL.md || echoue "skills/task has no guardrail"
grep -qF '/izanagi:milestone' skills/task/SKILL.md || echoue "the task guardrail does not suggest /izanagi:milestone"
grep -qF '❓ **Q1** - ' skills/grilling/SKILL.md || echoue "the grilling round does not have the ❓ marker (#45)"
grep -qF '➡️ <the answer' skills/grilling/SKILL.md || echoue "the grilling round does not have the ➡️ marker (#45)"
grep -qF 'git add -u -- .izanagi' skills/task/SKILL.md || echoue "the task closing does not remove state.env from the index"
# `fix`: `jalon` starts it with the Skill tool, which `disable-model-invocation` forbids.
# Read on 2026-11-13 at https://code.claude.com/docs/en/skills.md: with this field,
# Claude Code blocks the model's call of the skill.
[[ -z $(champ skills/fix/SKILL.md disable-model-invocation) ]] || echoue "skills/fix carries disable-model-invocation: jalon could not start it"
grep -qF 'izanagi:fix' skills/milestone/SKILL.md || echoue "milestone test feedback does not go through izanagi:fix"
grep -qF '**Outside a milestone.**' skills/fix/SKILL.md && grep -qF '**In a milestone.**' skills/fix/SKILL.md || echoue "skills/fix does not name its two cases at closing"
for s in task fix; do
  grep -qF '**Abandon.**' "skills/$s/SKILL.md" || echoue "skills/$s does not say what to do with an abandoned flow"
  grep -qF 'do not bump it again' "skills/$s/SKILL.md" || echoue "skills/$s can bump the patch twice"
done
grep -qF 'In a flow' skills/review/SKILL.md || echoue "skills/review only writes the round in a milestone"
grep -qF 'izanagi:diagnostician' skills/fix/SKILL.md || echoue "skills/fix does not start the diagnostician"
grep -qF 'set fix=<short name> --commit' skills/fix/SKILL.md || echoue "skills/fix does not set the fix key in a milestone"
grep -qF 'set fix= --commit' skills/fix/SKILL.md || echoue "skills/fix does not remove the fix key"
# One tracking commit per step: the flows carry the journal in the state commit.
for s in task fix review milestone; do
  grep -qF -- '--commit --with' "skills/$s/SKILL.md" || echoue "skills/$s does not commit the state with its journal (--with)"
done
! grep -rqF 'journal, framing' skills || echoue "a skill still commits the framing journal alone"
grep -qF 'git add -u -- .izanagi' skills/fix/SKILL.md || echoue "the fix closing does not remove state.env from the index"
# `upgrade` creates its branch before the migrations section, which an up-to-date framework skips.
awk '/^## 2\. Migrate/ { exit } /create `task\/izanagi-upgrade-/ { vu = 1 } END { exit !vu }' skills/upgrade/SKILL.md ||
  echoue "upgrade does not create its branch before the Migrate section"
# #98: the open flows are listed before the branch exists, and a taken branch name has a rule.
awk '/create `task\/izanagi-upgrade-/ { exit !vu } /0\.10\.0\.sh" --check/ { vu = 1 } END { exit !vu }' skills/upgrade/SKILL.md ||
  echoue "upgrade does not run the 0.10.0 guard before creating its branch"
grep -qF 'already exists' skills/upgrade/SKILL.md || echoue "upgrade has no rule for a branch name already taken"

# Security reviewer: each type sheet has its section, and `review` starts it at the
# high level.
for t in references/types/*.md; do
  grep -qx '## Security' "$t" || echoue "$t: no ## Security section"
done
# Test layers (decision 93): each type sheet has the three bullets in its section,
# and the functional layer of a front end uses Playwright.
for t in references/types/*.md; do
  section="$(awk '/^## / { dedans = ($0 == "## Test layers") ; next } dedans' "$t")"
  for couche in Unit Integration Functional; do
    grep -q "^- $couche: " <<<"$section" || echoue "$t: no \"$couche\" bullet in the Test layers section"
  done
done
grep -qE '^- Functional: .*Playwright' references/types/web-frontend.md || echoue "web-frontend: the functional layer does not name Playwright"
# Deliverable (decision 126): each sheet says what the release publishes. The sheets
# of a type with a registry point to `wizard` for trusted publishing, and `api` and
# `web-frontend` have a Deployment section (decision 128).
for t in references/types/*.md; do
  grep -qx '## Deliverable' "$t" || echoue "$t: no ## Deliverable section"
done
for t in library cli; do
  section="$(awk '/^## / { dedans = ($0 == "## Deliverable") ; next } dedans' "references/types/$t.md")"
  grep -qF 'trusted publishing' <<<"$section" || echoue "$t: the deliverable does not mention trusted publishing"
  grep -qF 'wizard' <<<"$section" || echoue "$t: the deliverable does not name wizard"
done
for t in api web-frontend; do
  grep -qx '## Deployment' "references/types/$t.md" || echoue "$t: no ## Deployment section"
  section="$(awk '/^## / { dedans = ($0 == "## Deployment") ; next } dedans' "references/types/$t.md")"
  grep -qF 'repository secrets' <<<"$section" || echoue "$t: the deployment does not name the repository's secrets"
done
for t in desktop mobile game data-ml; do
  section="$(awk '/^## / { dedans = ($0 == "## Deliverable") ; next } dedans' "references/types/$t.md")"
  grep -qF 'release.yml' <<<"$section" || echoue "$t: the deliverable does not point to release.yml"
done
# Framing questions of the game sheet (decisions 216, 217).
grep -qx '## Framing questions' references/types/game.md || echoue "game: no ## Framing questions section"
section="$(awk '/^## / { dedans = ($0 == "## Framing questions") ; next } dedans' references/types/game.md)"
for mot in feedback controls camera difficulty save accessibility 'frame rate' 'size of the assets'; do
  grep -qiF -- "$mot" <<<"$section" || echoue "game: the framing questions do not name \"$mot\""
done
# GDD template (decision 218): seven headings in order, the feedback table.
[[ -f templates/game/gdd.md ]] || echoue "templates/game/gdd.md missing"
attendu=$'## Vision and pillars\n## Game loop\n## Mechanics and controls\n## Content and progression\n## Art and sound\n## Platforms, performance and accessibility\n## Out of the game'
[[ $(grep '^## ' templates/game/gdd.md) == "$attendu" ]] || echoue "templates/game/gdd.md: headings: $(grep '^## ' templates/game/gdd.md)"
section="$(awk '/^## / { dedans = ($0 == "## Mechanics and controls") ; next } dedans' templates/game/gdd.md)"
grep -qF '| Action | Input received | Success | Failure | Delay |' <<<"$section" || echoue "templates/game/gdd.md: no feedback table"
# The GDD and the framing questions in the flows (decisions 216, 219 to 221).
for s in brainstorming grilling; do
  for mot in '## Framing questions' 'docs/agents/harness.md'; do
    grep -qF -- "$mot" "skills/$s/SKILL.md" || echoue "skills/$s does not name \"$mot\""
  done
done
for mot in 'templates/game/gdd.md' 'comes before the spec' 'started before the GDD existed' '**GDD:**'; do
  grep -qF -- "$mot" skills/brainstorming/SKILL.md || echoue "skills/brainstorming does not name \"$mot\""
done
grep -qF 'pillar' skills/grilling/SKILL.md || echoue "skills/grilling does not name the pillars"
for mot in '`**GDD:**` line' 'docs: gdd' '**Playtest:**' 'the GDD, and merge it'; do
  grep -qF -- "$mot" skills/milestone/SKILL.md || echoue "skills/milestone does not name \"$mot\""
done
# The GDD is checked before the changelog is written.
awk '/docs: gdd/ { g = NR } /### Added/ && !c { c = NR } END { exit !(g && c && g <= c) }' skills/milestone/SKILL.md ||
  echoue "skills/milestone: the GDD is not checked before the changelog"
grep -qF '**Playtest:**' skills/planning/SKILL.md || echoue "skills/planning does not name **Playtest:**"
# Engine sheets (decisions 222, 227, 228, 235): the seven headings in order,
# the LFS file of each engine, the facts each sheet must give.
attendu=$'## Stack\n## Verification\n## Export\n## Git LFS\n## MCP\n## Prerequisites\n## CODING_STANDARDS.md sections'
for e in godot bevy phaser unity unreal; do
  f="references/engines/$e.md"
  [[ -f $f ]] || echoue "$f missing"
  [[ $(grep '^## ' "$f") == "$attendu" ]] || echoue "$f: headings: $(grep '^## ' "$f" | tr '\n' ',')"
  l="templates/game/lfs/$e.txt"
  [[ -s $l ]] || echoue "$l missing or empty"
  # A line is a *.<ext> pattern, or an exclusion !<pattern> (#117).
  grep -vqE '^(\*\.[A-Za-z0-9]+|![^ ]+)$' "$l" && echoue "$l: a line is neither a *.<ext> pattern nor an exclusion"
  section="$(awk '/^## / { dedans = ($0 == "## Git LFS") ; next } dedans' "$f")"
  grep -qF "templates/game/lfs/$e.txt" <<<"$section" || echoue "$f: the Git LFS section does not name $l"
done
for mot in GUT gdtoolkit .godot-version 'SCRIPT ERROR' 'C# has no tested template'; do
  grep -qF -- "$mot" references/engines/godot.md || echoue "references/engines/godot.md does not name \"$mot\""
done
grep -qF MinimalPlugins references/engines/bevy.md || echoue "references/engines/bevy.md does not name MinimalPlugins"
for mot in Playwright deployment; do
  grep -qF -- "$mot" references/engines/phaser.md || echoue "references/engines/phaser.md does not name \"$mot\""
done
for mot in -batchmode -runTests UNITY_LICENSE; do
  grep -qF -- "$mot" references/engines/unity.md || echoue "references/engines/unity.md does not name \"$mot\""
done
grep -qF BuildCookRun references/engines/unreal.md || echoue "references/engines/unreal.md does not name BuildCookRun"
# The engine at `init` (decision 223): the value, the engine-to-stack mapping,
# Phaser's browser and deployment.
for f in references/interview.md skills/init/SKILL.md; do
  for mot in engine= references/engines/ '`godot` gives `godot`' '`bevy` gives `rust`' '`phaser` gives `typescript`' '`unity` gives `unity`' '`unreal` gives `unreal`' browser=yes 'Phaser game'; do
    grep -qF -- "$mot" "$f" || echoue "$f does not name \"$mot\""
  done
done
grep -qF '| `engine` |' skills/init/SKILL.md || echoue "skills/init: no engine line in the values table"
# Creating a Godot project at `init` (decisions 224, 225).
grep -qE '^\| Godot \|' references/interview.md || echoue "references/interview.md: no Godot row in the creation table"
section="$(grep -F -- '- **Godot.**' references/interview.md || true)"
for mot in project.godot .godot-version addons/gut/ test/unit/ test/integration/ test/functional/ '"--", "--version"' GutTest 'game.sh" gut' export_presets.cfg; do
  grep -qF -- "$mot" <<<"$section" || echoue "references/interview.md: the Godot paragraph does not name \"$mot\""
done
grep -qF '**Godot.**' skills/init/SKILL.md || echoue "skills/init does not point to the Godot paragraph"
# GUT per Godot version (#112): the table that game.sh gut reads.
grep -qxF '### GUT versions' references/engines/godot.md || echoue "references/engines/godot.md: no GUT versions section"
grep -qF 'GUT 9.7.1' references/interview.md && echoue "references/interview.md: a fixed GUT version"
# Tool sheets (decision 229): the five headings in order, the LFS file of each
# tool. The game sheet states the GitHub quota (decision 233).
attendu=$'## Use\n## Export\n## Git LFS\n## MCP\n## Install'
for o in blender aseprite level-and-audio; do
  f="references/tools/$o.md"
  [[ -f $f ]] || echoue "$f missing"
  [[ $(grep '^## ' "$f") == "$attendu" ]] || echoue "$f: headings: $(grep '^## ' "$f" | tr '\n' ',')"
  l="templates/game/lfs/$o.txt"
  [[ -s $l ]] || echoue "$l missing or empty"
  grep -vqE '^\*\.[A-Za-z0-9]+$' "$l" && echoue "$l: a line is not a *.<ext> pattern"
  section="$(awk '/^## / { dedans = ($0 == "## Git LFS") ; next } dedans' "$f")"
  grep -qF "templates/game/lfs/$o.txt" <<<"$section" || echoue "$f: the Git LFS section does not name $l"
done
grep -qF -- '--background' references/tools/blender.md || echoue "references/tools/blender.md does not name --background"
grep -qF -- '--batch' references/tools/aseprite.md || echoue "references/tools/aseprite.md does not name --batch"
grep -qF '10 GiB' references/types/game.md || echoue "references/types/game.md does not state the LFS quota (10 GiB)"
# The tools at the framing, in doctor and at init (decisions 230, 232, 233).
for mot in '## Tools' 'game.sh" lfs' 'mattpocock-skills:wizard' 'Nothing is installed without it' 'references/tools/'; do
  grep -qF -- "$mot" skills/milestone/SKILL.md || echoue "skills/milestone does not name \"$mot\""
done
for mot in '`git lfs`' '`godot`, `godot (WSL)`' 'references/tools/'; do
  grep -qF -- "$mot" skills/doctor/SKILL.md || echoue "skills/doctor does not name \"$mot\""
done
grep -qF 'git lfs install --local --skip-repo' skills/init/SKILL.md || echoue "skills/init does not name git lfs install --local --skip-repo"
# MCP servers (decisions 235, 236): a non-empty `## MCP` section in each
# engine and tool sheet; the framing proposes them; doctor checks them; no
# check, CI job or template depends on one.
for f in references/engines/*.md references/tools/*.md; do
  awk '/^## / { dedans = ($0 == "## MCP"); next } dedans && NF { trouve = 1 } END { exit !trouve }' "$f" ||
    echoue "$f: the ## MCP section is missing or empty"
done
for mot in '.mcp.json' 'pinned version' 'local configuration' 'No verification step depends on an MCP server'; do
  grep -qF -- "$mot" skills/milestone/SKILL.md || echoue "skills/milestone does not name \"$mot\""
done
grep -qF '`mcp <name>`' skills/doctor/SKILL.md || echoue "skills/doctor does not name mcp <name>"
grep -qF 'No check depends on an MCP server' references/types/game.md || echoue "references/types/game.md does not say no check depends on an MCP server"
# The hashed requirements of tools/python/ list Semgrep's dependencies, `mcp`
# among them: they configure no server.
grep -rliF 'mcp' templates/ | grep -v '/tools/python/' && echoue "a file of templates/ names mcp"
# Delivery of 0.13 (decisions 239, 240): the guide page, the Playtest line in
# the tests page, and upgrade on a game.
[[ -f docs/guide/games.md ]] || echoue "docs/guide/games.md missing"
for mot in '## The game design document' '## Engines' '## Tools and assets' '## Git LFS' '## MCP servers' '10 GiB' '**Playtest:**'; do
  grep -qF -- "$mot" docs/guide/games.md || echoue "docs/guide/games.md does not name \"$mot\""
done
grep -qF '(games.md)' docs/guide/README.md || echoue "docs/guide/README.md does not list games.md"
grep -qF '(docs/guide/games.md)' README.md || echoue "README.md does not list the games page"
grep -qF '**Playtest:**' docs/guide/tests.md || echoue "docs/guide/tests.md does not name **Playtest:**"
for mot in 'engine question' 'game.sh" lfs' 'stack of the component does not change' '- **Engine**: <engine>.'; do
  grep -qF -- "$mot" skills/upgrade/SKILL.md || echoue "skills/upgrade does not name \"$mot\""
done
# New classes of the game sheet (decisions 237, 238), pointers to the sheets.
for mot in 'Feedback missing for an action' 'Logic tied to rendering' 'Asset path the export does not produce' 'Editor code from an unknown source' 'MCP server without a pinned version' 'references/engines/' 'references/tools/'; do
  grep -qF -- "$mot" references/types/game.md || echoue "references/types/game.md does not name \"$mot\""
done
# The interview and `init` name the keys of 0.8.
for cle in language deployment version_component; do
  grep -qF "$cle" references/interview.md || echoue "references/interview.md does not name $cle"
  grep -qF "| \`$cle\` |" skills/init/SKILL.md || echoue "skills/init: no $cle line in the values table"
done
grep -qF 'trusted publishing' skills/init/SKILL.md || echoue "skills/init: no reminder about trusted publishing"
# The interview and `init` follow the layers: no more `couches` key, the fifth
# field of `component=`, the full verification at the end of the setup.
grep -qF 'couches=' references/interview.md && echoue "references/interview.md keeps the couches= key"
grep -qF '| `couches` |' skills/init/SKILL.md && echoue "skills/init keeps the couches key"
for mot in '<launch>|<layers>' 'browser=yes' 'functional_project=' 'test:unit' 'test:integration' 'test:functional' '@vitest/coverage-v8' 'required-features = ["functional"]' 'tests/unit' 'tests/functional'; do
  grep -qF -- "$mot" references/interview.md || echoue "references/interview.md does not name \"$mot\""
done
for mot in '`browser`' '`functional_project`' '<launch>\|<layers>' 'check.sh --host --full'; do
  grep -qF -- "$mot" skills/init/SKILL.md || echoue "skills/init does not name \"$mot\""
done
grep -qF 'izanagi:reviewer-security' skills/review/SKILL.md || echoue "skills/review does not start izanagi:reviewer-security"
grep -qF 'Standards, Spec and Security' references/risk.md || echoue "references/risk.md: no Security reviewer at the high level"

# General rules per language: each file the index names exists, and each rule
# (`## R<n>. …`) has its `Source: …` line.
[[ -f references/languages/index.md ]] || echoue "references/languages/index.md missing"
fichiers_langage="$(grep -oE '`[a-z-]+\.md`' references/languages/index.md | tr -d '`' | sort -u)"
[[ -n $fichiers_langage ]] || echoue "references/languages/index.md names no file"
for f in $fichiers_langage; do
  [[ -f references/languages/$f ]] || echoue "references/languages/$f named by the index and missing"
  regles="$(grep -cE '^## R[0-9]+\. ' "references/languages/$f" || true)"
  sources="$(grep -cE '^Source: ' "references/languages/$f" || true)"
  ((regles >= 8)) || echoue "references/languages/$f: $regles rules, eight at least expected"
  ((regles == sources)) || echoue "references/languages/$f: $regles rules for $sources sources"
done

# The two layers of rules per language: the Standards reviewer and the implementer
# read them, and the flows that start them give them the path of the index.
for a in reviewer-standards implementer; do
  grep -qF 'docs/standards/' "agents/$a.md" || echoue "agents/$a.md does not read docs/standards/"
  grep -qF 'languages/index.md' "agents/$a.md" || echoue "agents/$a.md does not read the languages index"
done
for s in review task-loop task fix; do
  grep -qF 'references/languages/index.md' "skills/$s/SKILL.md" || echoue "skills/$s does not pass references/languages/index.md"
done

# The flows note the user's corrections in the journal, which the retrospective reads.
for s in task-loop task fix; do
  grep -qF 'Correction: ' "skills/$s/SKILL.md" || echoue "skills/$s does not note the corrections in the journal"
done

# Retrospective: `jalon` starts it at closing (with the Skill tool, so without
# disable-model-invocation), instead of `/retro`. `task` and `fix` ask the question.
[[ -z $(champ skills/retro/SKILL.md disable-model-invocation) ]] || echoue "skills/retro carries disable-model-invocation: jalon could not start it"
grep -qF 'izanagi:retro' skills/milestone/SKILL.md || echoue "the milestone closing does not start izanagi:retro"
grep -qF '/retro' skills/milestone/SKILL.md && echoue "the milestone closing still suggests /retro"
awk '/izanagi:retro/ { r = NR } /git rm -f --ignore-unmatch/ { s = NR } END { exit !(r && s && r < s) }' skills/milestone/SKILL.md ||
  echoue "the milestone closing deletes the journal before the retrospective"
for s in task fix; do
  grep -qF 'a lesson to keep?' "skills/$s/SKILL.md" || echoue "skills/$s does not ask the lesson question"
done
for mot in 'scripts/refusals.sh' 'scripts/history.sh' 'chore(izanagi)' 'Correction: ' 'docs/standards/' '## For the plugin' 'sensitive_paths' 'gh issue create'; do
  grep -qF -- "$mot" skills/retro/SKILL.md || echoue "skills/retro does not name \"$mot\""
done

# Rules going up to the plugin: never without the user. `contribute` only starts on
# their request, shows the diff and waits for their approval before pushing.
[[ $(champ skills/contribute/SKILL.md disable-model-invocation) == true ]] || echoue "skills/contribute can be started by the model"
for mot in '## For the plugin' 'repository' 'gh repo fork' 'language/<language>-' 'gh pr create' '**Agreement.**'; do
  grep -qF -- "$mot" skills/contribute/SKILL.md || echoue "skills/contribute does not name \"$mot\""
done
awk '/\*\*Agreement\.\*\*/ { a = NR } /git push/ { if (!p) p = NR } END { exit !(a && p && a < p) }' skills/contribute/SKILL.md ||
  echoue "skills/contribute pushes before the approval step"
awk '/\*\*Agreement\.\*\*/ { a = NR } /gh repo fork <repository>/ { if (!f) f = NR } END { exit !(a && f && a < f) }' skills/contribute/SKILL.md ||
  echoue "skills/contribute creates the fork before the approval step"
grep -qF '/izanagi:contribute' skills/milestone/SKILL.md || echoue "the milestone closing does not suggest /izanagi:contribute"
grep -qF '## For the plugin' skills/upgrade/SKILL.md || echoue "upgrade does not remove the rules the plugin took over"
# 0.11: `init` asks `team`, `upgrade` handles the 0.11.0 migration and its settings.json, `doctor` maps the new checks.
grep -qF '| `team` |' skills/init/SKILL.md || echoue "skills/init: no team line in the values table"
grep -qF 'Will other people take slices of milestones in this project, each from their own machine?' skills/init/SKILL.md || echoue "skills/init does not ask the team question"
grep -qF 'enabledPlugins' skills/init/SKILL.md || echoue "skills/init does not merge the plugin declaration into settings.json"
grep -qF '0.11.0' skills/upgrade/SKILL.md || echoue "skills/upgrade does not name 0.11.0"
grep -qF 'enabledPlugins' skills/upgrade/SKILL.md || echoue "skills/upgrade does not merge the plugin declaration into settings.json"
for mot in 'plugin declared' 'gh write access' '`team`'; do
  grep -qF -- "$mot" skills/doctor/SKILL.md || echoue "skills/doctor does not name \"$mot\""
done

# 0.14: `review` is a public command that the flows still start through the Skill tool.
grep -qF 'argument-hint:' skills/review/SKILL.md || echoue "skills/review has no argument-hint"
[[ -z $(champ skills/review/SKILL.md disable-model-invocation) ]] || echoue "skills/review carries disable-model-invocation: the flows could not start it"
[[ $(champ skills/review/SKILL.md description) == *'/izanagi:review'* ]] || echoue "skills/review: the description does not name /izanagi:review"
for s in task fix milestone task-loop; do
  grep -qF 'izanagi:review' "skills/$s/SKILL.md" || echoue "skills/$s does not start izanagi:review"
done
for mot in 'gh pr checkout' 'refs/remotes/origin/HEAD' 'made only of digits' 'what the change is meant to do' 'propose the `normal` level' 'skills/audit/SKILL.md' '`supply-chain`' 'without fix rounds' '/izanagi:init' 'gh pr diff' 'Record the starting branch' 'git switch <starting branch>' 'isCrossRepository,maintainerCanModify' 'viewerPermission' 'skip sections 4 to 6'; do
  grep -qF -- "$mot" skills/review/SKILL.md || echoue "skills/review does not name \"$mot\""
done
grep -qF '/izanagi:init' skills/audit/SKILL.md || echoue "skills/audit does not end with the line on /izanagi:init"
grep -qF 'same review as `/izanagi:review`' skills/milestone/SKILL.md || echoue "skills/milestone: convergent does not start the same review as /izanagi:review"

# Each `izanagi:<name>` reference names a skill or a subagent of the plugin.
while IFS= read -r nom; do
  [[ -f skills/$nom/SKILL.md || -f agents/$nom.md ]] || echoue "izanagi:$nom reference without a skill or a subagent"
done < <(grep -rhoE 'izanagi:[a-z][a-z-]*' skills agents references templates README.md | sed 's/^izanagi://' | sort -u)

# Test layers (0.7): the plan gives a layer to each seam and an acceptance line at
# the functional layer; `tdd` describes the layers, the double loop and the
# properties.
for mot in '- layer:' '<interface> (<layer>)' '**Acceptance:**' 'functional' 'harness.md'; do
  grep -qF -- "$mot" skills/planning/SKILL.md || echoue "skills/planning does not name \"$mot\""
done
# The plan review checks the signatures against the language rules, and the test data that git does not carry.
grep -qF 'references/languages/index.md' skills/planning/SKILL.md || echoue "the plan review does not read the language rules"
grep -qF '**Language rules.**' skills/planning/SKILL.md || echoue "the plan review has no language rules check"
grep -qF '**Test data:**' skills/planning/SKILL.md || echoue "the plan has no Test data line"
# Tracking commits (#110): none per task, the review round and the restore carry them.
grep -qF 'journal, task N' skills/task-loop/SKILL.md && echoue "skills/task-loop still commits the journal after each task"
grep -qF 'journal, slice N' skills/milestone/SKILL.md && echoue "skills/milestone still commits the slice journal alone"
grep -qF 'state.sh restore <milestone branch> --with <the slice journal>' skills/milestone/SKILL.md || echoue "skills/milestone does not restore with the journal"
grep -qF 'state.sh set slice=<N> round=0`, without `--commit`' skills/milestone/SKILL.md || echoue "skills/milestone commits the slice start"
grep -qF -- '--with <the plan>' skills/review/SKILL.md || echoue "skills/review does not commit the plan ticks of a slice"
grep -qF 'Never `git add -A`' agents/implementer.md || echoue "the implementer may sweep the journal into its commits"
# Boundary cases of a rule the plan writes (#111).
grep -qF '**An algorithm the plan writes.**' skills/planning/SKILL.md || echoue "skills/planning: no boundary cases for a rule the plan writes"
grep -qF 'one line per boundary case' skills/planning/SKILL.md || echoue "the plan review does not check the boundary cases"
# A fix in a milestone closes its issue by hand (#120).
grep -qF 'slices.sh" close <n> <PR number>' skills/fix/SKILL.md || echoue "skills/fix does not close the issue of a fix in a milestone"
# The Nits and Judgments applied after convergence get a Spec round (#121).
grep -qF '**Fixes applied after convergence.**' skills/review/SKILL.md || echoue "skills/review: applied Nits and Judgments not reviewed"
grep -qF 'does not count toward the cap' skills/review/SKILL.md || echoue "skills/review: the round after convergence counts toward the cap"
grep -qF '**Test data:**' skills/milestone/SKILL.md || echoue "the slices phase does not check the test data"
grep -F '5. **Targeted test**' skills/milestone/SKILL.md | grep -qF 'check that the data exists (`test -e <path>`), before the user runs anything' || echoue "the test data is not checked before the targeted test"
grep -qF 'layer of each seam' skills/planning/SKILL.md || echoue "the plan review does not check the layer of each seam"
grep -qF 'layer at each seam' skills/milestone/SKILL.md || echoue "the milestone plan phase does not require a layer for each seam"
for titre in '## Layers' '## Double loop' '## Properties'; do
  grep -qxF -- "$titre" skills/tdd/SKILL.md || echoue "skills/tdd has no \"$titre\" section"
done
for mot in 'check.sh --full' 'proptest' 'fast-check' 'hypothesis' 'tests/functional' 'first need'; do
  grep -qF -- "$mot" skills/tdd/SKILL.md || echoue "skills/tdd does not name \"$mot\""
done

# Full verification and layers in the flows (0.7).
for s in task-loop task fix; do
  grep -qF -- '--full' "skills/$s/SKILL.md" || echoue "skills/$s does not name --full"
done
grep -qF 'acceptance scenario' skills/task-loop/SKILL.md || echoue "task-loop does not start with the acceptance scenario"
grep -qF -- '- layer:' agents/reviewer-spec.md || echoue "reviewer-spec does not read the \"- layer:\" lines"
grep -qF 'lowest layer' agents/diagnostician.md || echoue "diagnostician does not name the lowest layer"
grep -qF 'layer of your seam' agents/implementer.md || echoue "implementer does not read the layer of its seam"
# Outside a milestone, the layer comes from the brief: task names it at framing and copies it.
grep -qF 'Read the layer of your seam in the plan or the brief' agents/implementer.md || echoue "implementer only reads the layer in the plan"
grep -E '^- \*\*the seam\*\*' skills/task/SKILL.md | grep -qF 'its layer' || echoue "the task framing does not name the layer of the seam"
grep -E "^2\. Write the implementer's brief" skills/task/SKILL.md | grep -qF 'the seam and its layer' || echoue "the task brief does not give the layer of the seam"

# Mutation in the review (0.7).
# `init` checks the mutation tool with the commands of doctor.sh, and falls back to `mutation=no`.
for c in 'cargo install cargo-mutants' 'npm install --save-dev @stryker-mutator/core @stryker-mutator/vitest-runner' 'uv add --dev mutmut'; do
  grep -qF "$c" scripts/doctor.sh || echoue "doctor.sh lost the install command: $c"
  grep -qF "$c" skills/init/SKILL.md || echoue "skills/init does not give the install command of doctor.sh: $c"
done
grep -qF 'mutation=no' skills/init/SKILL.md || echoue "skills/init does not fall back to mutation=no"
grep -qF 'cargo mutants --version' skills/init/SKILL.md || echoue "skills/init does not probe the mutation tool"
grep -qF 'mutation.txt' skills/review/SKILL.md || echoue "review does not name mutation.txt"
grep -qF 'Stryker' skills/review/SKILL.md || echoue "review does not say that Stryker runs the whole Vitest configuration"
for s in milestone task fix; do
  grep -qF 'mutation.sh' "skills/$s/SKILL.md" || echoue "skills/$s does not run mutation.sh"
done
grep -qF 'survivor' agents/reviewer-standards.md || echoue "reviewer-standards does not name the survivors"
grep -qF 'not mutated' agents/reviewer-standards.md || echoue "reviewer-standards does not handle the \"not mutated\" lines"
grep -qF 'mutation' references/risk.md || echoue "risk.md does not put mutation at the high level"
for s in task fix; do
  awk '/scripts\/risk\.sh/ { if (!r) r = NR } /scripts\/mutation\.sh/ { if (!m) m = NR } END { exit !(r && m && r < m) }' "skills/$s/SKILL.md" ||
    echoue "skills/$s does not run risk.sh before mutation.sh"
done

# Changelog, tag and deployment in the closings (0.8).
for mot in 'CHANGELOG.md' 'language' 'deploy.yml' 'release.yml'; do
  grep -qF "$mot" skills/milestone/SKILL.md || echoue "jalon does not name \"$mot\""
done
for mot in 'CHANGELOG.md' 'deploy.yml'; do
  grep -qF "$mot" skills/fix/SKILL.md || echoue "fix does not name \"$mot\""
done
grep -qF 'publish this fix?' skills/fix/SKILL.md || echoue "fix does not ask the question \"publish this fix?\""
grep -qF 'never publishes' skills/task/SKILL.md || echoue "task does not say that it does not publish"
for s in milestone fix task; do
  grep -qF '.github/pull_request_template.md' "skills/$s/SKILL.md" || echoue "skills/$s does not point to the PR template"
done
grep -qF 'Release' references/versions.md || echoue "versions.md has no \"Release\" paragraph"

# Order: the changelog before the merge, the tag after (0.8).
awk '/^[0-9]+\. Write the version section in `CHANGELOG\.md`/ { c = NR } /^[0-9]+\. Merge the PR into the main branch/ { m = NR } /^[0-9]+\. Go back to the up-to-date main branch\. Set the tag/ { t = NR } END { exit !(c && m && t && c < m && m < t) }' skills/milestone/SKILL.md ||
  echoue "jalon does not write the changelog before the merge and the tag after"
awk '/^[0-9]+\. \*\*Publishing\.\*\*/ { c = NR } /^[0-9]+\. Merge the PR into the main branch/ { m = NR } /^[0-9]+\. If the user wanted to publish, set the tag/ { t = NR } END { exit !(c && m && t && c < m && m < t) }' skills/fix/SKILL.md ||
  echoue "fix does not write the changelog before the merge and the tag after"
grep -F 'On a no' skills/fix/SKILL.md | grep -qF 'step 8 is skipped' || echoue "fix does not skip the tag step on a no"
if grep -F 'On a no' skills/fix/SKILL.md | grep -qE 'steps? 4'; then echoue "fix skips step 4 on a no"; fi

[[ -f NOTICE ]] || echoue "NOTICE missing"
for mot in 'Matt Pocock' 'Jesse Vincent' 'MIT'; do
  grep -qF "$mot" NOTICE || echoue "NOTICE does not cite \"$mot\""
done

# No flow offers a merge before the CI ends: each merge step points to the "Waiting
# for the CI" rule, which runs scripts/wait-ci.sh.
for s in milestone task fix; do
  grep -qF 'scripts/wait-ci.sh' "skills/$s/SKILL.md" || echoue "skills/$s does not wait for the CI before the merge"
  awk '/^[0-9]+\. .*[Mm]erge the PR/ && !/Waiting for the CI/ { bad = 1 } END { exit bad }' "skills/$s/SKILL.md" ||
    echoue "skills/$s: a step merges a PR without waiting for the CI"
done

# Decision 156: each skill and each subagent speaks and writes in the language of
# the `language` key.
for f in skills/*/SKILL.md agents/*.md; do
  grep -qF '`language`' "$f" || echoue "$f does not point to the language key"
done

# 0.11: one journal per slice, state restored before the merge, remote check
# (decisions 165 to 168).
grep -qF 'Depends on' skills/planning/SKILL.md || echoue "skills/planning does not name Depends on"
grep -qF -- '-t<N>.md' skills/task-loop/SKILL.md || echoue "skills/task-loop does not name the slice journal -t<N>.md"
grep -qF 'state.sh restore' skills/milestone/SKILL.md || echoue "skills/milestone does not restore the state before the merge"
grep -qF 'git fetch' skills/milestone/SKILL.md || echoue "skills/milestone does not run git fetch before a slice"
grep -qF 'git fetch' skills/review/SKILL.md || echoue "skills/review does not run git fetch before a slice review"
grep -qF -- '-t<N>.md' skills/retro/SKILL.md || echoue "skills/retro does not read the slice journals"
awk '/state.sh restore/ && /merge the PR into the milestone branch/ { a = index($0, "state.sh restore"); b = index($0, "merge the PR into the milestone branch"); ok = (a < b) } END { exit !ok }' skills/milestone/SKILL.md ||
  echoue "the slice merge does not restore the state before merging"

# 0.11, decisions 169 to 174: group mode in the flows.
for mot in 'slices.sh create' 'slices.sh close' 'slices.sh collaborators' 'slices.sh setup' 'slices.sh list' 'slices.sh assign' 'slices.sh edit' '**Issue:** #' 'whoami' '`owner`' 'In `group`'; do
  grep -qF -- "$mot" skills/milestone/SKILL.md || echoue "skills/milestone does not name \"$mot\""
done
awk '/slices.sh create/ { if (!c) c = NR } /\*\*Issue:\*\* #/ { if (!i) i = NR } /have its PR merged/ { if (!m) m = NR } END { exit !(c && i && m && c < i && i < m) }' skills/milestone/SKILL.md ||
  echoue "the plan phase does not write the issue numbers before the plan's PR is merged"
grep -qF 'slice issues' skills/status/SKILL.md || echoue "skills/status does not name the slice issues"
grep -qF 'group' skills/status/SKILL.md || echoue "skills/status does not say the slice issues are for group"
grep -qF 'gh label create slice' skills/init/SKILL.md || echoue "skills/init does not create the slice label"
grep -qF 'group' scripts/status.sh || echoue "scripts/status.sh does not read team"
grep -qF 'slices.sh drop' skills/milestone/SKILL.md || echoue "skills/milestone does not close a removed slice with slices.sh drop"
grep -qF 'gh issue close' skills/milestone/SKILL.md && echoue "skills/milestone closes an issue with gh directly"
grep -qF 'Picking the slice' skills/milestone/SKILL.md || echoue "skills/milestone does not say how a slice is picked in group"
grep -qF 'if and only if its plan has `**Issue:**` lines' skills/milestone/SKILL.md || echoue "skills/milestone does not say which milestones have slice issues"
grep -qF '`**Issue:**` lines' skills/status/SKILL.md || echoue "skills/status does not say which milestones list slice issues"

# Final review of 0.11: a fix on a slice branch writes the slice journal (decision 165).
grep -qF -- '-t<N>.md' skills/fix/SKILL.md || echoue "skills/fix does not name the slice journal -t<N>.md"

# 0.12, evidence bar (decisions 179, 180): four sections in order, the verdicts and
# the severities. NOTICE (decision 178): the source's commit and its MIT copyright.
f=references/security/evidence.md
[[ -f $f ]] || echoue "$f missing"
titres="$(grep -E '^## ' "$f" | tr -d '\r' | paste -sd '|' -)"
[[ $titres == "## What a finding names|## What is not a finding|## Verdicts|## Severity" ]] ||
  echoue "$f: sections differ from the four of the plan: $titres"
for mot in '`confirmed`' '`to validate`' '`rejected`' '`critical`' '`high`' '`medium`' '`low`'; do
  grep -qF -- "$mot" "$f" || echoue "$f does not name $mot"
done
f=references/security/NOTICE.md
[[ -f $f ]] || echoue "$f missing"
grep -qF 'c1c8a8c1471069fb0e188eeaff69b8e8db6564a8' "$f" || echoue "$f does not give the source's commit"
grep -qF 'Copyright (c) 2025-2026 Cloudflare, Inc.' "$f" || echoue "$f does not carry the MIT copyright"

# 0.12, classes and domains (decisions 181, 182): each class line has a slug; a slug
# names one class only (the same slug may come back in several type sheets with the
# same name); each sheet has 4 to 12 classes and a `Domains:` line naming known
# domains; each domain file has its headings.
domaines_connus=" supply-chain llm-agents auth-sessions data-isolation resource-exhaustion cloud-deployment native-memory "
motif_classe='^- `[a-z0-9]+(-[a-z0-9]+)*` \*\*[^*]+\.\*\* [^ ].*$'
# section <file> <heading>: the lines of a `##` section.
section() { awk -v s="## $2" '/^## / { dedans = ($0 == s) ; next } dedans' "$1" | tr -d '\r'; }
# classes <file> <heading>: checks the "- " lines of the section and prints `<slug>|<name>|<file>` for each.
classes() {
  local ligne slug nom
  while IFS= read -r ligne; do
    [[ $ligne == "- "* ]] || continue
    [[ $ligne =~ $motif_classe ]] || echoue "$1: class line without the slug form: $ligne"
    slug="${ligne#- \`}"; slug="${slug%%\`*}"
    nom="${ligne#*\*\*}"; nom="${nom%%\*\**}"
    echo "$slug|$nom|$1"
  done < <(section "$1" "$2")
}
for d in $domaines_connus; do
  [[ -f references/security/domains/$d.md ]] || echoue "references/security/domains/$d.md missing"
done
toutes=""
for f in references/security/domains/*.md; do
  d="$(basename "$f" .md)"
  [[ $domaines_connus == *" $d "* ]] || echoue "$f: unknown domain"
  grep -qx "# Domain: $d" "$f" || echoue "$f: no \"# Domain: $d\" heading"
  grep -qx '## When it applies' "$f" || echoue "$f: no ## When it applies section"
  lignes="$(classes "$f" Classes)" || exit 1
  [[ -n $lignes ]] || echoue "$f: no class"
  toutes+="$lignes"$'\n'
done
for t in references/types/*.md; do
  lignes="$(classes "$t" Security)" || exit 1
  n="$(grep -c . <<<"$lignes" || true)"
  ((n >= 4 && n <= 12)) || echoue "$t: $n classes, 4 to 12 expected"
  toutes+="$lignes"$'\n'
  ligne="$(section "$t" Security | grep '^Domains: ' || true)"
  [[ -n $ligne ]] || echoue "$t: no Domains: line in the Security section"
  for d in $(sed 's/^Domains: //; s/[.,]/ /g' <<<"$ligne"); do
    [[ $domaines_connus == *" $d "* ]] || echoue "$t: Domains names an unknown domain: $d"
  done
done
# One slug, one name; a slug of a domain file appears in that file only; no slug twice in a file.
conflits="$(awk -F'|' 'NF == 3 {
    if (($1, $3) in vu) print "twice in " $3 ": " $1; vu[$1, $3] = 1
    if ($1 in nom && nom[$1] != $2) print $1 ": two names, " nom[$1] " and " $2; nom[$1] = $2
    if ($3 ~ /domains\//) { if ($1 in dom && dom[$1] != $3) print $1 ": in two domain files"; dom[$1] = $3 }
    else typ[$1] = 1
  } END { for (s in dom) if (s in typ) print s ": in a domain file and a type sheet" }' <<<"$toutes")"
[[ -z $conflits ]] || echoue "class slugs: $conflits"

# 0.12, decision 183: init proposes the security domains.
for mot in '`security_domains`' '.claude-plugin/' '**Security domains**'; do
  grep -qF -- "$mot" skills/init/SKILL.md || echoue "skills/init does not name $mot"
done

# 0.12, decisions 184 to 186: a fresh verifier per Important security finding.
for mot in 'izanagi:security-verifier' '`to validate`' 'security verifiers started' 'evidence.md'; do
  grep -qF -- "$mot" skills/review/SKILL.md || echoue "skills/review does not name $mot"
done
for mot in 'evidence.md' 'Security domains' '`Principal`' '`Boundary`' '`Result`' '`Trace`'; do
  grep -qF -- "$mot" agents/reviewer-security.md || echoue "agents/reviewer-security.md does not name $mot"
done
for mot in 'evidence.md' '`confirmed`' '`to validate`' '`rejected`' 'refute'; do
  grep -qF -- "$mot" agents/security-verifier.md || echoue "agents/security-verifier.md does not name $mot"
done

# 0.12, decisions 187 to 199: the audit, its hunters and its checks.
for a in security-hunter security-verifier; do
  [[ $(champ "agents/$a.md" tools) == "Read, Grep, Glob" ]] || echoue "agents/$a.md: tools other than Read, Grep, Glob"
done
for mot in 'audit.sh new' 'audit.sh check' 'audit.sh prior' 'audit.sh visibility' 'izanagi:security-hunter' 'izanagi:security-verifier' 'Partial:' '/izanagi:fix' 'Explore' '`deferred`' '`out of scope`'; do
  grep -qF -- "$mot" skills/audit/SKILL.md || echoue "skills/audit does not name $mot"
done
for mot in 'evidence.md' '`hunt`' '`critic`' 'Checked:'; do
  grep -qF -- "$mot" agents/security-hunter.md || echoue "agents/security-hunter.md does not name $mot"
done

# 0.13.1, #99: the hunters see the earlier rejections, the verifiers the earlier record.
for mot in 'audit.sh rejected' 'audit.sh earlier' 'drift'; do
  grep -qF -- "$mot" skills/audit/SKILL.md || echoue "skills/audit does not name $mot"
done
grep -qF -- 'earlier rejections' agents/security-hunter.md || echoue "agents/security-hunter.md does not take the earlier rejections"
# The exact trace grammar (#123) and the critic's Read line (#124).
for f in agents/security-hunter.md agents/security-verifier.md references/security/evidence.md; do
  grep -qF -- '`path:first-last`' "$f" || echoue "$f does not give the trace grammar"
done
grep -qF -- 'a line `Read:`' agents/security-hunter.md || echoue "the critic does not list what it read"
grep -qF -- 'never a slug of your own' agents/security-hunter.md || echoue "the critic may invent a class slug"
grep -qF -- 'starts with a `Read:` line' skills/audit/SKILL.md || echoue "skills/audit does not check the critic's Read line"
grep -qF -- 'send the critic back once' skills/audit/SKILL.md || echoue "skills/audit does not send the critic back"
for mot in 'Changed because:' 'Earlier:'; do
  grep -qF -- "$mot" agents/security-verifier.md || echoue "agents/security-verifier.md does not name $mot"
done

# 0.12, decisions 200 and 201: the milestone proposes an audit and asks about a major version.
for mot in "/izanagi:audit" "Major version: yes" "Deployment" "Audit: declined"; do
  grep -qF -- "$mot" skills/milestone/SKILL.md || echoue "skills/milestone does not name $mot"
done
grep -qF "Major version" references/versions.md || echoue "references/versions.md does not name Major version"
awk '/Major version and audit/ { a = NR } /Run the verification on the milestone branch/ { v = NR } END { exit !(a && v && a < v) }' skills/milestone/SKILL.md ||
  echoue "skills/milestone: the audit is not proposed before the verification"
# The closing's step 2 reads the journal line to bump the major version.
grep -E '^2\. Bump the version' skills/milestone/SKILL.md | grep -qF 'Major version: yes' ||
  echoue "skills/milestone: step 2 of the closing does not bump the major on Major version: yes"
for mot in "git tag -l 'v*'" 'carries a command'; do
  grep -qF -- "$mot" skills/milestone/SKILL.md || echoue "skills/milestone: the audit proposal does not name $mot"
done

# 0.12, decision 203: upgrade handles the 0.12.0 migration.
for mot in "0.12.0" "Security domains"; do
  grep -qF -- "$mot" skills/upgrade/SKILL.md || echoue "skills/upgrade does not name $mot"
done

# 0.12, decisions 210 to 213: the flows read the CVE alerts.
[[ -f references/cve-alerts.md ]] || echoue "references/cve-alerts.md missing"
for mot in 'cve.sh" list' 'cve.sh" check' 'dismissed_reason=' 'tolerable_risk' 'not_used' 'CVE gate: skipped'; do
  grep -qF -- "$mot" references/cve-alerts.md || echoue "references/cve-alerts.md does not name $mot"
done
for s in milestone task fix; do
  grep -qF 'cve.sh" list' "skills/$s/SKILL.md" || echoue "skills/$s does not run cve.sh list"
  grep -qF 'references/cve-alerts.md' "skills/$s/SKILL.md" || echoue "skills/$s does not point to references/cve-alerts.md"
done
for s in milestone fix; do
  grep -qF 'cve.sh" check' "skills/$s/SKILL.md" || echoue "skills/$s does not run cve.sh check"
done
# The gate is in step 1 of the closing, and in phase 5 next to the audit.
grep -E '^1\. Run `state.sh set phase=closing' skills/milestone/SKILL.md | grep -qF 'cve.sh" check' ||
  echoue "skills/milestone: the CVE gate is not in step 1 of the closing"
awk '/Major version and audit/ { a = NR } /cve.sh" check/ && !c { c = NR } /Run the verification on the milestone branch/ { v = NR } END { exit !(a && c && a < c && c < v) }' skills/milestone/SKILL.md ||
  echoue "skills/milestone: cve.sh check is not next to the audit proposal"
# The fix passes the gate before its tag.
grep -E '^3\. \*\*Publishing' skills/fix/SKILL.md | grep -qF 'cve.sh" check' || echoue "skills/fix: the CVE gate is not before the tag"
grep -qF 'vulnerability-alerts' skills/init/SKILL.md || echoue "skills/init does not propose the Dependabot alerts"
grep -qF 'status.sh" --cve' skills/status/SKILL.md || echoue "skills/status does not run status.sh --cve"
for mot in 'cve thresholds' 'dependabot alerts'; do
  grep -qF -- "| \`$mot\` |" skills/doctor/SKILL.md || echoue "skills/doctor has no row $mot"
done

# 0.14, decisions 254 to 256: the plugin's own CI runs the suites on Linux and Windows.
f=.github/workflows/tests.yml
[[ -f $f ]] || echoue "$f missing"
grep -qE '^  pull_request:' "$f" || echoue "$f does not run on pull_request"
awk '/^  push:/ { p = 1; next } p && /branches:/ { print; exit }' "$f" | grep -qE '\[ *main *\]' || echoue "$f does not run on push to main"
perm="$(awk '/^permissions:/ { d = 1; next } d && /^[^ ]/ { exit } d && NF' "$f" | tr -d ' \r')"
[[ $perm == "contents:read" ]] || echoue "$f: permissions other than contents: read: $perm"
grep -qE '^ +permissions:' "$f" && echoue "$f: a job widens the permissions"
sansep="$(grep -E '^[[:space:]-]*uses:' "$f" | grep -vE 'uses: [^@ ]+@[0-9a-f]{40}( |$)' || true)"
[[ -z $sansep ]] || echoue "$f: an action is not pinned by a 40-character SHA: $sansep"
grep -qE '^[[:space:]-]*uses:' "$f" || echoue "$f uses no action"
grep -qF 'secrets.' "$f" && echoue "$f names a secret"
grep -qF 'ubuntu-latest' "$f" && grep -qF 'windows-latest' "$f" || echoue "$f: the matrix does not name ubuntu-latest and windows-latest"
for s in install check-contract skills state hooks risk audit cve tools; do
  grep -qF "tests/$s.sh" "$f" || echoue "$f does not run tests/$s.sh"
done
grep -qE '^    timeout-minutes: 60$' "$f" || echoue "$f has no timeout-minutes: 60"
grep -qF 'claude plugin validate .' "$f" || echoue "$f does not run claude plugin validate ."
grep -B3 'claude plugin validate \.' "$f" | grep -qE "if: runner\.os == 'Linux'" || echoue "$f: validate is not limited to Linux"

# 0.14, decisions 249 to 252: doctor reports the agent configuration; the user's own
# files give `warn` lines after the gaps, which are not gaps, and are never edited.
for mot in '`warn`' 'after the gaps' 'not gaps' '~/.claude/' '~/.claude.json' 'shows the change' '`agent project <file>`' '`agent user <file>`'; do
  grep -qF -- "$mot" skills/doctor/SKILL.md || echoue "skills/doctor does not say \"$mot\""
done

# 0.14, decisions 257 to 259: the guide and the README describe the adoption path.
grep -qF '| `/izanagi:review' README.md || echoue "README: no /izanagi:review row in the skills table"
grep -E '^\| `/izanagi:doctor`' README.md | grep -qF 'any git repository' || echoue "README: the doctor row does not say any git repository"
grep -qE '^\| 0\.14 \|' README.md || echoue "README: the roadmap has no 0.14 row"
grep -qF '### Next: 0.14' README.md && echoue "README: 0.14 is still under Next"
# 1.0, decision 148: the roadmap says the criterion is met.
grep -qE '^\| 1\.0 \|' README.md || echoue "README: the roadmap has no 1.0 row"
grep -qF 'One condition is left' README.md && echoue "README: 1.0 still has a condition left"
grep -qF '## Trying Izanagi without init' docs/guide/getting-started.md || echoue "getting-started: no section 'Trying Izanagi without init'"
grep -qF '/izanagi:review' docs/guide/flows.md || echoue "flows: no /izanagi:review"
for mot in '`warn`' 'bypassPermissions' 'Agent configuration'; do
  grep -qF -- "$mot" docs/guide/guardrails.md || echoue "guardrails does not say \"$mot\""
done
grep -qF '## [0.14.0]' CHANGELOG.md || echoue "CHANGELOG: no 0.14.0 section"
for f in .claude-plugin/plugin.json .claude-plugin/marketplace.json; do
  grep -qF '"version": "1.0.0"' "$f" || echoue "$f is not at 1.0.0"
done
[[ ! -e scripts/migrations/0.14.0.sh ]] || echoue "0.14.0 has no migration script"
grep -qF '## [1.0.0]' CHANGELOG.md || echoue "CHANGELOG: no 1.0.0 section"
[[ ! -e scripts/migrations/1.0.0.sh ]] || echoue "1.0.0 has no migration script"

echo "skills.sh: all cases pass"
