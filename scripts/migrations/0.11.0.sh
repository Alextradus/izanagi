#!/usr/bin/env bash
# Migrates a project set up in 0.10 to 0.11 (decisions 162, 163, 175, 176).
#
#   0.11.0.sh <project>
#
# - .izanagi/config.env: adds `team=solo` if it is missing, after the `language=`
#   line (`langue_publique=` before 0.10) as in the template (at the end without a `language=` line), and sets
#   `izanagi_version` to 0.11.0.
# - .claude/.gitignore: created with `settings.local.json` when it is missing.
# - .claude/settings.json: not written. When it does not enable the plugin
#   (`plugin_declared` says `no`), prints `to merge   .claude/settings.json`:
#   /izanagi:upgrade adds the `extraKnownMarketplaces` and `enabledPlugins` keys
#   without touching the other settings. A `false` the user set stays.
#
# CLAUDE.md and CONTRIBUTING.md come through upgrade's comparison to the template.
# Runs while a flow is open: it touches no key of a flow's state.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated` (the `to merge` line stays as long as it applies). Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.11.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.11.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi
ignore="$cible/.claude/.gitignore"
reglages="$cible/.claude/settings.json"

version="$(kv_get "$config" izanagi_version || true)"
monte=0
if [[ -z $version ]] || version_lt "$version" 0.11.0; then monte=1; fi
a_la_cle=0
grep -q '^team=' "$config" && a_la_cle=1
ignore_ok=0
[[ -f $ignore ]] && ignore_ok=1
ecrit=0

if [[ $monte -eq 1 || $a_la_cle -eq 0 ]]; then
  tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
  pose=$a_la_cle
  vu_version=0
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    if [[ $monte -eq 1 && $ligne == izanagi_version=* ]]; then
      ligne="izanagi_version=0.11.0"
      vu_version=1
    fi
    printf '%s\n' "$ligne"
    if [[ $pose -eq 0 && ($ligne == language=* || $ligne == langue_publique=*) ]]; then
      printf 'team=solo\n'
      pose=1
    fi
  done <"$config" >"$tmp"
  # A config.env without a `language=` or `izanagi_version=` line gets the key at the end.
  if [[ $pose -eq 0 ]]; then printf 'team=solo\n' >>"$tmp"; fi
  if [[ $monte -eq 1 && $vu_version -eq 0 ]]; then printf 'izanagi_version=0.11.0\n' >>"$tmp"; fi
  if cmp -s "$tmp" <(tr -d '\r' <"$config"); then
    rm -f "$tmp"
  else
    mv "$tmp" "$config"
    echo "wrote      .izanagi/config.env"
    ecrit=1
  fi
fi

if [[ $ignore_ok -eq 0 ]]; then
  mkdir -p "$cible/.claude"
  cp "$izanagi_lib_dir/../templates/core/.claude/.gitignore" "$ignore"
  echo "wrote      .claude/.gitignore"
  ecrit=1
fi

a_fusionner=0
[[ $(plugin_declared "$reglages") == no ]] && a_fusionner=1
[[ $a_fusionner -eq 1 ]] && echo "to merge   .claude/settings.json"

[[ $ecrit -eq 1 || $a_fusionner -eq 1 ]] || echo "already migrated"
