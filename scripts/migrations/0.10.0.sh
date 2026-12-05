#!/usr/bin/env bash
# Migrates a project set up in 0.9 to 0.10 (decisions 152 to 155 and 159).
#
#   0.10.0.sh [--check] <project>
#
# --check runs the open-flow guard alone and writes nothing: upgrade calls it
# before creating its branch (#98). Exit 0 when no flow is open, 2 otherwise.
#
# - Refuses to run as long as a flow is open: a local or remote branch of the
#   project, or the working tree, carries .izanagi/state.env. The state of an open
#   flow keeps its old keys, which 0.10 no longer reads.
# - .izanagi/config.env: renames the keys into English (table of the 0.10 spec),
#   translates the values that are words of the plugin (`bloque` becomes `block`,
#   `oui` becomes `yes`…) and sets `izanagi_version` to 0.10.0. The values written
#   by the user do not change.
# - .izanagi/refus.log becomes .izanagi/refusals.log, and .izanagi/.gitignore follows.
#   `à préciser` becomes `to define` in `type` and `deployment`.
# - Test layers in English: the folders tests/unitaires and tests/fonctionnels
#   become tests/unit and tests/functional, the Rust files tests/fonctionnel_*.rs
#   become tests/functional_*.rs, and package.json, Cargo.toml, pyproject.toml and
#   the Vitest and Playwright configurations follow (`test:unit`,
#   `test:functional`, `functional` feature, `unit` and `functional` Vitest
#   projects). A destination that already exists is left to the user (`to merge`).
# - securite.yml, deploiement.yml and notes-de-version.sh become security.yml,
#   deploy.yml and release-notes.sh.
# - scripts/check.sh and the workflows: section markers, step labels, environment
#   variables and the `analysis` job. Their other lines follow at upgrade's merge.
# - docs/agents/harness.md: headings, labels and the `- component:` and `- layer:`
#   lines in the 0.10 format, and `check.sh --complet` becomes `check.sh --full`.
# - docs/standards/*.md: `references/langages/` becomes `references/languages/`,
#   the headings `## Project rules` and `## For the plugin`, and the `Exclude:` lines.
#
# The project's journals, specs and plans do not change. Other files that name the
# old test folders (imports, documentation) are left to the user: the verification
# run after upgrade finds them.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated`. Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

verifier=0
if [[ ${1:-} == --check ]]; then
  verifier=1
  shift
