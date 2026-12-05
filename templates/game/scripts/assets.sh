#!/usr/bin/env bash
# Exports the game's assets and checks the exports (Izanagi, decision 231).
#
#   scripts/assets.sh export   runs the export of each source of the `tool:`
#                              lines of docs/agents/harness.md, then writes the
#                              SHA-256 of each exported source in assets/.exports
#   scripts/assets.sh check    fails when a source changed since its export,
#                              was never exported, or its export is missing
#
# A `tool:` line: `- tool: <name> | <version> | <source glob> -> <export folder>`.
# This script exports `blender` (one .glb per .blend) and `aseprite` (one .png
# per .aseprite); the lines of other tools are skipped. `check` compares hashes,
# not dates, so a fresh clone passes. It needs neither Blender nor Aseprite.
set -euo pipefail
shopt -s nullglob globstar

cd "$(dirname "$0")/.."
harness=docs/agents/harness.md
registre=assets/.exports

if [[ $# -ne 1 || ( $1 != export && $1 != check ) ]]; then
  echo "assets.sh: usage: scripts/assets.sh export|check" >&2
  exit 2
fi

empreinte() { # empreinte <file>: its SHA-256.
  if command -v sha256sum >/dev/null; then
    sha256sum "$1" | cut -c1-64
  else
    shasum -a 256 "$1" | cut -c1-64
  fi
}

# The tool lines this script knows: `<tool>|<glob>|<folder>`, one per line.
lignes=()
while IFS='|' read -r outil _ reste; do
  outil="$(echo "$outil" | tr -d ' ')"
  case "$outil" in blender | aseprite) ;; *) continue ;; esac
  motif="$(echo "${reste%%->*}" | sed 's/^ *//; s/ *$//')"
  dossier="$(echo "${reste#*->}" | sed 's/^ *//; s/ *$//; s:/*$::')"
  lignes+=("$outil|$motif|$dossier")
done < <(tr -d '\r' <"$harness" | sed -n 's/^- tool: *//p')

# export_de <tool> <source> <folder>: the export path of a source.
export_de() {
  local base
  base="$(basename "${2%.*}")"
  case "$1" in
    blender) echo "$3/$base.glb" ;;
    aseprite) echo "$3/$base.png" ;;
  esac
}

declare -A connus=()
if [[ -f $registre ]]; then
  while read -r h chemin; do
    [[ -n $chemin ]] && connus[$chemin]="$h"
  done < <(tr -d '\r' <"$registre")
fi

ecarts=0
if [[ $1 == check ]]; then
  for l in "${lignes[@]}"; do
    IFS='|' read -r outil motif dossier <<<"$l"
    # shellcheck disable=SC2206
    sources=($motif)
    for s in "${sources[@]}"; do
      if [[ -z ${connus[$s]:-} ]]; then
        echo "assets.sh: $s never exported"
        ecarts=$((ecarts + 1))
      elif [[ ${connus[$s]} != "$(empreinte "$s")" ]]; then
        echo "assets.sh: $s changed since its export"
        ecarts=$((ecarts + 1))
      elif sortie="$(export_de "$outil" "$s" "$dossier")" && [[ ! -f $sortie ]]; then
        echo "assets.sh: $sortie missing, run scripts/assets.sh export"
        ecarts=$((ecarts + 1))
      fi
    done
  done
  ((ecarts == 0)) || exit 1
  echo "assets.sh: exports up to date"
  exit 0
fi

# export: a failed export keeps the old line of its source, so `check` still fails.
for l in "${lignes[@]}"; do
  IFS='|' read -r outil motif dossier <<<"$l"
  # shellcheck disable=SC2206
  sources=($motif)
  for s in "${sources[@]}"; do
    sortie="$(export_de "$outil" "$s" "$dossier")"
    mkdir -p "$dossier"
    echo "assets.sh: $outil $s -> $sortie"
    case "$outil" in
      blender)
        if [[ $sortie == *"'"* || $sortie == *\\* ]]; then
          echo "assets.sh: $sortie: a path with ' or \\ is refused" >&2
          ecarts=$((ecarts + 1))
          continue
        fi
        # --python-exit-code 1: without it, a failed export exits with 0.
        resultat=0
        blender --background "$s" --python-exit-code 1 \
          --python-expr "import bpy; bpy.ops.export_scene.gltf(filepath='$sortie', export_format='GLB')" || resultat=$?
        ;;
      aseprite)
        resultat=0
        aseprite --batch "$s" --save-as "$sortie" || resultat=$?
        ;;
    esac
    if ((resultat != 0)) || [[ ! -f $sortie ]]; then
      echo "assets.sh: $outil failed on $s" >&2
      ecarts=$((ecarts + 1))
      continue
    fi
    connus[$s]="$(empreinte "$s")"
  done
done

# The register: one line per source that still exists, sorted.
mkdir -p assets
for chemin in "${!connus[@]}"; do
  [[ -f $chemin ]] && printf '%s  %s\n' "${connus[$chemin]}" "$chemin"
done | sort -k2 >"$registre"
((ecarts == 0)) || exit 1
