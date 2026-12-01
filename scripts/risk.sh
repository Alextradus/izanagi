#!/usr/bin/env bash
# Prints the risk level retained for the diff between a base and HEAD.
#
#   risk.sh <base> [low|normal|high]     declared level, normal by default
#
# The retained level is the declared level, unless the diff touches a sensitive path:
# it is then `high`. The sensitive paths are the `sensitive_paths` key of
# .izanagi/config.env, a list of patterns separated by commas. A pattern is matched
# against the whole path, and `*` also covers `/`.
#
# Standard output: the retained level. Error output: one line per sensitive file.
# Codes: 0 success, 2 call refused.
set -euo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

refuse() {
  echo "$*" >&2
  exit 2
}

[[ $# -ge 1 && $# -le 2 ]] || refuse "usage: risk.sh <base> [low|normal|high]"
point=$1
niveau="${2:-normal}"
[[ $niveau == low || $niveau == normal || $niveau == high ]] || refuse "risk.sh: level refused: $niveau"

racine="$(izanagi_root)" || refuse "risk.sh: not an Izanagi project"
git -C "$racine" rev-parse --verify --quiet "$point^{commit}" >/dev/null ||
  refuse "risk.sh: base not found: $point"

# Splits the key at the commas and removes the spaces around each pattern.
motifs=()
valeur="$(kv_get "$racine/.izanagi/config.env" sensitive_paths || true)"
while [[ -n $valeur ]]; do
  motif="${valeur%%,*}"
  if [[ $valeur == *,* ]]; then valeur="${valeur#*,}"; else valeur=""; fi
  motif="${motif#"${motif%%[![:space:]]*}"}"
  motif="${motif%"${motif##*[![:space:]]}"}"
  if [[ -n $motif ]]; then motifs+=("$motif"); fi
done

git -C "$racine" merge-base "$point" HEAD >/dev/null 2>&1 ||
  refuse "risk.sh: no common ancestor between $point and HEAD"
# The diff goes into a file: a git failure must stop the script, and a process
# substitution would hide it. `--no-renames` lists the old path of a moved file, so
# that a file moved out of a sensitive folder still counts.
liste="$(mktemp)" || refuse "risk.sh: cannot create a temporary file"
trap 'rm -f "$liste"' EXIT
# git's error stays on the error output: it says why the diff fails.
git -C "$racine" diff --name-only -z --no-renames "$point...HEAD" >"$liste" ||
  refuse "risk.sh: git diff failed between $point and HEAD"

if [[ ${#motifs[@]} -gt 0 ]]; then
  while IFS= read -r -d '' chemin; do
    for motif in "${motifs[@]}"; do
      # No quotes around $motif: it is read as a pattern, not as text.
      # shellcheck disable=SC2053
      if [[ $chemin == $motif ]]; then
        echo "risk.sh: sensitive path: $chemin" >&2
        niveau=high
        break
      fi
    done
  done <"$liste"
fi

echo "$niveau"