fi
if [[ $# -ne 1 ]]; then
  echo "usage: 0.10.0.sh [--check] <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.10.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi

# --- flux ouverts ---
ouverts=()
[[ -f $cible/.izanagi/state.env ]] && ouverts+=("arbre de travail")
# The `<reference>:<path>` name goes through standard input: as an argument, Git
# Bash takes it for a path and converts it (same reason as in status.sh).
while IFS= read -r ref; do
  if [[ $(printf '%s:.izanagi/state.env\n' "$ref" | git -C "$cible" cat-file --batch-check 2>/dev/null) == *" blob "* ]]; then
    ouverts+=("${ref#refs/*/}")
  fi
done < <(git -C "$cible" for-each-ref --format='%(refname)' refs/heads refs/remotes 2>/dev/null | grep -v '/HEAD$' || true)
if [[ ${#ouverts[@]} -gt 0 ]]; then
  {
    echo "0.10.0.sh: a flow is open, finish or abandon it before the migration:"
    printf '  %s\n' "${ouverts[@]}"
  } >&2
  exit 2
fi
[[ $verifier -eq 1 ]] && exit 0

# --- config.env ---
declare -A cles=(
  [branche]=branch [chemins_sensibles]=sensitive_paths [composant]=component
  [deploiement]=deployment [fichier_version]=version_file
  [hook_destructif]=hook_destructive [hors_revue]=review_excluded
  [langue_publique]=language [lieu_test]=test_location
  [mutation_delai]=mutation_timeout [navigateur]=browser [projet]=project
  [systemes]=systems [taille_tranche]=slice_size [test_manuel]=manual_test
  [version_composant]=version_component
)
declare -A mots=([bloque]=block [avertit]=warn [demande]=ask [oui]=yes [non]=no)

version="$(kv_get "$config" izanagi_version || true)"
tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
vu_version=0
while IFS= read -r ligne || [[ -n $ligne ]]; do
  ligne="${ligne%$'\r'}"
  # The two comment lines of the 0.4 to 0.9 template.
  case "$ligne" in
    "# Réglages de ce projet, lus par les flux et les hooks d'Izanagi.")
      ligne="# Settings of this project, read by Izanagi's flows and hooks." ;;
    "# Une valeur par ligne, clé=valeur. Change une valeur ici, jamais dans un skill.")
      ligne="# One value per line, key=value. Change a value here, never in a skill." ;;
  esac
  if [[ -n $ligne && $ligne != \#* && $ligne == *=* ]]; then
    cle="${ligne%%=*}"
    valeur="${ligne#*=}"
    [[ -n ${cles[$cle]:-} ]] && cle="${cles[$cle]}"
    case "$cle" in
      hook_push | hook_verification | hook_destructive | browser | mutation | vault)
        [[ -n ${mots[$valeur]:-} ]] && valeur="${mots[$valeur]}"
        ;;
      type | deployment)
        [[ $valeur == 'à préciser' ]] && valeur='to define'
        ;;
      izanagi_version)
        vu_version=1
        if [[ -z $valeur ]] || version_lt "$valeur" 0.10.0; then valeur=0.10.0; fi
        ;;
    esac
    ligne="$cle=$valeur"
  fi
  printf '%s\n' "$ligne"
done <"$config" >"$tmp"
[[ $vu_version -eq 1 ]] || printf 'izanagi_version=0.10.0\n' >>"$tmp"

ecrit=0
if cmp -s "$tmp" <(tr -d '\r' <"$config"); then
  rm -f "$tmp"
else
  mv "$tmp" "$config"
  echo "wrote      .izanagi/config.env"
  ecrit=1
fi

# --- refus.log ---
ancien="$cible/.izanagi/refus.log"
nouveau="$cible/.izanagi/refusals.log"
if [[ -f $ancien ]]; then
  cat "$ancien" >>"$nouveau"
  rm -f "$ancien"
  echo "renamed    .izanagi/refus.log to .izanagi/refusals.log"
  ecrit=1
fi
ignore="$cible/.izanagi/.gitignore"
if [[ -f $ignore ]] && grep -qx 'refus\.log' <(tr -d '\r' <"$ignore"); then
  tmp="$(mktemp "$cible/.izanagi/gitignore.XXXXXX")"
  # The 0.4.0 migration copies the current template, which already has
  # refusals.log: the refus.log line then disappears instead of being renamed.
  if grep -qx 'refusals\.log' <(tr -d '\r' <"$ignore"); then
    tr -d '\r' <"$ignore" | grep -vx 'refus\.log' >"$tmp" || true
  else
    tr -d '\r' <"$ignore" | sed 's/^refus\.log$/refusals.log/' >"$tmp"
  fi
  mv "$tmp" "$ignore"
  echo "wrote      .izanagi/.gitignore"
  ecrit=1
fi

# --- the project's files: test layers, labels and file names in English ---
# rewrite <file> <sed script>: applies the script to the file and prints
# `wrote` when the content changes.
rewrite() {
  local f=$1 script=$2 tmp
  [[ -f $f ]] || return 0
  tmp="$(mktemp "$cible/.izanagi/rewrite.XXXXXX")"
  tr -d '\r' <"$f" | sed "$script" >"$tmp"
  if cmp -s "$tmp" <(tr -d '\r' <"$f"); then
    rm -f "$tmp"
  else
    # Keeps the file's mode: check.sh stays executable.
    cat "$tmp" >"$f"
    rm -f "$tmp"
    echo "wrote      ${f#"$cible"/}"
    ecrit=1
  fi
}

# move <old> <new>: renames a file or a folder of the project. A destination that
# already exists is left to the user.
move() {
  local old="$cible/$1" new="$cible/$2"
  [[ -e $old ]] || return 0
  if [[ -e $new ]]; then
    echo "to merge   $1 into $2"
    return 0
  fi
  mkdir -p "$(dirname "$new")"
  mv "$old" "$new"
  echo "moved      $1 to $2"
  ecrit=1
}

# Names of the layers, their folders, scripts, Cargo feature and Vitest projects.
# The same script applies to every file that names them.
tokens='
s#tests/unitaires#tests/unit#g
s#tests/fonctionnels#tests/functional#g
s#test:unitaire#test:unit#g
s#test:fonctionnel#test:functional#g
s#--project unitaire#--project unit#g
s#--project fonctionnel#--project functional#g
s#\(name:[[:space:]]*\)\(["'"'"']\)unitaire\2#\1\2unit\2#g
s#\(name:[[:space:]]*\)\(["'"'"']\)fonctionnel\2#\1\2functional\2#g
s#--features fonctionnel#--features functional#g
s#fonctionnel_#functional_#g
s#"fonctionnel"#"functional"#g
s#^fonctionnel[[:space:]]*=[[:space:]]*\[#functional = [#
s#IZANAGI_COUVERTURE#IZANAGI_COVERAGE#g
s#\.izanagi-couverture#.izanagi-coverage#g
'

# Files that name the layers, outside dependencies and build output.
fichiers_projet() {
  find "$cible" \( -name .git -o -name node_modules -o -name target -o -name .venv -o -name .izanagi \) -prune -o \
    -type f \( -name package.json -o -name Cargo.toml -o -name pyproject.toml \
    -o -name 'vitest.config.*' -o -name 'vite.config.*' -o -name 'playwright.config.*' \) -print
}

# Test folders: tests/unitaires and tests/fonctionnels, at the root or in a component.
while IFS= read -r dossier; do
  rel="${dossier#"$cible"/}"
  case "$rel" in
    */unitaires) move "$rel" "${rel%unitaires}unit" ;;
    */fonctionnels) move "$rel" "${rel%fonctionnels}functional" ;;
  esac
