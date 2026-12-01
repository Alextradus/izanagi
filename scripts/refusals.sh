#!/usr/bin/env bash
# Lists or clears the lines of .izanagi/refusals.log for a branch. The hooks write a
# line `<date>|<branch>|<hook>|<pattern>` there per refusal, warning or request; the
# retrospective and the closing of `task` and `fix` read them.
#
#   refusals.sh <branch>            prints this branch's lines
#   refusals.sh <branch> --clear    removes them from the file (`--vider` before 0.10)
#
# Without refusals.log, prints nothing. Codes: 0 success, 2 call refused or outside
# an Izanagi project.
set -euo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

refuse() {
  echo "$*" >&2
  exit 2
}

[[ $# -eq 1 || ($# -eq 2 && ($2 == --clear || $2 == --vider)) ]] || refuse "usage: refusals.sh <branch> [--clear]"
# The hook writes a `|` of the branch name as a space: same conversion here.
branche="${1//|/ }"
racine="$(izanagi_root)" || refuse "refusals.sh: not an Izanagi project"
journal="$racine/.izanagi/refusals.log"
[[ -f $journal ]] || exit 0

if [[ ${2:-} == --clear || ${2:-} == --vider ]]; then
  tmp="$(mktemp "$racine/.izanagi/refus.XXXXXX")"
  awk -F'|' -v b="$branche" '$2 != b' "$journal" >"$tmp"
  mv "$tmp" "$journal"
else
  awk -F'|' -v b="$branche" '$2 == b' "$journal"
fi
