#!/usr/bin/env bash
# Migrates a project set up in 0.5 to 0.6.
#
#   0.6.0.sh <project>
#
# - Adds `hook_destructif=demande` to .izanagi/config.env, after the
#   `hook_verification=` line, as in the template, and sets `izanagi_version` to 0.6.0.
# - Adds `refus.log` to .izanagi/.gitignore.
# - Sets up .claude/settings.json with the template's `permissions.deny` rules if it
#   is missing. If it exists without all these rules, does not write it and prints
#   `to merge   .claude/settings.json`: /izanagi:upgrade adds the rules without
#   touching the other settings.
#
# The other 0.6 files (.gitleaks.toml, dependabot.yml, securite.yml,
# docs/standards/) are missing from the project: upgrade's setup creates them.
#
# Prints one line per file. Run again on a migrated project, prints
# `already migrated`. Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.6.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.6.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi
ignore="$cible/.izanagi/.gitignore"
reglages="$cible/.claude/settings.json"

version="$(kv_get "$config" izanagi_version || true)"
monte=0
if [[ -z $version ]] || version_lt "$version" 0.6.0; then monte=1; fi
a_la_cle=0
grep -q '^hook_destructif=' "$config" && a_la_cle=1
ignore_ok=0
grep -qx 'refus.log' "$ignore" 2>/dev/null && ignore_ok=1
regles_ok=0
[[ -f $reglages && -z $(regles_deny_absentes "$reglages") ]] && regles_ok=1

if [[ $monte -eq 0 && $a_la_cle -eq 1 && $ignore_ok -eq 1 && $regles_ok -eq 1 ]]; then
  echo "already migrated"
  exit 0
fi

if [[ $monte -eq 1 || $a_la_cle -eq 0 ]]; then
  tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
  pose=$a_la_cle
  vu_version=0
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    if [[ $monte -eq 1 && $ligne == izanagi_version=* ]]; then
      ligne="izanagi_version=0.6.0"
      vu_version=1
    fi
    printf '%s\n' "$ligne"
    if [[ $pose -eq 0 && $ligne == hook_verification=* ]]; then
      printf 'hook_destructif=demande\n'
      pose=1
    fi
  done <"$config" >"$tmp"
  # A config.env without a `hook_verification=` or `izanagi_version=` line gets the key at the end.
  if [[ $pose -eq 0 ]]; then printf 'hook_destructif=demande\n' >>"$tmp"; fi
  if [[ $monte -eq 1 && $vu_version -eq 0 ]]; then printf 'izanagi_version=0.6.0\n' >>"$tmp"; fi
  mv "$tmp" "$config"
  echo "wrote      .izanagi/config.env"
fi

if [[ $ignore_ok -eq 0 ]]; then
  # Without a final newline, the pattern would stick to the last line.
  if [[ -s $ignore && -n $(tail -c 1 "$ignore") ]]; then printf '\n' >>"$ignore"; fi
  printf 'refus.log\n' >>"$ignore"
  echo "wrote      .izanagi/.gitignore"
fi

if [[ ! -f $reglages ]]; then
  mkdir -p "$cible/.claude"
  cp "$izanagi_lib_dir/../templates/core/.claude/settings.json" "$reglages"
  echo "created    .claude/settings.json"
elif [[ $regles_ok -eq 0 ]]; then
  echo "to merge   .claude/settings.json"
fi
