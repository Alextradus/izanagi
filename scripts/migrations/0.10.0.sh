#!/usr/bin/env bash
# Migrates a project set up in 0.9 to 0.10 (decisions 152 to 155 and 159).
#
#   0.10.0.sh <project>
#
# - Refuses to run as long as a flow is open: a local or remote branch of the
#   project, or the working tree, carries .izanagi/state.env. The state of an open
#   flow keeps its old keys, which 0.10 no longer reads.
# - .izanagi/config.env: renames the keys into English (table of the 0.10 spec),
#   translates the values that are words of the plugin (`bloque` becomes `block`,
#   `oui` becomes `yes`…) and sets `izanagi_version` to 0.10.0. The values written
#   by the user do not change.
# - .izanagi/refus.log becomes .izanagi/refusals.log, and .izanagi/.gitignore follows.
# - docs/agents/harness.md: `check.sh --complet` becomes `check.sh --full`.
# - docs/standards/*.md: `references/langages/` becomes `references/languages/`.
#
# The project's journals, specs and plans do not change. scripts/check.sh accepts
# `--full` after upgrade's setup; it keeps `--complet` as a synonym.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated`. Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.10.0.sh <project>" >&2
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
  if [[ -n $ligne && $ligne != \#* && $ligne == *=* ]]; then
    cle="${ligne%%=*}"
    valeur="${ligne#*=}"
    [[ -n ${cles[$cle]:-} ]] && cle="${cles[$cle]}"
    case "$cle" in
      hook_push | hook_verification | hook_destructive | browser | mutation | vault)
        [[ -n ${mots[$valeur]:-} ]] && valeur="${mots[$valeur]}"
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

# --- harness.md : check.sh --complet devient --full ---
harness="$cible/docs/agents/harness.md"
if [[ -f $harness ]] && grep -q 'check\.sh --complet' "$harness"; then
  tmp="$(mktemp "$cible/.izanagi/harness.XXXXXX")"
  sed 's/check\.sh --complet/check.sh --full/g' "$harness" >"$tmp"
  mv "$tmp" "$harness"
  echo "wrote      docs/agents/harness.md"
  ecrit=1
fi

# --- docs/standards/*.md: the folder of the plugin's rules changes name ---
for regles in "$cible"/docs/standards/*.md; do
  [[ -f $regles ]] && grep -q 'references/langages/' "$regles" || continue
  tmp="$(mktemp "$cible/.izanagi/standards.XXXXXX")"
  sed 's#references/langages/#references/languages/#g' "$regles" >"$tmp"
  mv "$tmp" "$regles"
  echo "wrote      docs/standards/$(basename "$regles")"
  ecrit=1
done

[[ $ecrit -eq 1 ]] || echo "already migrated"
