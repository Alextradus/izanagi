#!/usr/bin/env bash
# Migrates a project set up in 0.4 to 0.5.
#
#   0.5.0.sh <project>
#
# - Adds the `chemins_sensibles` key, empty, to .izanagi/config.env, after the
#   `taille_tranche=` line, as in the template.
# - Sets `izanagi_version` to 0.5.0.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated`. Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.5.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.5.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi

version="$(kv_get "$config" izanagi_version || true)"
a_la_cle=0
grep -q '^chemins_sensibles=' "$config" && a_la_cle=1
monte=0
if [[ -z $version ]] || version_lt "$version" 0.5.0; then monte=1; fi

if [[ $a_la_cle -eq 1 && $monte -eq 0 ]]; then
  echo "already migrated"
  exit 0
fi

tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
pose=$a_la_cle
vu_version=0
while IFS= read -r ligne || [[ -n $ligne ]]; do
  ligne="${ligne%$'\r'}"
  if [[ $monte -eq 1 && $ligne == izanagi_version=* ]]; then
    ligne="izanagi_version=0.5.0"
    vu_version=1
  fi
  printf '%s\n' "$ligne"
  if [[ $pose -eq 0 && $ligne == taille_tranche=* ]]; then
    printf 'chemins_sensibles=\n'
    pose=1
  fi
done <"$config" >"$tmp"
# A config.env without a `taille_tranche=` or `izanagi_version=` line gets the key at the end.
if [[ $pose -eq 0 ]]; then printf 'chemins_sensibles=\n' >>"$tmp"; fi
if [[ $monte -eq 1 && $vu_version -eq 0 ]]; then printf 'izanagi_version=0.5.0\n' >>"$tmp"; fi
mv "$tmp" "$config"
echo "wrote      .izanagi/config.env"