done < <(find "$cible" \( -name .git -o -name node_modules -o -name target -o -name .venv \) -prune -o \
  -type d \( -path '*/tests/unitaires' -o -path '*/tests/fonctionnels' \) -print | LC_ALL=C sort)
# Rust: tests/fonctionnel_<name>.rs becomes tests/functional_<name>.rs.
while IFS= read -r f; do
  rel="${f#"$cible"/}"
  nouveau="$(dirname "$rel")/functional_${rel##*/fonctionnel_}"
  move "$rel" "$nouveau"
  rewrite "$cible/$nouveau" "$tokens"
done < <(find "$cible" \( -name .git -o -name target \) -prune -o -type f -path '*/tests/fonctionnel_*.rs' -print | LC_ALL=C sort)
while IFS= read -r f; do
  rewrite "$f" "$tokens"
done < <(fichiers_projet | LC_ALL=C sort)

# Workflows and scripts set up by Izanagi, under their English names.
move .github/workflows/securite.yml .github/workflows/security.yml
move .github/workflows/deploiement.yml .github/workflows/deploy.yml
move scripts/notes-de-version.sh scripts/release-notes.sh

# scripts/check.sh: the section markers and step labels that check-contract.sh
# reads, and the environment variables. The rest follows at upgrade's merge.
rewrite "$cible/scripts/check.sh" "$tokens"'
s/^# --- composant /# --- component /
s/^\([[:space:]]*\)--complet)/\1--complet | --full)/
s/\(echo "-- [^"]*\) : unitaire"/\1: unit"/
s/\(echo "-- [^"]*\) : integration"/\1: integration"/
s/\(echo "-- [^"]*\) : fonctionnelle"/\1: functional"/
s/echo "-- projet: functional"/echo "-- project: functional"/
s/IZANAGI_NAVIGATEUR:-} == non/IZANAGI_BROWSER:-} == no/
'
for w in "$cible"/.github/workflows/*.yml; do
  [[ -f $w ]] || continue
  rewrite "$w" "$tokens"'
s/IZANAGI_NAVIGATEUR: \(.*\)'"'"'oui'"'"' || '"'"'non'"'"'/IZANAGI_BROWSER: \1'"'"'yes'"'"' || '"'"'no'"'"'/
s/^  analyse:\([[:space:]]*\)$/  analysis:\1/
s/^\(    needs: \[.*\)analyse\]/\1analysis]/
s/needs\.analyse\.result/needs.analysis.result/
s#bash scripts/notes-de-version\.sh#bash scripts/release-notes.sh#
'
done

# docs/agents/harness.md: headings, labels and lines in the 0.10 format.
rewrite "$cible/docs/agents/harness.md" "$tokens"'
s/check\.sh --complet/check.sh --full/g
s/^# Harnais de test$/# Test harness/
s/^- \*\*Type\*\* : /- **Type**: /
s/^- \*\*Systèmes cibles\*\* : /- **Target systems**: /
s/^- \*\*Test manuel\*\* : /- **Manual test**: /
s/^- \*\*Déploiement\*\* : /- **Deployment**: /
s/^\(- \*\*[A-Za-z ]*\*\*: \)à préciser\.$/\1to define./
s/^## Composants$/## Components/
s/^## Couches de test$/## Test layers/
s/^| Nom | Chemin | Pile | Lancement |$/| Name | Path | Stack | Launch |/
s/^| Composant | Couche | Dossier | Commande |$/| Component | Layer | Folder | Command |/
s/^- composant : /- component: /
s/^- couche : /- layer: /
s/^\(- layer: [^|]*| *\)unitaire\( *|\)/\1unit\2/
s/^\(- layer: [^|]*| *\)fonctionnelle\( *|\)/\1functional\2/
s/^- layer: projet |/- layer: project |/
s/^\(| [^|]* | \)unitaire\( |\)/\1unit\2/
s/^\(| [^|]* | \)intégration\( |\)/\1integration\2/
s/^\(| [^|]* | \)fonctionnelle\( |\)/\1functional\2/
s/^| projet | functional |/| project | functional |/
s/| sans objet | sans objet |$/| not applicable | not applicable |/
s/| à préciser |/| to define |/g
s/| à préciser |/| to define |/g
s/^\(- layer: .*| *\)à préciser\( *|.*\)$/\1to define\2/
s/^\(- layer: .*| *\)à préciser$/\1to define/
s/, puis --doc/, then --doc/g
s/--test <nom>, pour chaque test hors functional_\*/--test <name>, for each test outside functional_*/g
s/^Aucune couche sans composant\.$/No layer without a component./
s#^Aucun composant pour l'"'"'instant : `/izanagi:init` en ajoute\.$#No component yet: `/izanagi:init` adds some.#
s#^Le contrat de vérification de ce projet\. Le script `check-contract\.sh` du plugin Izanagi, que lance `/izanagi:init`, compare ce fichier à `scripts/check\.sh`, à la CI et à `scripts/dev\.sh`\.$#The verification contract of this project. The `check-contract.sh` script of the Izanagi plugin, run by `/izanagi:init`, compares this file with `scripts/check.sh`, the CI and `scripts/dev.sh`.#
s#^`scripts/check\.sh` lance les couches unitaire et intégration de chaque composant\. `scripts/check\.sh --full` lance en plus les couches fonctionnelles, puis l'"'"'entrée fonctionnelle du projet\.$#`scripts/check.sh` runs the unit and integration layers of each component. `scripts/check.sh --full` also runs the functional layers, then the project'"'"'s functional entry.#
'

# docs/standards/*.md: the headings the flows read, and the exclusion lines.
for regles in "$cible"/docs/standards/*.md; do
  [[ -f $regles ]] || continue
  rewrite "$regles" '
s#references/langages/#references/languages/#g
s/^## Règles du projet$/## Project rules/
s/^## À proposer au plugin$/## For the plugin/
s/^\(`\{0,1\}\)Écarte : \(R[0-9<n>]*\), parce que /\1Exclude: \2, because /
'
done

[[ $ecrit -eq 1 ]] || echo "already migrated"
