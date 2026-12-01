#!/usr/bin/env bash
# Lists the open flows of the current project, from its branches.
#
#   status.sh
#
# One line per local or remote branch named milestone/*, task/* or fix/*, with the
# state read in that branch's .izanagi/state.env. A slice branch (milestone/x-t1) is
# indented under its milestone, like the fix/y branch of a fix born from that
# milestone. `*` marks the current branch.
# Without a flow branch, prints `no open flow`.
set -euo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

racine="$(izanagi_root)" || {
  echo "status.sh: not an Izanagi project" >&2
  exit 2
}
courante="$(git -C "$racine" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

# Branch to the reference to read. A local branch wins over its remote copy.
declare -A refs=()
while IFS= read -r ref; do
  case "$ref" in
    refs/heads/*) nom="${ref#refs/heads/}" ;;
    refs/remotes/*/*)
      nom="${ref#refs/remotes/}"
      nom="${nom#*/}"
      ;;
    *) continue ;;
  esac
  [[ $nom == milestone/* || $nom == task/* || $nom == fix/* ]] || continue
  if [[ $ref == refs/heads/* || -z ${refs[$nom]:-} ]]; then refs[$nom]="$ref"; fi
done < <(git -C "$racine" for-each-ref --format='%(refname)' refs/heads refs/remotes)

if [[ ${#refs[@]} -eq 0 ]]; then
  echo "no open flow"
  exit 0
fi

re_tranche='^(milestone/.+)-t[0-9]+$'
while IFS= read -r nom; do
  marque="  "
  [[ $nom == "$courante" ]] && marque="* "
  retrait=""
  # Sort key: the branch name, except for a milestone fix, put right under its
  # milestone.
  tri="$nom"
  if [[ $nom =~ $re_tranche && -n ${refs[${BASH_REMATCH[1]}]:-} ]]; then retrait="  "; fi
  # The `<reference>:<path>` name goes through standard input: as an argument, Git
  # Bash on Windows takes it for a list of paths and rewrites it.
  contenu="$(printf '%s:.izanagi/state.env\n' "${refs[$nom]}" | git -C "$racine" cat-file --batch 2>/dev/null || true)"
  : >"$tmp"
  if [[ ${contenu%%$'\n'*} == *" blob "* ]]; then printf '%s\n' "${contenu#*$'\n'}" >"$tmp"; fi
  if [[ $nom == fix/* ]] && [[ $(kv_get "$tmp" flow || true) == milestone ]] && correctif="$(kv_get "$tmp" fix)"; then
    # A fix born from a milestone keeps the milestone's state: only the `fix` key says so.
    ligne="fix \"$correctif\""
    if maj="$(kv_get "$tmp" updated)"; then ligne+="  (${maj%%T*})"; fi
    parent="milestone/$(kv_get "$tmp" name || true)"
    if [[ -n ${refs[$parent]:-} ]]; then
      retrait="  "
      tri="$parent $nom"
    fi
  elif flux="$(kv_get "$tmp" flow)"; then
    ligne="$flux \"$(kv_get "$tmp" name || true)\", phase $(kv_get "$tmp" phase || true)"
    if tranche="$(kv_get "$tmp" slice)"; then ligne+=", slice $tranche"; fi
    if tour="$(kv_get "$tmp" round)"; then ligne+=", round $tour"; fi
    if risque="$(kv_get "$tmp" risk)"; then ligne+=", risk $risque"; fi
    if maj="$(kv_get "$tmp" updated)"; then ligne+="  (${maj%%T*})"; fi
  else
    ligne="no state"
  fi
  printf '%s\t%s\n' "$tri" "$marque$retrait$nom  $ligne"
done < <(printf '%s\n' "${!refs[@]}") | LC_ALL=C sort | cut -f2-
