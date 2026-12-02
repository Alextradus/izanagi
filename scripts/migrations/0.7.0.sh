#!/usr/bin/env bash
# Migrates a project set up in 0.6 to 0.7.
#
#   0.7.0.sh <project>
#
# - .izanagi/config.env: writes `mutation`, `oui` when every component's stack has
#   a template and `non` otherwise, even if the key exists: before 0.7, no project
#   chose it. Adds `mutation_delai=15` and `navigateur` if they are missing,
#   `navigateur=oui` when a `playwright.config.*` is at the root or in a component's
#   folder. Sets `izanagi_version` to 0.7.0.
# - docs/agents/harness.md: replaces the "Couches de test" line with the template's
#   section (decision 101). Each component gets the `unitaire` layer, with the
#   command of the `tests` step of its section of scripts/check.sh. An `integration`
#   or `fonctionnelle` layer is only added if its folder already contains tests and
#   the template's command can run them (npm scripts `test:integration` and
#   `test:fonctionnel`, Cargo feature `fonctionnel`). For Rust, the `tests`
#   folders of a workspace's members count too.
# - Prints `to file    <path>` for each test file it puts in no layer. It moves no
#   test (decision 114).
#
# scripts/check.sh and .github/workflows/ci.yml are not written: upgrade's setup
# takes them from the template, with the layers of harness.md.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated`. Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.7.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.7.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi
harness="$cible/docs/agents/harness.md"
check="$cible/scripts/check.sh"
gabarits="$izanagi_lib_dir/../templates"

# The harness.md format of 0.7 to 0.9, frozen here: the 0.10.0 migration, which
# runs after this one, translates it. The current lib.sh and templates write the
# 0.10 format.
# info_couche_09 <stack> <layer>: prints `<folder>|<command>` of a layer for
# harness.md (decision 94), the folder relative to the component. The commands are
# those of the `test-<layer>.sh` fragments. A stack without a template gives
# `à préciser|à préciser`.
info_couche_09() {
  case "$1:$2" in
    rust:unitaire) printf '%s' 'src|cargo test --workspace --locked --lib --bins, puis --doc' ;;
    rust:integration) printf '%s' 'tests|cargo test --workspace --locked --test <nom>, pour chaque test hors fonctionnel_*' ;;
    rust:fonctionnelle) printf '%s' "tests/fonctionnel_*.rs|cargo test --workspace --locked --features fonctionnel --test 'fonctionnel_*'" ;;
    typescript:unitaire) printf '%s' 'src|npm run test:unitaire' ;;
    typescript:integration) printf '%s' 'tests/integration|npm run test:integration' ;;
    typescript:fonctionnelle) printf '%s' 'tests/fonctionnels|npm run test:fonctionnel' ;;
    python:unitaire) printf '%s' 'tests/unitaires|uv run pytest tests/unitaires' ;;
    python:integration) printf '%s' 'tests/integration|uv run pytest tests/integration' ;;
    python:fonctionnelle) printf '%s' 'tests/fonctionnels|uv run pytest tests/fonctionnels' ;;
    *) printf '%s' 'à préciser|à préciser' ;;
  esac
}

# rendre_couche_09 <name> <path> <stack> <layer> <declared> [command [folder]]:
# renders a component's layer for the "Couches de test" section of harness.md
# (decision 101). Fills `couche_rang`, the table row, and `couche_ligne`, the line
# `- couche : <name> | <layer> | <folder> | <command>`, empty when <declared> is 0.
# The command and the folder, relative to the component, replace the template's
# when they are given.
rendre_couche_09() {
  local nom="$1" chemin="$2" pile="$3" couche="$4" declaree="$5" info dossier commande libelle cellule_d cellule_c
  info="$(info_couche_09 "$pile" "$couche")"
  dossier="${7:-${info%%|*}}"
  commande="${6:-${info#*|}}"
  [[ $chemin != . && $dossier != 'à préciser' ]] && dossier="$chemin/$dossier"
  libelle="${couche/integration/intégration}"
  couche_ligne=""
  if [[ $declaree -eq 0 ]]; then
    couche_rang="| $nom | $libelle | sans objet | sans objet |"
    return 0
  fi
  cellule_d='à préciser'
  [[ $dossier == 'à préciser' ]] || cellule_d="\`$dossier\`"
  cellule_c='à préciser'
  [[ $commande == 'à préciser' ]] || cellule_c="\`${commande//|/\\|}\`"
  couche_rang="| $nom | $libelle | $cellule_d | $cellule_c |"
  couche_ligne="- couche : $nom | $couche | $dossier | $commande"
}

