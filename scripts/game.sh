#!/usr/bin/env bash
# Commands of a game project (decisions 229, 233).
#
#   game.sh lfs <project>
#
# lfs: reads the `- **Engine**: <engine>.` line and the `- tool: <name> | …`
# lines of <project>/docs/agents/harness.md, and appends to
# <project>/.gitattributes the line `<pattern> filter=lfs diff=lfs merge=lfs -text`
# for each pattern of templates/game/lfs/<engine>.txt and <name>.txt that the
# file does not have yet. The other lines stay as they are. Prints
# `added      <pattern>` per line written, `up to date` when none is.
# A tool without a list is skipped with `game.sh: no LFS list for <name>`.
# Exits with 2 on a wrong call or outside a game project.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"

if [[ $# -ne 2 || $1 != lfs ]]; then
  echo "game.sh: usage: game.sh lfs <project>" >&2
  exit 2
fi
projet="$2"
harness="$projet/docs/agents/harness.md"
if [[ ! -f $harness ]] || ! grep -qxF -- '- **Type**: game.' <(tr -d '\r' <"$harness"); then
  echo "game.sh: $projet is not a game project (no \"- **Type**: game.\" line in docs/agents/harness.md)" >&2
  exit 2
fi

# The lists to read: the engine's, then each tool's, in the order of harness.md.
listes=()
moteur="$(tr -d '\r' <"$harness" | sed -n 's/^- \*\*Engine\*\*: \([a-z0-9-]*\)\.$/\1/p' | head -1)"
[[ -n $moteur && $moteur != none ]] && listes+=("$moteur")
while IFS= read -r outil; do
  listes+=("$outil")
done < <(tr -d '\r' <"$harness" | sed -n 's/^- tool: *\([^ |]*\) *|.*/\1/p')

attributs="$projet/.gitattributes"
ajoutes=0
for nom in "${listes[@]}"; do
  liste="$racine/templates/game/lfs/$nom.txt"
  if [[ ! $nom =~ ^[a-z0-9-]+$ || ! -f $liste ]]; then
    echo "game.sh: no LFS list for $nom"
    continue
  fi
  while IFS= read -r motif || [[ -n $motif ]]; do
    motif="${motif%$'\r'}"
    [[ -z $motif ]] && continue
    # Already there: a line whose first field is the pattern.
    if [[ -f $attributs ]] && tr -d '\r' <"$attributs" | awk -v m="$motif" '$1 == m { t = 1 } END { exit !t }'; then
      continue
    fi
    # A file whose last line has no newline gets one first.
    if [[ -s $attributs && $(tail -c 1 "$attributs" | od -An -c | tr -d ' ') != '\n' ]]; then
      printf '\n' >>"$attributs"
    fi
    printf '%s filter=lfs diff=lfs merge=lfs -text\n' "$motif" >>"$attributs"
    echo "added      $motif"
    ajoutes=$((ajoutes + 1))
  done <"$liste"
done
((ajoutes > 0)) || echo "up to date"
