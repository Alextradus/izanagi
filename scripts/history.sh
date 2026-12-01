#!/usr/bin/env bash
# Summarises a flow's git history for the retrospective: what the journal does not say.
#
#   history.sh <branch> [<base>]
#
# Counts the commits of <branch> missing from <base>, merge commits excluded, by the
# type of their title (`feat`, `fix`, `docs`…). Izanagi's tracking commits
# (`chore(izanagi): …`, journal and state) have their own line. <base> defaults to
# the `branch` key of .izanagi/config.env, taken locally or, failing that, on `origin`.
#
# Output:
#   commits: <n>
#   <type>: <k> (<p>%)      one line per type, from the most to the least frequent
#
# A title that does not follow `type(scope): …` counts under `other`. Codes: 0 success,
# 2 call refused, outside an Izanagi project, or branch not found.
set -euo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

refuse() {
  echo "$*" >&2
  exit 2
}

[[ $# -eq 1 || $# -eq 2 ]] || refuse "usage: history.sh <branch> [<base>]"
racine="$(izanagi_root)" || refuse "history.sh: not an Izanagi project"
branche=$1
base=${2:-$(kv_get "$racine/.izanagi/config.env" branch || echo main)}

# ref <name>: the local branch, otherwise its copy on origin.
ref() {
  if git -C "$racine" rev-parse -q --verify "$1^{commit}" >/dev/null; then
    echo "$1"
  elif git -C "$racine" rev-parse -q --verify "origin/$1^{commit}" >/dev/null; then
    echo "origin/$1"
  else
    refuse "history.sh: branch not found: $1"
  fi
}
b="$(ref "$branche")"
p="$(ref "$base")"

git -C "$racine" log --no-merges --format=%s "$p..$b" | awk '
  {
    t = "other"
    if (match($0, /^[a-z]+(\([^)]*\))?!?:/)) {
      t = substr($0, 1, RLENGTH)
      sub(/!?:$/, "", t)
      # The scope only counts for the Izanagi tracking commits.
      if (t != "chore(izanagi)") sub(/\(.*$/, "", t)
    }
    n[t]++
    total++
  }
  END {
    print "commits: " total + 0
    for (t in n) printf "%d\t%s: %d (%d%%)\n", n[t], t, n[t], int(n[t] * 100 / total + 0.5)
  }
' | {
  IFS= read -r premiere
  echo "$premiere"
  sort -t$'\t' -k1,1nr -k2,2 | cut -f2-
}