# tableau_des_couches_09 <rows>: prints the layers table of harness.md, header
# included, or the sentence that says there are none.
tableau_des_couches_09() {
  if [[ -n $1 ]]; then
    printf '| Composant | Couche | Dossier | Commande |\n| --- | --- | --- | --- |\n%s' "$1"
  else
    printf '%s' "Aucune couche sans composant."
  fi
}

# "Couches de test" section of the 0.9 harness.md template.
section_09='## Couches de test

`scripts/check.sh` lance les couches unitaire et intégration de chaque composant. `scripts/check.sh --full` lance en plus les couches fonctionnelles, puis l'"'"'entrée fonctionnelle du projet.

{{tableau_couches}}

{{lignes_couches}}'

version="$(kv_get "$config" izanagi_version || true)"
monte=0
if [[ -z $version ]] || version_lt "$version" 0.7.0; then monte=1; fi
declare -A presente=()
for cle in navigateur mutation mutation_delai; do
  grep -q "^$cle=" "$config" && presente[$cle]=1
done
harness_a_faire=0
[[ -f $harness ]] && ! grep -qx '## Couches de test' <(tr -d '\r' <"$harness") && harness_a_faire=1
config_a_faire=$monte
[[ ${#presente[@]} -eq 3 ]] || config_a_faire=1

if [[ $config_a_faire -eq 0 && $harness_a_faire -eq 0 ]]; then
  echo "already migrated"
  exit 0
fi

# Composants de harness.md : `- composant : <nom> | <chemin> | <pile> | <lancement>`.
noms=() chemins=() piles=()
if [[ -f $harness ]]; then
  while IFS='|' read -r c_nom c_chemin c_pile _; do
    noms+=("$(printf '%s' "$c_nom" | tr -d ' ')")
    chemins+=("$(printf '%s' "$c_chemin" | tr -d ' ')")
    piles+=("$(printf '%s' "$c_pile" | tr -d ' ')")
  done < <(sed -n 's/^- composant : //p' "$harness" | tr -d '\r')
fi

# dossier_de <path>: the absolute folder of a component.
dossier_de() {
  if [[ $1 == . ]]; then printf '%s' "$cible"; else printf '%s' "$cible/$1"; fi
}

# --- config.env ---
if [[ $config_a_faire -eq 1 ]]; then
  declare -A nouvelle=()
  # Mutation (decision 111): like install.sh, `oui` when each stack has a template.
  mutation=non
  if [[ ${#piles[@]} -gt 0 ]]; then
    mutation=oui
    for p in "${piles[@]}"; do
      [[ -f $gabarits/$p/fragments/check-section.sh ]] || mutation=non
    done
  fi
  navigateur=non
  for d in "$cible" ${chemins[@]+"${chemins[@]}"}; do
    [[ $d == "$cible" ]] || d="$(dossier_de "$d")"
    compgen -G "$d/playwright.config.*" >/dev/null && navigateur=oui
  done
  nouvelle[navigateur]="navigateur=$navigateur"
  nouvelle[mutation]="mutation=$mutation"
  nouvelle[mutation_delai]="mutation_delai=15"
  # Template order: each missing key follows the previous one of the sequence.
  suite=(hook_destructif navigateur mutation mutation_delai)
  ecrire_suivantes() {
    local i trouve=0
    for i in "${suite[@]}"; do
      if [[ $trouve -eq 1 ]]; then
        [[ -n ${presente[$i]:-} ]] && return 0
        printf '%s\n' "${nouvelle[$i]}"
        presente[$i]=1
      fi
      [[ $i == "$1" ]] && trouve=1
    done
    return 0
  }
  tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
  vu_version=0
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    cle="${ligne%%=*}"
    if [[ $monte -eq 1 && $cle == izanagi_version ]]; then
      ligne="izanagi_version=0.7.0"
      vu_version=1
    fi
    if [[ $monte -eq 1 && $cle == mutation && $ligne == *=* ]]; then ligne="${nouvelle[mutation]}"; fi
    printf '%s\n' "$ligne"
    if [[ $ligne == *=* && $cle =~ ^(hook_destructif|navigateur|mutation)$ ]]; then ecrire_suivantes "$cle"; fi
  done <"$config" >"$tmp"
  # A config.env without these lines gets the keys at the end.
  for cle in navigateur mutation mutation_delai; do
    [[ -n ${presente[$cle]:-} ]] || printf '%s\n' "${nouvelle[$cle]}" >>"$tmp"
  done
  if [[ $monte -eq 1 && $vu_version -eq 0 ]]; then printf 'izanagi_version=0.7.0\n' >>"$tmp"; fi
  mv "$tmp" "$config"
  echo "wrote      .izanagi/config.env"
fi

[[ $harness_a_faire -eq 1 ]] || exit 0

# --- harness.md ---

# commande_tests <name>: the command of the component's `tests` step in
# scripts/check.sh, the line that follows `echo "-- <name> : tests"` in its section.
# Nothing if it is missing.
commande_tests() {
  [[ -f $check ]] || return 0
  tr -d '\r' <"$check" | awk -v debut="verifier_${1//-/_}() {" -v etape="echo \"-- $1 : tests\"" '
    $0 == debut { dans = 1; next }
    dans && /^}/ { exit }
    dans {
      t = $0
      gsub(/^[ \t]+|[ \t]+$/, "", t)
      if (suivant && t != "" && t !~ /^#/) {
        if (t != ")" && t != "}") print t
        exit
      }
      if (t == etape) suivant = 1
    }'
}

# find pattern of a stack's test files. A stack without a template: any file.
motif_tests() {
  case "$1" in
    python) printf '%s\n' -name 'test_*.py' -o -name '*_test.py' ;;
    typescript)
      local ext
      printf '%s\n' -false
      for ext in ts tsx mts cts js jsx mjs cjs; do
        printf '%s\n' -o -name "*.test.$ext" -o -name "*.spec.$ext"
      done
      ;;
    rust) printf '%s\n' -name '*.rs' ;;
    *) printf '%s\n' -type f ;;
  esac
}

# tests_dans <folder> <stack> [depth]: prints the folder's test files, outside the
# tool folders and the other components.
tests_dans() {
  local dossier="$1" pile="$2" autre
  [[ -d $dossier ]] || return 0
  local -a motif elagage=(-name node_modules -o -name .venv -o -name venv -o -name .git -o -name target -o -name dist -o -name build)
  mapfile -t motif < <(motif_tests "$pile")
  for autre in ${chemins[@]+"${chemins[@]}"}; do
    autre="$(dossier_de "$autre")"
    [[ $autre != "$dossier" && $autre == "$dossier"/* ]] && elagage+=(-o -path "$autre")
  done
  find "$dossier" ${3:+-maxdepth "$3"} \( "${elagage[@]}" \) -prune -o -type f \( "${motif[@]}" \) -print
}

# dossiers_tests_rust <folder>: prints the `tests` folders of a Rust component, the
# component's then that of each package of its workspace (a `tests` folder next to a
# Cargo.toml, like crates/<member>/tests). The template's integration step reads the
# test targets in `cargo metadata`, which covers every member: their tests therefore
# count like those of tests/ (#44).
dossiers_tests_rust() {
  local dossier="$1" d autre
  local -a elagage=(-name node_modules -o -name .venv -o -name venv -o -name .git -o -name target -o -name dist -o -name build)
  [[ -d $dossier/tests ]] && printf '%s\n' "$dossier/tests"
  for autre in ${chemins[@]+"${chemins[@]}"}; do
    autre="$(dossier_de "$autre")"
    [[ $autre != "$dossier" && $autre == "$dossier"/* ]] && elagage+=(-o -path "$autre")
  done
  while IFS= read -r d; do
    [[ $d != "$dossier/tests" && -f $(dirname "$d")/Cargo.toml ]] && printf '%s\n' "$d"
  done < <(find "$dossier" \( "${elagage[@]}" \) -prune -o -type d -name tests -print | LC_ALL=C sort)
}

# Detected layers of a component: `integration` and `fonctionnelle` when their folder
# already contains tests and the template's command can run them: the `fonctionnel`
# feature in Cargo.toml for `tests/fonctionnel_*.rs`, the `test:integration` and
# `test:fonctionnel` scripts in package.json for TypeScript. Fills `detectees` and
# `rangees` (filed files). A Rust functional test without the feature goes into
# `a_ranger`.
detecter() {
  local dir="$1" pile="$2" f
  detectees=" unitaire "
  rangees=""
  case "$pile" in
    rust)
      local d membre
      while IFS= read -r f; do
        # The test's package: the folder that contains its `tests` folder.
        membre="$(dirname "$(dirname "$f")")"
        if [[ $(basename "$f") == fonctionnel_* ]]; then
          if grep -qE '^[[:space:]]*fonctionnel[[:space:]]*=' "$membre/Cargo.toml" "$dir/Cargo.toml" 2>/dev/null; then
            detectees+="fonctionnelle "
            rangees+="$f"$'\n'
          else
            a_ranger+="${f#"$cible"/}"$'\n'
          fi
        else
          detectees+="integration "
          rangees+="$f"$'\n'
        fi
      done < <(while IFS= read -r d; do tests_dans "$d" rust 1; done < <(dossiers_tests_rust "$dir"))
      ;;
    *)
      local couche sous script
      for couche in integration fonctionnelle; do
        sous=integration script=test:integration
        [[ $couche == fonctionnelle ]] && sous=fonctionnels script=test:fonctionnel
        if [[ $pile == typescript ]] && ! grep -qF "\"$script\"" "$dir/package.json" 2>/dev/null; then
          continue
        fi
        f="$(tests_dans "$dir/tests/$sous" "$pile")"
        if [[ -n $f ]]; then
          detectees+="$couche "
          rangees+="$f"$'\n'
        fi
      done
      ;;
  esac
}

rangs=""
lignes=""
a_ranger=""
for i in "${!noms[@]}"; do
  nom="${noms[$i]}" chemin="${chemins[$i]}" pile="${piles[$i]}"
  dir="$(dossier_de "$chemin")"
  detecter "$dir" "$pile"
  for couche in unitaire integration fonctionnelle; do
    declaree=0
    [[ $detectees == *" $couche "* ]] && declaree=1
    commande="" dossier=""
    if [[ $couche == unitaire ]]; then
      commande="$(commande_tests "$nom")"
      commande="${commande:-à préciser}"
    elif [[ $declaree -eq 1 && ! -f $gabarits/$pile/fragments/check-section.sh ]]; then
      # Stack without a template: the folder is where the tests were found.
      dossier="tests/integration"
      [[ $couche == fonctionnelle ]] && dossier="tests/fonctionnels"
    fi
    rendre_couche_09 "$nom" "$chemin" "$pile" "$couche" "$declaree" "$commande" "$dossier"
    rangs+="${rangs:+$'\n'}$couche_rang"
    [[ $declaree -eq 1 ]] && lignes+="${lignes:+$'\n'}$couche_ligne"
  done
  # Test files outside any layer: neither in the unit folder nor filed.
  case "$pile" in
    python | typescript)
      info="$(info_couche_09 "$pile" unitaire)"
      unitaire="$dir/${info%%|*}"
      while IFS= read -r f; do
        [[ $f == "$unitaire"/* ]] && continue
        [[ $'\n'"$rangees" == *$'\n'"$f"$'\n'* ]] && continue
        a_ranger+="${f#"$cible"/}"$'\n'
      done < <(tests_dans "$dir" "$pile")
      ;;
  esac
done

# Template section, from its title to the end, rendered with the table and the lines.
section="$section_09"
section="${section//"{{tableau_couches}}"/"$(tableau_des_couches_09 "$rangs")"}"
if [[ -n $lignes ]]; then
  section="${section//"{{lignes_couches}}"/"$lignes"}"
else
  section="${section//$'\n\n'"{{lignes_couches}}"/}"
fi

tmp="$(mktemp "$cible/.izanagi/harness.XXXXXX")"
tr -d '\r' <"$harness" | grep -v '^- \*\*Couches de test\*\* : ' >"$tmp" || true
printf '\n%s\n' "$section" >>"$tmp"
mv "$tmp" "$harness"
echo "wrote      docs/agents/harness.md"

if [[ -n $a_ranger ]]; then
  printf '%s' "$a_ranger" | LC_ALL=C sort -u | while IFS= read -r f; do
    echo "to file    $f"
  done
fi
