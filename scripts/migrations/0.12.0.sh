#!/usr/bin/env bash
# Migrates a project set up in 0.11 to 0.12 (decisions 202, 203, 214).
#
#   0.12.0.sh <project>
#
# - .izanagi/.gitignore: adds `audit/` and `cache/` when they are missing, so that the
#   runs of /izanagi:audit and the KEV catalogue of cve.sh stay out of git.
# - .izanagi/config.env: sets `izanagi_version` to 0.12.0, adds `cve_score=8.0` and
#   `cve_epss=0.10` when they are missing.
# - docs/agents/harness.md: not written. When it has no `**Security domains**` line,
#   prints `to merge   docs/agents/harness.md`: /izanagi:upgrade proposes the domains as
#   init does and adds the line after the `Deployment` line.
#
# Runs while a flow is open: it touches no key of a flow's state.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated` (the `to merge` line stays as long as it applies). Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.12.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.12.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi
ignore="$cible/.izanagi/.gitignore"
harness="$cible/docs/agents/harness.md"
ecrit=0

ignore_ecrit=0
for motif in audit/ cache/; do
  if ! { [[ -f $ignore ]] && tr -d '\r' <"$ignore" | grep -qxF "$motif"; }; then
    # A file without a final newline gets one before the new line.
    if [[ -s $ignore && -n $(tail -c 1 "$ignore") ]]; then printf '\n' >>"$ignore"; fi
    printf '%s\n' "$motif" >>"$ignore"
    ignore_ecrit=1
  fi
done
if [[ $ignore_ecrit -eq 1 ]]; then
  echo "wrote      .izanagi/.gitignore"
  ecrit=1
fi

version="$(kv_get "$config" izanagi_version || true)"
score="$(kv_get "$config" cve_score || true)"
epss="$(kv_get "$config" cve_epss || true)"
if [[ -z $version || -z $score || -z $epss ]] || version_lt "$version" 0.12.0; then
  tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
  vu=0
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    if [[ $ligne == izanagi_version=* ]] && { [[ -z $version ]] || version_lt "$version" 0.12.0; }; then
      ligne="izanagi_version=0.12.0"
      vu=1
    fi
    printf '%s\n' "$ligne"
  done <"$config" >"$tmp"
  if [[ $vu -eq 0 && -z $version ]]; then printf 'izanagi_version=0.12.0\n' >>"$tmp"; fi
  [[ -n $score ]] || printf 'cve_score=8.0\n' >>"$tmp"
  [[ -n $epss ]] || printf 'cve_epss=0.10\n' >>"$tmp"
  mv "$tmp" "$config"
  echo "wrote      .izanagi/config.env"
  ecrit=1
fi

a_fusionner=0
if [[ -f $harness && -z $(security_domains_line "$harness") ]]; then
  echo "to merge   docs/agents/harness.md"
  a_fusionner=1
fi

[[ $ecrit -eq 1 || $a_fusionner -eq 1 ]] || echo "already migrated"
