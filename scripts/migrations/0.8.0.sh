#!/usr/bin/env bash
# Migrates a project set up in 0.7 to 0.8 (decision 137).
#
#   0.8.0.sh <project>
#
# - .izanagi/config.env: adds `langue_publique=fr` if it is missing, after
#   `mutation_delai=` as in the template. Adds `version_composant` if it is missing,
#   and gives it the first component of harness.md if it is empty (empty without a
#   component). Sets `izanagi_version` to 0.8.0.
# - docs/agents/harness.md: adds the line `- **Déploiement** : à préciser.` under
#   the "Test manuel" line if it is missing, whatever the type. For an api or
#   web-frontend type, then prints a `to define` line.
#
# The other 0.8 files (release.yml, deploiement.yml, notes-de-version.sh, the PR
# template) are missing from the project, and ci.yml, securite.yml and
# dependabot.yml differ from the template: upgrade's setup creates them or shows
# their gap. CHANGELOG.md is born at the first release.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated`. Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.8.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.8.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi
harness="$cible/docs/agents/harness.md"

# First component of harness.md: `- composant : <name> | …`. Empty without a component.
premier=""
if [[ -f $harness ]]; then
  premier="$(tr -d '\r' <"$harness" | sed -n 's/^- composant : \([^|]*\)|.*/\1/p' | head -1 | tr -d ' ')"
fi

version="$(kv_get "$config" izanagi_version || true)"
monte=0
if [[ -z $version ]] || version_lt "$version" 0.8.0; then monte=1; fi
a_langue=0 a_vc=0
grep -q '^langue_publique=' "$config" && a_langue=1
grep -q '^version_composant=' "$config" && a_vc=1
vc="$(kv_get "$config" version_composant || true)"
remplir_vc=0
[[ -z $vc && -n $premier ]] && remplir_vc=1
config_a_faire=0
[[ $monte -eq 1 || $a_langue -eq 0 || $a_vc -eq 0 || $remplir_vc -eq 1 ]] && config_a_faire=1
harness_a_faire=0
[[ -f $harness ]] && ! grep -q '^- \*\*Déploiement\*\* : ' "$harness" && harness_a_faire=1

if [[ $config_a_faire -eq 0 && $harness_a_faire -eq 0 ]]; then
  echo "already migrated"
  exit 0
fi

# --- config.env ---
if [[ $config_a_faire -eq 1 ]]; then
  tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
  vu_version=0
  # Template order: langue_publique follows mutation_delai, version_composant
  # follows langue_publique.
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    cle="${ligne%%=*}"
    if [[ $monte -eq 1 && $cle == izanagi_version && $ligne == *=* ]]; then
      ligne="izanagi_version=0.8.0"
      vu_version=1
    fi
    if [[ $remplir_vc -eq 1 && $ligne == version_composant=* ]]; then ligne="version_composant=$premier"; fi
    printf '%s\n' "$ligne"
    if [[ $ligne == mutation_delai=* && $a_langue -eq 0 ]]; then
      printf 'langue_publique=fr\n'
      a_langue=1
      ligne="langue_publique=fr"
    fi
    if [[ $ligne == langue_publique=* && $a_vc -eq 0 ]]; then
      printf 'version_composant=%s\n' "$premier"
      a_vc=1
    fi
  done <"$config" >"$tmp"
  # A config.env without these lines gets the keys at the end.
  [[ $a_langue -eq 1 ]] || printf 'langue_publique=fr\n' >>"$tmp"
  [[ $a_vc -eq 1 ]] || printf 'version_composant=%s\n' "$premier" >>"$tmp"
  if [[ $monte -eq 1 && $vu_version -eq 0 ]]; then printf 'izanagi_version=0.8.0\n' >>"$tmp"; fi
  mv "$tmp" "$config"
  echo "wrote      .izanagi/config.env"
fi

[[ $harness_a_faire -eq 1 ]] || exit 0

# --- harness.md ---
# The line goes under "Test manuel", otherwise under "Type", otherwise at the end.
deploiement='- **Déploiement** : à préciser.'
tmp="$(mktemp "$cible/.izanagi/harness.XXXXXX")"
contenu="$(tr -d '\r' <"$harness")"
if grep -q '^- \*\*Test manuel\*\* : ' <<<"$contenu"; then
  repere='- **Test manuel** : '
elif grep -q '^- \*\*Type\*\* : ' <<<"$contenu"; then
  repere='- **Type** : '
else
  repere=""
fi
if [[ -n $repere ]]; then
  awk -v repere="$repere" -v ligne="$deploiement" '
    { print }
    !fait && index($0, repere) == 1 { print ligne; fait = 1 }' <<<"$contenu" >"$tmp"
else
  printf '%s\n%s\n' "$contenu" "$deploiement" >"$tmp"
fi
mv "$tmp" "$harness"
echo "wrote      docs/agents/harness.md"

type="$(sed -n 's/^- \*\*Type\*\* : \(.*\)\.$/\1/p' <<<"$contenu" | head -1)"
if [[ $type == api || $type == web-frontend ]]; then
  echo "to define  deployment: write the command in docs/agents/harness.md, then run /izanagi:upgrade again"
fi
