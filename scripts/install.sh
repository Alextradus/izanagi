#!/usr/bin/env bash
# Sets up Izanagi's templates in a project, without overwriting anything.
#
#   install.sh <project> <values-file>
#
# The values file carries one value per line (`key=value`), including
# `component=<name>|<path>|<stack>|<launch>|<layers>[|<old>]` (repeatable, one per
# component; `<layers>` taken from `unit,integration,functional`, empty means
# `unit`; `<old>`, which upgrade gives, is the old test command: the unit step
# keeps it as long as the template's unit layer cannot run, see unit_ready),
# `functional_project=<folder>|<command>` (optional),
# `browser` (`yes` when a functional layer uses Playwright,
# `no` by default) and `systems` (subset of `linux,windows,macos`). Without a
# `component=` line, `stack=<p>` (other than `none`; `pile=` in 0.1) creates the
# component `<p>|.|<p>|`.
# The values stack up in this order: templates/core/defaults.env,
# templates/<stack>/defaults.env of each stack, then the file given as an
# argument. `izanagi_version` is the plugin's version, unless the values file
# gives it. `hook_push` and `hook_verification` are `block` or `warn`,
# `hook_destructive` is `ask`, `block` or `warn`. `mutation` is `yes` when every
# component's stack has a template, `no` otherwise, unless the values file gives
# it. `version_component` names the component whose version release.yml reads
# (empty: the first one); an unknown name exits with 1.
# config.env carries the effective value, `language` (`en` by default) and it.
# `team` is `solo` (default) or `group`; another value exits with 2. `group` also
# sets up templates/group/ (CONTRIBUTING.md).
#
# For each template, one line:
#   created    <path>   the file was missing, it is set up
#   identical  <path>   the file exists and equals the template
#   different  <path>   the file exists and differs; the diff is in the report
#                       folder printed at the end
# Exits with an error, writing nothing, if a template keeps a `{{key}}` without a value.
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "usage: install.sh <project> <values-file>" >&2
  exit 2
fi

racine="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
. "$racine/scripts/lib.sh"
cible="$(cd "$1" && pwd)"
rapport="$(mktemp -d)"
# Copy: the file is read twice, and it can be a pipe.
valeurs_utilisateur="$rapport/valeurs"
cat "$2" >"$valeurs_utilisateur"

declare -A valeurs=()

