#!/usr/bin/env bash
# Migrates a project set up in 0.12 to 0.13 (decision 240).
#
#   0.13.0.sh <project>
#
# - .izanagi/config.env: sets `izanagi_version` to 0.13.0. In a game
#   (`- **Type**: game.` in docs/agents/harness.md), adds `gdd=docs/gdd.md`
#   when the key is missing.
# - docs/agents/harness.md of a game: not written. When it has no `Engine`
#   line or no `## Tools` section, prints `to merge   docs/agents/harness.md`:
#   /izanagi:upgrade asks for the engine and writes the line and the section.
# - .gitattributes of a game: not written. When `scripts/game.sh lfs` would
#   add lines (from the engine and the `- tool:` lines of harness.md), prints
#   `to merge   .gitattributes`: /izanagi:upgrade runs game.sh lfs.
#
# A project that is not a game gets only the version. The component's stack
# does not change. Runs while a flow is open: it touches no key of a flow's
# state, and a plan in progress keeps its slices without `**Playtest:**` lines.
#
# Prints one line per written file. Run again on a migrated project, prints
# `already migrated` (the `to merge` lines stay as long as they apply).
# Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"
racine="$(cd "$(dirname "$0")/../.." && pwd)"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.13.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.13.0.sh: .izanagi/config.env missing: run the 0.4.0 migration first" >&2
  exit 2
fi
harness="$cible/docs/agents/harness.md"
jeu=0
if [[ -f $harness ]] && tr -d '\r' <"$harness" | grep -qxF -- '- **Type**: game.'; then
  jeu=1
fi
ecrit=0

version="$(kv_get "$config" izanagi_version || true)"
gdd="$(kv_get "$config" gdd || true)"
if [[ -z $version ]] || version_lt "$version" 0.13.0 || [[ $jeu -eq 1 && -z $gdd ]]; then
  tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
  vu=0
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    if [[ $ligne == izanagi_version=* ]] && { [[ -z $version ]] || version_lt "$version" 0.13.0; }; then
      ligne="izanagi_version=0.13.0"
      vu=1
    fi
    printf '%s\n' "$ligne"
    # The gdd key goes after `spec`, where install.sh writes it.
    if [[ $jeu -eq 1 && -z $gdd && $ligne == spec=* ]]; then
      printf 'gdd=docs/gdd.md\n'
      gdd=docs/gdd.md
    fi
  done <"$config" >"$tmp"
  if [[ $vu -eq 0 && -z $version ]]; then printf 'izanagi_version=0.13.0\n' >>"$tmp"; fi
  if [[ $jeu -eq 1 && -z $gdd ]]; then printf 'gdd=docs/gdd.md\n' >>"$tmp"; fi
  mv "$tmp" "$config"
  echo "wrote      .izanagi/config.env"
  ecrit=1
fi

a_fusionner=0
if [[ $jeu -eq 1 ]]; then
  propre="$(tr -d '\r' <"$harness")"
  if ! grep -qE '^- \*\*Engine\*\*: [a-z0-9-]+\.$' <<<"$propre" || ! grep -qxF '## Tools' <<<"$propre"; then
    echo "to merge   docs/agents/harness.md"
    a_fusionner=1
  fi
  # game.sh lfs on a copy: the lines it would add, without touching the project.
  copie="$(mktemp -d)"
  trap 'rm -rf "$copie"' EXIT
  mkdir -p "$copie/docs/agents"
  cp "$harness" "$copie/docs/agents/harness.md"
  [[ -f $cible/.gitattributes ]] && cp "$cible/.gitattributes" "$copie/.gitattributes"
  # The output is read whole first: `grep -q` on a pipe would stop game.sh
  # with SIGPIPE, and pipefail would turn the match into a failure.
  lignes_lfs="$(bash "$racine/scripts/game.sh" lfs "$copie")"
  if grep -qE '^(added|excluded) ' <<<"$lignes_lfs"; then
    echo "to merge   .gitattributes"
    a_fusionner=1
  fi
fi

[[ $ecrit -eq 1 || $a_fusionner -eq 1 ]] || echo "already migrated"
