#!/usr/bin/env bash
# Commands of a game project (decisions 229, 233).
#
#   game.sh lfs <project>
#   game.sh gut <Godot version>
#
# gut (#112): prints the GUT version that runs on the minor version of
# <Godot version> (`4.3`, `4.3.1` or `4.3.stable.official.<hash>`), read in the
# "GUT versions" table of references/engines/godot.md. Exits with 1 when the
# table has no line for that minor version, with 2 on a wrong call.
#
# lfs: reads the `- **Engine**: <engine>.` line and the `- tool: <name> | …`
# lines of <project>/docs/agents/harness.md, and appends to
# <project>/.gitattributes the line `<pattern> filter=lfs diff=lfs merge=lfs -text`
# for each pattern of templates/game/lfs/<engine>.txt and <name>.txt that the
# file does not have yet. A list line `!<pattern>` keeps <pattern> out of LFS
# (#117): the line `<pattern> !filter !diff !merge` goes after every LFS line,
# since the last matching line of .gitattributes wins. Godot's list keeps
# `**/addons/**` out: the fonts and images of an addon such as GUT stay plain
# files. The other lines stay as they are. Prints `added      <pattern>` per LFS
# line written, `excluded   <pattern>` per exclusion written or moved to the end,
# `up to date` when nothing changed.
# A tool without a list is skipped with `game.sh: no LFS list for <name>`.
# Exits with 2 on a wrong call or outside a game project.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"

if [[ $# -ne 2 || ( $1 != lfs && $1 != gut ) ]]; then
  echo "game.sh: usage: game.sh lfs <project> | game.sh gut <Godot version>" >&2
  exit 2
fi

if [[ $1 == gut ]]; then
  if [[ ! $2 =~ ^([0-9]+\.[0-9]+)([.][0-9a-z.]*)?$ ]]; then
    echo "game.sh: Godot version \"$2\" not understood: 4.3, 4.3.1 or 4.3.stable…" >&2
    exit 2
  fi
  mineure="${BASH_REMATCH[1]}"
  gut="$(tr -d '\r' <"$racine/references/engines/godot.md" |
    awk -v v="$mineure" '/^#+ / { dedans = ($0 == "### GUT versions"); next }
      dedans && $0 ~ /^\| [0-9]/ { split($0, c, /[ |]+/); if (c[2] == v) { print c[3]; exit } }')"
  if [[ -z $gut ]]; then
    echo "game.sh: no GUT version known for Godot $mineure: read the \"Version Links\" table of https://github.com/bitwes/Gut#version-links, then add the line to references/engines/godot.md" >&2
    exit 1
  fi
  echo "$gut"
  exit 0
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
exclusions=()
for nom in "${listes[@]}"; do
  liste="$racine/templates/game/lfs/$nom.txt"
  if [[ ! $nom =~ ^[a-z0-9-]+$ || ! -f $liste ]]; then
    echo "game.sh: no LFS list for $nom"
    continue
  fi
  while IFS= read -r motif || [[ -n $motif ]]; do
    motif="${motif%$'\r'}"
    [[ -z $motif ]] && continue
    if [[ $motif == '!'* ]]; then
      exclusions+=("${motif#!}")
      continue
    fi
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
# The exclusions after the last LFS line: an exclusion already there and after
# it stays; otherwise it is removed and written again at the end.
for motif in "${exclusions[@]}"; do
  ligne="$motif !filter !diff !merge"
  if [[ -f $attributs ]] && tr -d '\r' <"$attributs" | awk -v l="$ligne" '
      $0 == l { pos = NR } /filter=lfs/ { lfs = NR } END { exit !(pos && pos > lfs) }'; then
    continue
  fi
  if [[ -f $attributs ]]; then
    tr -d '\r' <"$attributs" | awk -v l="$ligne" '$0 != l' >"$attributs.izanagi"
    mv "$attributs.izanagi" "$attributs"
  fi
  if [[ -s $attributs && $(tail -c 1 "$attributs" | od -An -c | tr -d ' ') != '\n' ]]; then
    printf '\n' >>"$attributs"
  fi
  printf '%s\n' "$ligne" >>"$attributs"
  echo "excluded   $motif"
  ajoutes=$((ajoutes + 1))
done
((ajoutes > 0)) || echo "up to date"