lire_valeurs() {
  local ligne cle
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    [[ -z $ligne || $ligne == \#* ]] && continue
    cle="${ligne%%=*}"
    if [[ ! $cle =~ ^[a-z_]+$ || $ligne != *=* ]]; then
      echo "install.sh: unreadable line in $1: $ligne" >&2
      exit 2
    fi
    [[ $cle == composant ]] && continue
    valeurs[$cle]="${ligne#*=}"
  done <"$1"
}

lire_valeurs "$racine/templates/core/defaults.env"
pile_demandee="$(grep -E '^(stack|pile)=' "$valeurs_utilisateur" | tail -1 | cut -d= -f2- | tr -d '\r' || true)"
pile="${pile_demandee:-none}"
# `aucune`: the 0.1 value.
[[ $pile == aucune ]] && pile=none
# `stack` also names a templates folder: the reserved folders, set up according
# to other keys, are not stacks. Without this refusal, `stack=vault` with a
# `component=` line would set up `vault.md` without a vault.
if [[ $pile != none && ( ! $pile =~ ^[a-z0-9-]+$ || $pile =~ ^(core|code|vault|multi)$ ) ]]; then
  echo "install.sh: stack \"$pile\" refused" >&2
  exit 2
fi
if [[ $pile != none && ! -d $racine/templates/$pile ]]; then
  echo "install.sh: no template for the stack \"$pile\"" >&2
  exit 2
fi

# Components: `name|path|stack|launch|layers`, in the file's order.
declare -a composants=()
while IFS= read -r ligne; do
  composants+=("${ligne%$'\r'}")
done < <(grep -E '^component=' "$valeurs_utilisateur" | cut -d= -f2- || true)
if [[ ${#composants[@]} -eq 0 && $pile != none ]]; then
  composants=("$pile|.|$pile|")
fi

# Validation before any write. The components' stack names are used as templates
# folder names: no `/` nor `..`, and not a reserved folder.
declare -A noms_vus=()
# Characters that would break the `cd "path"` of check.sh.
chemin_interdit='["$`\]'
for entree in "${composants[@]}"; do
  IFS='|' read -r c_nom c_chemin c_pile c_lancement c_couches c_ancienne <<<"$entree"
  if [[ ! $c_nom =~ ^[a-z0-9-]+$ ]]; then
    echo "install.sh: component \"$c_nom\" refused: the name follows [a-z0-9-]+" >&2
    exit 2
  fi
  if [[ -n ${noms_vus[$c_nom]:-} ]]; then
    echo "install.sh: component \"$c_nom\" refused: duplicate name" >&2
    exit 2
  fi
  noms_vus[$c_nom]=1
  if [[ -z $c_chemin || $c_chemin == /* || $c_chemin =~ $chemin_interdit || /$c_chemin/ == */../* ]]; then
    echo "install.sh: path \"$c_chemin\" of component $c_nom refused: relative to the root, without \" \$ \` \ or .." >&2
    exit 2
  fi
  if [[ ! $c_pile =~ ^[a-z0-9-]+$ || $c_pile =~ ^(none|aucune|core|code|vault|multi)$ ]]; then
    echo "install.sh: stack \"$c_pile\" of component $c_nom refused" >&2
    exit 2
  fi
  IFS=',' read -r -a liste_couches <<<"$c_couches"
  for c in "${liste_couches[@]}"; do
    c="${c// /}"
    if [[ -n $c && ! $c =~ ^(unit|integration|functional)$ ]]; then
      echo "install.sh: layer \"$c\" of component $c_nom refused" >&2
      exit 1
    fi
  done
done

# Declared layers of a component, in the order unit, integration, functional,
# separated by spaces. Takes the fifth field of `component=`; empty, it is `unit`.
couches_de() {
  local champ=",${1// /}," c sortie=""
  for c in unit integration functional; do
    [[ $champ == *",$c,"* ]] && sortie+="${sortie:+ }$c"
  done
  printf '%s' "${sortie:-unit}"
}

# Project functional entry: `folder|command`, the command at the root.
fonctionnel_projet="$(grep -E '^functional_project=' "$valeurs_utilisateur" | tail -1 | cut -d= -f2- | tr -d '\r' || true)"
if [[ -n $fonctionnel_projet && ( $fonctionnel_projet != *'|'* || -z ${fonctionnel_projet%%|*} || -z ${fonctionnel_projet#*|} ) ]]; then
  echo "install.sh: functional_project \"$fonctionnel_projet\" refused: <folder>|<command>" >&2
  exit 2
fi
# `verify_project_functional` and the `- layer: project` line belong to the project entry.
if [[ -n $fonctionnel_projet && -n ${noms_vus[project]:-} ]]; then
  echo "install.sh: component \"project\" refused: the name means the functional_project entry" >&2
  exit 2
fi

# unit_ready <stack> <component folder>: returns 0 if the template's unit layer
# can run in the folder. Python: a test in tests/unit/.
# TypeScript: a `test:unit` script in package.json. The other stacks do not
# depend on a folder or have no template: 0.
unit_ready() {
  case "$1" in
    python) [[ -n $(find "$2/tests/unit" -type f \( -name 'test_*.py' -o -name '*_test.py' \) 2>/dev/null | head -1) ]] ;;
    typescript) grep -qF '"test:unit"' "$2/package.json" 2>/dev/null ;;
    *) return 0 ;;
  esac
}

# Systems of the CI and of check.sh.
systemes_demandes="$(grep -E '^systems=' "$valeurs_utilisateur" | tail -1 | cut -d= -f2- | tr -d '\r' || true)"
systemes="${systemes_demandes:-$(sed -n 's/^systems=//p' "$racine/templates/core/defaults.env" | tr -d '\r')}"
ci_os=""
IFS=',' read -r -a liste_systemes <<<"$systemes"
[[ ${#liste_systemes[@]} -gt 0 ]] || liste_systemes=("")
for s in "${liste_systemes[@]}"; do
  case "$s" in
    linux) os=ubuntu-latest ;;
    windows) os=windows-latest ;;
    macos) os=macos-latest ;;
    *)
      echo "install.sh: systems \"$systemes\" refused: linux, windows or macos, separated by commas" >&2
      exit 2
      ;;
  esac
  ci_os+="${ci_os:+, }$os"
done
valeurs[systems]="$systemes"
valeurs[ci_os]="[$ci_os]"

# Default values of each stack used (requested stack, then components).
declare -A piles_lues=()
union=""
for p in "${composants[@]}"; do
  IFS='|' read -r _ _ p _ <<<"$p"
  [[ $p == none || -n ${piles_lues[$p]:-} ]] && continue
  piles_lues[$p]=1
  if [[ -f $racine/templates/$p/defaults.env ]]; then
    lire_valeurs "$racine/templates/$p/defaults.env"
    # `review_excluded`: union of the stacks, in the components' order.
    IFS=',' read -r -a elements <<<"${valeurs[review_excluded]}"
    for e in "${elements[@]}"; do
      e="${e# }"
      [[ -n $e && ", $union, " != *", $e, "* ]] && union+="${union:+, }$e"
    done
  fi
done
[[ -n $union ]] && valeurs[review_excluded]="$union"
# Several components: the default manual test is dev.sh, unless the values file
# gives one.
[[ ${#composants[@]} -ge 2 ]] && valeurs[manual_test]=scripts/dev.sh
lire_valeurs "$valeurs_utilisateur"
# Set again: the values file must not overwrite the computed values.
valeurs[systems]="$systemes"
valeurs[ci_os]="[$ci_os]"

# `version_component`: the component that carries the project's version, read by
# release.yml. Empty, it is the first component.
if [[ -n ${valeurs[version_component]:-} && -z ${noms_vus[${valeurs[version_component]}]:-} ]]; then
  echo "install.sh: version_component \"${valeurs[version_component]}\" is not a component" >&2
  exit 1
fi
# The effective value goes into config.env, so that upgrade finds it again: the
# given name, otherwise the first component, otherwise nothing.
if [[ -z ${valeurs[version_component]:-} && ${#composants[@]} -gt 0 ]]; then
  valeurs[version_component]="${composants[0]%%|*}"
fi

# `branch` goes between quotes in the CI's YAML: a `"` or a `\` would break the
# string. Git accepts them, the template does not.
if [[ ${valeurs[branch]:-} == *[\"\\]* ]]; then
  echo "install.sh: branch \"${valeurs[branch]}\" refused: a \" or a \\ would break the CI YAML" >&2
  exit 2
fi

# Hook keys: two allowed values, checked before any write.
for cle_hook in hook_push hook_verification; do
  if [[ ! ${valeurs[$cle_hook]:-} =~ ^(block|warn)$ ]]; then
    echo "install.sh: $cle_hook \"${valeurs[$cle_hook]:-}\" refused: block or warn" >&2
    exit 2
  fi
done
if [[ ! ${valeurs[hook_destructive]:-} =~ ^(ask|block|warn)$ ]]; then
  echo "install.sh: hook_destructive \"${valeurs[hook_destructive]:-}\" refused: ask, block or warn" >&2
  exit 2
fi
# `browser=yes`: a functional layer uses Playwright.
if [[ ! ${valeurs[browser]:-} =~ ^(yes|no)$ ]]; then
  echo "install.sh: browser \"${valeurs[browser]:-}\" refused: yes or no" >&2
  exit 2
fi
# The engine (decision 223): a game only, among the sheets of
# references/engines/ and `none`. A game without the value gets `none`.
if [[ ${valeurs[type]:-} == game ]]; then
  valeurs[engine]="${valeurs[engine]:-none}"
  if [[ ${valeurs[engine]} != none && ( ! ${valeurs[engine]} =~ ^[a-z0-9-]+$ || ! -f $racine/references/engines/${valeurs[engine]}.md ) ]]; then
    moteurs=""
    for f in "$racine"/references/engines/*.md; do
      f="${f##*/}"
      moteurs+="${moteurs:+, }${f%.md}"
    done
    echo "install.sh: engine \"${valeurs[engine]}\" refused: none or one of $moteurs" >&2
    exit 2
  fi
elif [[ -n ${valeurs[engine]:-} ]]; then
  echo "install.sh: engine \"${valeurs[engine]}\" refused: only a game has an engine" >&2
  exit 2
fi
# Version of the set-up framework: the plugin's, unless the values file gives it.
valeurs[izanagi_version]="${valeurs[izanagi_version]:-$(plugin_version)}"
# Sensitive paths: empty if the values file does not give them.
valeurs[sensitive_paths]="${valeurs[sensitive_paths]:-}"

# Derived values. The script computes `vault_line`, even if the values file gives it.
# `project_folder`: a folder name safe in shell, made only of `[a-z0-9._-]`. The
# values file can give it; otherwise it is derived from `project` (`My Project`
# gives `my-project`).
# The filter works byte by byte in the C locale: an accented letter or an
# apostrophe becomes a hyphen, whatever the caller's locale.
dossier_sur() {
  local d
  d="$(printf '%s' "$1" | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -cs 'a-z0-9._-' '-')"
  d="${d#-}"
  printf '%s' "${d%-}"
}
source_dossier="${valeurs[project_folder]:-${valeurs[project]:-}}"
if [[ -n $source_dossier ]]; then
  valeurs[project_folder]="$(dossier_sur "$source_dossier")"
  [[ -n ${valeurs[project_folder]} ]] || valeurs[project_folder]=project
fi
# `vault_line`: the CLAUDE.md line that points to the vault, or nothing.
if [[ ${valeurs[vault]:-no} == no ]]; then
  valeurs[vault_line]=""
else
  valeurs[vault_line]="- Obsidian vault: \`${valeurs[vault]}\`, kept up to date as you go according to \`docs/agents/vault.md\`."
fi

# Templates folders to set up, from the most general to the most specific.
sources=("$racine/templates/core")
[[ $pile != none ]] && sources+=("$racine/templates/$pile")
[[ ${#composants[@]} -gt 0 ]] && sources+=("$racine/templates/code")
[[ ${#composants[@]} -ge 2 ]] && sources+=("$racine/templates/multi")
[[ ${valeurs[vault]:-no} != no ]] && sources+=("$racine/templates/vault")
[[ ${valeurs[team]} == group ]] && sources+=("$racine/templates/group")

# Renders a template on standard output. A line reduced to a `{{key}}` with an
# empty value disappears entirely.
rendre() {
  local texte cle
  texte="$(cat "$1"; printf x)"
  texte="${texte%x}"
  for cle in "${!valeurs[@]}"; do
    if [[ -z ${valeurs[$cle]} ]]; then
      # The whole line only: `key={{key}}` keeps its newline.
      texte="${texte//$'\n'"{{$cle}}"$'\n'/$'\n'}"
      if [[ $texte == "{{$cle}}"$'\n'* ]]; then texte="${texte#"{{$cle}}"$'\n'}"; fi
    fi
    texte="${texte//"{{$cle}}"/"${valeurs[$cle]}"}"
  done
  printf '%s' "$texte"
}

# Renders a fragment with only the given keys (`key=value`).
rendre_fragment() {
  local texte kv f="$1"
  shift
  texte="$(cat "$f"; printf x)"
  texte="${texte%x}"
  for kv in "$@"; do
    texte="${texte//"{{${kv%%=*}}}"/"${kv#*=}"}"
  done
  printf '%s' "$texte"
}

# Fragment of a stack, or the core's when the stack has no template.
fragment() {
  if [[ -f $racine/templates/$2/fragments/$1 ]]; then
    printf '%s' "$racine/templates/$2/fragments/$1"
  else
    printf '%s' "$racine/templates/core/fragments/$1"
  fi
}

# Guard of the functional steps that use Playwright, when `browser=yes`: the CI
# passes IZANAGI_BROWSER=no to the systems without a browser. The step runs in a
# subshell: `exit 0` only leaves it.
garde_navigateur() {
  printf '%s\n' \
    '    if [[ ${IZANAGI_BROWSER:-} == no ]]; then' \
    "      echo \"-- $1: functional: no browser on this system, skipped\"" \
    '      exit 0' \
    '    fi'
}

# Coverage of a component by its stack: clearing of earlier measurements
# (`couv_prep`) and summary (`couv_resume`), for prepare_coverage and
# summarize_coverage of check.sh. The measurement commands are in the `test-*.sh` fragments.
couverture_de() {
  local nom="$1" chemin="$2" pile="$3" couches=" $4 "
  couv_prep=""
  couv_resume=""
  case "$pile" in
    rust)
      couv_prep="  (cd \"$chemin\" && cargo llvm-cov clean --workspace)"
      couv_resume="  component_coverage $nom rust \"$chemin\" cargo llvm-cov report"
      ;;
    typescript)
      couv_prep="  rm -rf \"$chemin/node_modules/.izanagi-coverage\""
      # The functional layer does not measure: without unit or integration, there
      # is no report to merge.
      if [[ $couches == *" unit "* || $couches == *" integration "* ]]; then
        couv_resume="  component_coverage $nom typescript \"$chemin\" npx vitest run --merge-reports=node_modules/.izanagi-coverage/blob --coverage --coverage.reporter=text-summary --coverage.reportsDirectory=node_modules/.izanagi-coverage/report"
      else
        couv_resume="  component_coverage $nom typescript \"$chemin\" echo \"no measurement: the functional layer alone does not measure\""
      fi
      ;;
    python)
      couv_prep="  rm -f \"$chemin/.coverage\""
      couv_resume="  component_coverage $nom python \"$chemin\" uv run --with pytest-cov==7.1.0 coverage report"
      ;;
    *)
      couv_resume="  component_coverage $nom $pile \"$chemin\" echo \"no coverage measurement for $pile\""
      ;;
  esac
}

# Computed values: sections, calls and CI install of the components.
preparations_couverture=""
resumes_couverture=""
ci_couverture=""
ci_playwright=""
declare -A couverture_vus=() playwright_vus=()
# Adds the install of the Playwright browsers for a folder, once.
# The fragment's comments only go with the first step.
ajouter_playwright() {
  local etape
  [[ -n ${playwright_vus[$1]:-} ]] && return 0
  playwright_vus[$1]=1
  etape="$(rendre_fragment "$racine/templates/core/fragments/ci-playwright.yml" "path=$1")"
  [[ -n $ci_playwright ]] && etape="$(grep -v '^ *#' <<<"$etape")"
  ci_playwright+="${ci_playwright:+$'\n'}$etape"
}
sections=""
appels=""
appels_complets=""
lancements=""
tableau=""
lignes_composants=""
tableau_couches=""
lignes_couches=""
ci_setup=""
ci_audit=""
declare -a a_ecrire=() resume=()
declare -A setup_vus=()
for entree in "${composants[@]}"; do
  IFS='|' read -r c_nom c_chemin c_pile c_lancement c_couches c_ancienne <<<"$entree"
  c_id="${c_nom//-/_}"
  cles=("component=$c_nom" "id=$c_id" "path=$c_chemin" "stack=$c_pile")
  # One step per declared layer: unit and integration in the section, functional
  # in a separate function, which only `--full` calls.
  etapes=""
  fonctionnelle=""
  declarees=" $(couches_de "$c_couches") "
  # Old test command (sixth field): the unit step keeps it as long as the
  # template's unit layer cannot run in the project.
  ancienne=""
  # `to define` (`à préciser` before 0.10): the 0.7.0 migration found no `tests`
  # step in check.sh.
  [[ -n ${c_ancienne:-} && $c_ancienne != 'to define' && $c_ancienne != 'à préciser' ]] && ! unit_ready "$c_pile" "$cible/$c_chemin" && ancienne="$c_ancienne"
  for couche in unit integration functional; do
    declaree=0
    [[ $declarees == *" $couche "* ]] && declaree=1
    commande_couche=""
    [[ $couche == unit ]] && commande_couche="$ancienne"
    render_layer "$c_nom" "$c_chemin" "$c_pile" "$couche" "$declaree" "$commande_couche"
    tableau_couches+="${tableau_couches:+$'\n'}$layer_row"
    [[ $declaree -eq 1 ]] || continue
    lignes_couches+="${lignes_couches:+$'\n'}$layer_line"
    if [[ -n $commande_couche ]]; then
      etape="    # Old command of the project: the template's unit layer does not have its tests yet."$'\n'"    echo \"-- $c_nom: unit\""$'\n'"    $commande_couche"
    else
      etape="$(rendre_fragment "$(fragment "test-$couche.sh" "$c_pile")" "${cles[@]}")"
    fi
    if [[ $couche == functional ]]; then
      # TypeScript: the functional layer can use Playwright.
      if [[ ${valeurs[browser]} == yes && $c_pile == typescript ]]; then
        etape="$(garde_navigateur "$c_nom")"$'\n'"$etape"
        ajouter_playwright "$c_chemin"
      fi
      fonctionnelle="verify_${c_id}_functional() {"$'\n'"  ("$'\n'"    cd \"$c_chemin\""$'\n'"$etape"$'\n'"  )"$'\n'"}"
      appels_complets+="${appels_complets:+$'\n'}  verify_${c_id}_functional"
    else
      etapes+="${etapes:+$'\n'}$etape"
    fi
  done
  sections+="${sections:+$'\n\n'}$(rendre_fragment "$(fragment check-section.sh "$c_pile")" "steps=$etapes" "${cles[@]}")"
  [[ -n $fonctionnelle ]] && sections+=$'\n\n'"$fonctionnelle"
  tableau+="${tableau:+$'\n'}| $c_nom | \`$c_chemin\` | $c_pile | ${c_lancement:+\`$c_lancement\`} |"
  lignes_composants+="${lignes_composants:+$'\n'}- component: $c_nom | $c_chemin | $c_pile |${c_lancement:+ $c_lancement}"
  [[ -n $c_lancement ]] && lancements+="${lancements:+$'\n'}(cd \"$c_chemin\" && $c_lancement) &"$'\n''pids+=("$!")'
  appels+="${appels:+$'\n'}  verify_$c_id"
  if [[ -z ${setup_vus[$c_pile]:-} ]]; then
    setup_vus[$c_pile]=1
    ci_setup+="${ci_setup:+$'\n'}$(rendre_fragment "$(fragment ci-setup.yml "$c_pile")" "stack=$c_pile" "path=$c_chemin")"
  fi
  # Coverage: stack tools in CI (once per stack), clearing and summary per component.
  if [[ -z ${couverture_vus[$c_pile]:-} ]]; then
    couverture_vus[$c_pile]=1
    if [[ -f $racine/templates/$c_pile/fragments/ci-coverage.yml ]]; then
      ci_couverture+="${ci_couverture:+$'\n'}$(cat "$racine/templates/$c_pile/fragments/ci-coverage.yml")"
    fi
  fi
  couverture_de "$c_nom" "$c_chemin" "$c_pile" "$declarees"
  [[ -n $couv_prep ]] && preparations_couverture+="${preparations_couverture:+$'\n'}$couv_prep"
  resumes_couverture+="${resumes_couverture:+$'\n'}$couv_resume"
  # Dependency audit: one block per component, in its folder.
  ci_audit+="${ci_audit:+$'\n'}$(rendre_fragment "$(fragment ci-audit.yml "$c_pile")" \
    "component=$c_nom" "id=$c_id" "path=$c_chemin" "stack=$c_pile")"
  [[ -f $racine/templates/$c_pile/fragments/check-section.sh ]] || a_ecrire+=("$c_nom ($c_pile)")
  resume+=("$c_nom($c_pile)")
done
if [[ -n $tableau ]]; then
  tableau=$'| Name | Path | Stack | Launch |\n| --- | --- | --- | --- |\n'"$tableau"
else
  tableau="No component yet: \`/izanagi:init\` adds some."
fi
# Project functional entry (decision 97): run at the root, after the components,
# by `--full`.
if [[ -n $fonctionnel_projet && ${#composants[@]} -gt 0 ]]; then
  p_dossier="${fonctionnel_projet%%|*}"
  p_commande="${fonctionnel_projet#*|}"
  p_garde=""
  if [[ ${valeurs[browser]} == yes ]]; then
    p_garde="$(garde_navigateur project)"$'\n'
    # A Playwright command at the root: the browsers install from the root's lock file.
    [[ $p_commande == *playwright* ]] && ajouter_playwright .
  fi
  # The root package.json (Playwright, scenarios) installs from its lock file, like
  # each TypeScript component, after the browser guard.
  p_installation="$(printf '%s\n' \
    '    if [[ -f package-lock.json ]]; then' \
    '      echo "-- project: install"' \
    '      npm ci' \
    '    fi')"$'\n'
  sections+=$'\n\n'"# --- functional entry of the project ---"$'\n'"verify_project_functional() {"$'\n'"  ("$'\n'"$p_garde$p_installation    echo \"-- project: functional\""$'\n'"    $p_commande"$'\n'"  )"$'\n'"}"
  appels_complets+="${appels_complets:+$'\n'}  verify_project_functional"
  tableau_couches+=$'\n'"| project | functional | \`$p_dossier\` | \`${p_commande//|/\\|}\` |"
  lignes_couches+=$'\n'"- layer: project | functional | $p_dossier | $p_commande"
fi
# release.yml: the version is read in the `version_component` component (the first
# by default), then one deliverable job per component according to `type` and its
# stack (decision 126): `binaries` for a Rust cli, `publish` for a TypeScript or
# Python cli and for a library (to write, from the core's fragment, for a stack
# without a publishing template). desktop, game, mobile and data-ml have a
# `deliverable` job to write; the other types only have verify and release.
release_matrice=""
for s in "${liste_systemes[@]}"; do
  case "$s" in
    linux) os=ubuntu-latest ;;
    windows) os=windows-latest ;;
    macos) os=macos-latest ;;
  esac
  release_matrice+="${release_matrice:+$'\n'}          - { system: $s, os: $os }"
done
release_version=""
release_jobs=""
release_needs="verify"
# ajouter_job_release <job> <fragment> [key=value]…: renders the fragment, which
# starts with an empty line, and adds it to the jobs; an empty line separates two jobs.
ajouter_job_release() {
  local job="$1" f="$2" texte
  shift 2
  texte="$(rendre_fragment "$f" "$@")"
  # A publication on a registry cannot be undone: it waits for the binaries.
  [[ $job == publish-* ]] && texte="${texte//$'\n'"    needs: verify"$'\n'/$'\n'"    needs: $needs_publier"$'\n'}"
  release_jobs+="${release_jobs:+$'\n'}$texte"
  release_needs+=", $job"
}
# needs of the publish-* jobs: verify, plus the binaries of a mixed cli.
needs_publier=verify
if [[ ${valeurs[type]:-} == cli ]]; then
  for entree in "${composants[@]}"; do
    IFS='|' read -r c_nom _ c_pile _ <<<"$entree"
    [[ $c_pile == rust ]] && needs_publier+=", binaries-$c_nom"
  done
  [[ $needs_publier == verify ]] || needs_publier="[$needs_publier]"
fi
for entree in "${composants[@]}"; do
  IFS='|' read -r c_nom c_chemin c_pile _ <<<"$entree"
  cles=("component=$c_nom" "path=$c_chemin" "stack=$c_pile")
  if [[ -z $release_version && ( -z ${valeurs[version_component]:-} || ${valeurs[version_component]} == "$c_nom" ) ]]; then
    release_version="$(rendre_fragment "$(fragment release-version.yml "$c_pile")" "${cles[@]}")"
  fi
  case "${valeurs[type]:-}|$c_pile" in
    cli\|rust)
      ajouter_job_release "binaries-$c_nom" "$racine/templates/rust/fragments/release-binaries.yml" "${cles[@]}" "matrix=$release_matrice"
      ;;
    cli\|typescript | cli\|python | library\|*)
      # A stack without a publishing template gets the core's job, to write.
      ajouter_job_release "publish-$c_nom" "$(fragment release-registry.yml "$c_pile")" "${cles[@]}"
      ;;
  esac
done
# A game with a Godot component exports it (decision 226): the first Godot
# component gives the deliverable job.
godot_livrable=()
if [[ ${valeurs[type]:-} == game ]]; then
  for entree in "${composants[@]}"; do
    IFS='|' read -r c_nom c_chemin c_pile _ <<<"$entree"
    if [[ $c_pile == godot ]]; then
      godot_livrable=("component=$c_nom" "path=$c_chemin" "systems=$systemes")
      break
    fi
  done
fi
if [[ ${#godot_livrable[@]} -gt 0 ]]; then
  ajouter_job_release deliverable "$racine/templates/godot/fragments/release-deliverable.yml" "${godot_livrable[@]}"
else
  case "${valeurs[type]:-}" in
    desktop | game | mobile | data-ml)
      ajouter_job_release deliverable "$racine/templates/core/fragments/release-deliverable.yml" "type=${valeurs[type]}"
      ;;
  esac
fi
# dependabot.yml: one entry per component whose stack has a template; the other
# stacks leave a comment. The path `.` is written `/`, another one `/<path>`.
dependabot_ecosystemes=""
for entree in "${composants[@]}"; do
  IFS='|' read -r c_nom c_chemin c_pile _ <<<"$entree"
  if [[ -f $racine/templates/$c_pile/fragments/dependabot.yml ]]; then
    c_chemin_db="${c_chemin#./}"
    c_chemin_db="${c_chemin_db%/}"
    if [[ -z $c_chemin_db || $c_chemin_db == . ]]; then c_repertoire=/; else c_repertoire="/$c_chemin_db"; fi
    dependabot_ecosystemes+="${dependabot_ecosystemes:+$'\n'}$(rendre_fragment "$racine/templates/$c_pile/fragments/dependabot.yml" \
      "component=$c_nom" "directory=$c_repertoire")"
  else
    dependabot_ecosystemes+="${dependabot_ecosystemes:+$'\n'}  # $c_nom ($c_pile): no Dependabot template, to add by hand."
  fi
done
valeurs[dependabot_ecosystems]="$dependabot_ecosystemes"
valeurs[release_version]="$release_version"
valeurs[release_jobs]="$release_jobs"
valeurs[release_needs]="$release_needs"
valeurs[layers_table]="$(layers_table "$tableau_couches")"
valeurs[layer_lines]="$lignes_couches"
valeurs[components_table]="$tableau"
valeurs[component_lines]="$lignes_composants"
# The assets of a game (decision 231): scripts/assets.sh, and its check in
# check.sh before the components.
if [[ ${valeurs[type]:-} == game && ${#composants[@]} -gt 0 ]]; then
  sections="$(cat "$racine/templates/game/fragments/check-assets.sh")${sections:+$'\n\n'}$sections"
  appels="  verify_assets${appels:+$'\n'}$appels"
fi
valeurs[sections]="$sections"
valeurs[calls]="$appels"
valeurs[full_calls]="${appels_complets:-  :}"
valeurs[ci_setup]="$ci_setup"
valeurs[ci_audit]="$ci_audit"
# The dependency audit job (#116): only when a component has an audit step or a
# step to write. A component whose stack has nothing to audit (godot) only adds
# comments; with nothing else, ci.yml and security.yml have no `audit` job, so
# that no job passes green without checking anything.
if grep -qvE '^[[:space:]]*(#|$)' <<<"$ci_audit" || grep -qF 'TO WRITE' <<<"$ci_audit"; then
  valeurs[audit_job]="$(rendre_fragment "$racine/templates/core/fragments/ci-audit-job.yml" "ci_audit=$ci_audit")"
  valeurs[audit_need]=", audit"
  valeurs[audit_env]='          AUDIT: ${{ needs.audit.result }}'
  valeurs[audit_failure]='          [[ $AUDIT == success ]] || failures+="dependency audit ($AUDIT) "'
else
  valeurs[audit_job]="  # No dependency audit job: no component has dependencies to audit."$'\n'"$(sed 's/^    //' <<<"$ci_audit")"
  valeurs[audit_need]=""
  valeurs[audit_env]=""
  valeurs[audit_failure]=""
fi
# Semgrep (#113): the rules folders of semgrep/semgrep-rules for the project's
# languages, after those every project has (CI YAML, shell, Dockerfile, generic).
dossiers_semgrep="generic yaml bash dockerfile"
for entree in "${composants[@]}"; do
  IFS='|' read -r _ _ c_pile _ <<<"$entree"
  case "$c_pile" in
    rust) ajout=rust ;;
    typescript) ajout="javascript typescript" ;;
    python) ajout=python ;;
    *) ajout="" ;;
  esac
  for d in $ajout; do
    [[ " $dossiers_semgrep " == *" $d "* ]] || dossiers_semgrep+=" $d"
  done
done
configs_semgrep=""
for d in $dossiers_semgrep; do
  configs_semgrep+="${configs_semgrep:+ }--config \"\$RUNNER_TEMP/rules/$d\""
done
valeurs[ci_analysis]="$(rendre_fragment "$racine/templates/core/fragments/ci-analysis.yml" "semgrep_configs=$configs_semgrep")"
valeurs[ci_gitleaks]="$(cat "$racine/templates/core/fragments/ci-gitleaks.yml")"
# Git LFS (decision 234): a game fetches its LFS files, from a cache, before the
# steps of the jobs that run check.sh.
if [[ ${valeurs[type]:-} == game ]]; then
  valeurs[ci_gitleaks]="$(cat "$racine/templates/game/fragments/ci-lfs.yml")"$'\n'"${valeurs[ci_gitleaks]}"
fi
valeurs[coverage_preparations]="${preparations_couverture:-  :}"
valeurs[coverage_summaries]="${resumes_couverture:-  :}"
valeurs[ci_coverage]="$ci_couverture"
# Playwright: in the check job, Ubuntu only; in the coverage job, which has no
# matrix, without a condition.
valeurs[ci_playwright]="$ci_playwright"
valeurs[ci_playwright_coverage]="${ci_playwright//$'\n'"        if: matrix.os == 'ubuntu-latest'"/}"
if [[ ${valeurs[browser]} == yes && ${#composants[@]} -gt 0 ]]; then
  valeurs[ci_browser]="        env:"$'\n'"          IZANAGI_BROWSER: \${{ matrix.os == 'ubuntu-latest' && 'yes' || 'no' }}"
else
  valeurs[ci_browser]=""
fi
valeurs[launches]="$lancements"
# Mutation (decision 111): `yes` when every component's stack has a template
# (cargo-mutants, Stryker, mutmut), `no` otherwise or without a component. The
# values file wins: running upgrade again keeps the project's choice.
if [[ -z ${valeurs[mutation]:-} ]]; then
  # Godot has no mutation tool (decision 225).
  if [[ ${#composants[@]} -gt 0 && ${#a_ecrire[@]} -eq 0 && " ${resume[*]} " != *"(godot) "* ]]; then
    valeurs[mutation]=yes
  else
    valeurs[mutation]=no
  fi
fi
if [[ ! ${valeurs[mutation]} =~ ^(yes|no)$ ]]; then
  echo "install.sh: mutation \"${valeurs[mutation]}\" refused: yes or no" >&2
  exit 2
fi
if [[ ! ${valeurs[team]} =~ ^(solo|group)$ ]]; then
  echo "install.sh: team must be solo or group, not ${valeurs[team]}" >&2
  exit 2
fi
# Security domains (decision 183): names separated by commas, each a known domain.
domaines=""
for d in ${valeurs[security_domains]//,/ }; do
  security_domain_known "$d" || { echo "install.sh: unknown security domain: $d" >&2; exit 2; }
  [[ ", $domaines, " == *", $d, "* ]] && continue
  domaines+="${domaines:+, }$d"
done
[[ -n $domaines ]] || { echo "install.sh: security_domains is empty" >&2; exit 2; }
valeurs[security_domains]="$domaines"

valeurs[deployment_line]="@@deployment-line@@"
declare -a fichiers=()
manque=false
for source in "${sources[@]}"; do
  while IFS= read -r -d '' f; do
    rel="${f#"$source"/}"
    [[ $rel == defaults.env || $rel == fragments/* ]] && continue
    fichiers+=("$source|$rel")
    if restes="$(rendre "$f" | grep -oE '\{\{[a-z_]+\}\}' | sort -u)" && [[ -n $restes ]]; then
      echo "install.sh: $rel needs a value for: $(echo $restes)" >&2
      manque=true
    fi
  done < <(find "$source" -type f -print0 | sort -z)
done
$manque && exit 1
[[ ${valeurs[type]:-} == game && ${#composants[@]} -gt 0 ]] && fichiers+=("$racine/templates/game|scripts/assets.sh")
# The Python tools of the checks (#113), pinned with their hashes in
# tools/python/: those of each component's stack, when the stack's folder is not
# already set up whole by `stack=`.
declare -A outils_vus=()
for entree in "${composants[@]}"; do
  IFS='|' read -r _ _ c_pile _ <<<"$entree"
  [[ $c_pile == "$pile" || -n ${outils_vus[$c_pile]:-} || ! -d $racine/templates/$c_pile/tools ]] && continue
  outils_vus[$c_pile]=1
  while IFS= read -r -d '' f; do
    fichiers+=("$racine/templates/$c_pile|${f#"$racine/templates/$c_pile"/}")
  done < <(find "$racine/templates/$c_pile/tools" -type f -print0 | sort -z)
done

# Export presets (#115): the Godot component of a game gets an
# export_presets.cfg with one preset per target system that has an official
# template without signing (Linux, Windows), so that the first `v*` tag exports.
# macOS needs a bundle identifier and signing: its preset is made in the editor.
# The tests and GUT stay out of the export. Windows: without rcedit, Godot 4.3
# refuses an export that modifies the resources (icon, version information).
if [[ ${#godot_livrable[@]} -gt 0 ]]; then
  g_chemin="${godot_livrable[1]#path=}"
  g_chemin="${g_chemin#./}"
  g_rel="export_presets.cfg"
  [[ -n $g_chemin && $g_chemin != . ]] && g_rel="${g_chemin%/}/export_presets.cfg"
  presets=""
  index=0
  for s in "${liste_systemes[@]}"; do
    case "$s" in
      linux) p_nom=Linux p_plateforme=Linux p_options="" ;;
      windows) p_nom=Windows p_plateforme="Windows Desktop" p_options="application/modify_resources=false" ;;
      *) continue ;;
    esac
    presets+="${presets:+$'\n\n'}$(rendre_fragment "$racine/templates/godot/fragments/export-preset.cfg" \
      "index=$index" "name=$p_nom" "platform=$p_plateforme" "options=$p_options")"
    index=$((index + 1))
  done
  if [[ -n $presets ]]; then
    mkdir -p "$(dirname "$rapport/presets/$g_rel")"
    printf '%s\n' "$presets" | awk 'NF || !vide { print } { vide = !NF }' >"$rapport/presets/$g_rel"
    fichiers+=("$rapport/presets|$g_rel")
  fi
fi

# Deployment: `deployment` carries the command, written by the project. The
# harness.md line keeps a marker, replaced after rendering: the command can contain
# `{{x}}`, which must not pass for a missing key. The deploy.yml file is only
# set up if a command exists; it is rendered here, with each line of the command
# indented under `run: |`, then set up without further rendering.
repere_deploiement="@@deployment-line@@"
# An empty value, or one made of spaces, means "to define".
[[ ${valeurs[deployment]:-} =~ [^[:space:]] ]] || valeurs[deployment]="to define"
if [[ ${valeurs[deployment]} == "to define" ]]; then
  ligne_deploiement="to define."
else
  ligne_deploiement="\`${valeurs[deployment]}\`."
  commande_indentee=""
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    commande_indentee+="${commande_indentee:+$'\n'}          $ligne"
  done <<<"${valeurs[deployment]}"
  mkdir -p "$rapport/deploy/.github/workflows"
  rendre_fragment "$racine/templates/code/fragments/deploy.yml" "command=$commande_indentee" \
    >"$rapport/deploy/.github/workflows/deploy.yml"
  [[ ${#composants[@]} -gt 0 ]] && fichiers+=("$rapport/deploy|.github/workflows/deploy.yml")
fi

# Rules per language: one docs/standards/<stack>.md file per component stack,
# rendered from the fragment, then compared like the other templates.
declare -A langages_vus=()
for entree in "${composants[@]}"; do
  IFS='|' read -r c_nom c_chemin c_pile c_lancement c_couches c_ancienne <<<"$entree"
  [[ -n ${langages_vus[$c_pile]:-} ]] && continue
  langages_vus[$c_pile]=1
  if [[ -f $racine/references/languages/$c_pile.md ]]; then
    ligne_plugin="The reviewer and the implementer also read the plugin's general rules for this language, Izanagi's \`references/languages/$c_pile.md\`. This file holds this project's additions and exceptions."
  else
    ligne_plugin="The plugin has no general rules for $c_pile: this file holds all of this project's rules for this language."
  fi
  mkdir -p "$rapport/languages/docs/standards"
  rendre_fragment "$racine/templates/core/fragments/standards.md" "stack=$c_pile" "plugin_line=$ligne_plugin" \
    >"$rapport/languages/docs/standards/$c_pile.md"
  fichiers+=("$rapport/languages|docs/standards/$c_pile.md")
done

for entree in "${fichiers[@]}"; do
  source="${entree%%|*}"
  rel="${entree#*|}"
  dest="$cible/$rel"
  rendu="$rapport/rendered/$rel"
  mkdir -p "$(dirname "$rendu")"
  if [[ $source == "$rapport/deploy" || $source == "$rapport/presets" ]]; then
    cp "$source/$rel" "$rendu"
  else
    rendre "$source/$rel" >"$rendu"
  fi
  if [[ $rel == docs/agents/harness.md ]]; then
    texte="$(cat "$rendu"; printf x)"
    texte="${texte%x}"
    printf '%s' "${texte//"$repere_deploiement"/"$ligne_deploiement"}" >"$rendu"
  fi
  # The engine (decision 223): a game gets the `Engine` line, after `Type`.
  if [[ $rel == docs/agents/harness.md && ${valeurs[type]:-} == game ]]; then
    awk -v l="- **Engine**: ${valeurs[engine]}." '{ print } /^- \*\*Type\*\*/ { print l }' "$rendu" >"$rendu.moteur"
    mv "$rendu.moteur" "$rendu"
    # The tools (decisions 229, 230): the `## Tools` section, filled in by
    # `milestone`.
    printf '\n## Tools\n\nThe third-party tools of the game, one line each, written by `/izanagi:milestone`: `- tool: <name> | <version> | <sources> -> <exports>`. `scripts/assets.sh` exports the sources, `scripts/game.sh lfs` of the plugin adds the Git LFS lines of each tool, and `doctor` checks the version.\n\nNo tool yet.\n' >>"$rendu"
  fi
  # Git LFS (decision 233): the .gitattributes of a game also has the LFS lines
  # of its engine and of the tools of the project's harness.md, written by
  # game.sh on a copy, so that a rerun finds the file identical.
  if [[ $rel == .gitattributes && ${valeurs[type]:-} == game ]]; then
    copie="$rapport/lfs"
    mkdir -p "$copie/docs/agents"
    {
      printf '%s\n' '- **Type**: game.' "- **Engine**: ${valeurs[engine]}."
      [[ -f $cible/docs/agents/harness.md ]] && tr -d '\r' <"$cible/docs/agents/harness.md" | grep '^- tool: ' || true
    } >"$copie/docs/agents/harness.md"
    cp "$rendu" "$copie/.gitattributes"
    lfs_rendu="$(bash "$racine/scripts/game.sh" lfs "$copie")"
    cp "$copie/.gitattributes" "$rendu"
  fi
  # Git LFS (decision 233): the pre-push hook of a game also uploads the LFS files.
  if [[ $rel == .githooks/pre-push && ${valeurs[type]:-} == game ]]; then
    cp "$racine/templates/game/fragments/pre-push" "$rendu"
  fi
  # The GDD (decision 218): a game gets the `gdd` key, after `spec`. Other
  # types do not get it.
  if [[ $rel == .izanagi/config.env && ${valeurs[type]:-} == game ]]; then
    ligne_gdd="gdd=${valeurs[gdd]:-docs/gdd.md}"
    awk -v l="$ligne_gdd" '{ print } /^spec=/ { print l }' "$rendu" >"$rendu.gdd"
    mv "$rendu.gdd" "$rendu"
  fi
  if [[ ! -e $dest ]]; then
    [[ $rel == .gitattributes ]] && attributs_crees=1
    mkdir -p "$(dirname "$dest")"
    cp "$rendu" "$dest"
    case "$rel" in scripts/*.sh | .githooks/*) chmod +x "$dest" ;; esac
    echo "created    $rel"
  elif diff -q --strip-trailing-cr "$dest" "$rendu" >/dev/null; then
    echo "identical  $rel"
  else
    mkdir -p "$(dirname "$rapport/diff/$rel")"
    diff -u --strip-trailing-cr --label "project/$rel" --label "template/$rel" \
      "$dest" "$rendu" >"$rapport/diff/$rel.diff" || true
    echo "different  $rel"
  fi
done

for e in "${a_ecrire[@]}"; do
  echo "to write   $e"
done

# Git LFS (decision 233): the LFS lines of the engine and of the tools in
# .gitattributes, then the LFS filters in the repository's config. No LFS hook:
# the game's .githooks/pre-push calls `git lfs pre-push`.
if [[ ${valeurs[type]:-} == game ]]; then
  # A .gitattributes created by this run already holds the LFS lines: print
  # those, rather than the `up to date` of a second pass (#117).
  if [[ -n ${attributs_crees:-} ]]; then
    sed 's/^/lfs: /' <<<"$lfs_rendu"
  else
    bash "$racine/scripts/game.sh" lfs "$cible" | sed 's/^/lfs: /'
  fi
  if ! git -C "$cible" rev-parse --git-dir >/dev/null 2>&1; then
    echo "lfs: not a git repository: after git init, run git lfs install --local --skip-repo"
  elif ! git lfs version >/dev/null 2>&1; then
    echo "lfs: git lfs missing: install it, then run git lfs install --local --skip-repo"
  elif git -C "$cible" lfs install --local --skip-repo >/dev/null; then
    echo "lfs: filters set in the repository"
  else
    echo "lfs: git lfs install --local --skip-repo failed"
  fi
fi
if [[ ${#resume[@]} -eq 0 ]]; then
  echo "components: none"
else
  liste="${resume[0]}"
  for e in "${resume[@]:1}"; do liste+=", $e"; done
  echo "components: $liste"
fi
echo "report: $rapport"
