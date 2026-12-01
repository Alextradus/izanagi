#!/usr/bin/env bash
# Waits for the end of a PR's checks before the flow proposes to merge it.
#
#   wait-ci.sh <pr> [--timeout <minutes>]
#
# Right after a push, GitHub has not yet registered the new commit's checks, and
# `gh pr checks` answers "no checks reported". The script therefore waits for them to
# appear, then for none to be running, and reads the list one last time: a workflow
# registered later does not go unnoticed.
#
# Prints one line `<result>  <check>` per check, then the verdict. Codes:
#   0  every check passes (or is skipped)
#   1  at least one check fails or is cancelled
#   2  call refused, or `gh` in error
#   3  no check appears: the repository has no CI, or it did not start
#   4  timeout reached, checks are still running
#
# `--timeout` (`--delai` before 0.10) bounds the whole wait, 30 minutes by default.
# IZANAGI_CI_PAUSE (seconds between two reads, 15 by default) and
# IZANAGI_CI_APPARITION (seconds left to the checks to appear, 180 by default) are for tests.
set -euo pipefail

refuse() {
  echo "$*" >&2
  exit 2
}

[[ $# -eq 1 || ($# -eq 3 && ($2 == --timeout || $2 == --delai)) ]] || refuse "usage: wait-ci.sh <pr> [--timeout <minutes>]"
pr=$1
delai_min=${3:-30}
[[ $delai_min =~ ^[0-9]+$ ]] || refuse "wait-ci.sh: invalid timeout: $delai_min"
pause=${IZANAGI_CI_PAUSE:-15}
apparition=${IZANAGI_CI_APPARITION:-180}
delai=$((delai_min * 60))

# lire: fills $checks (lines `<bucket>\t<name>`). Returns 0 with checks, 1 without
# any check; exits with 2 on another gh error.
checks=""
lire() {
  local sortie code=0
  sortie="$(gh pr checks "$pr" --json bucket,name --jq '.[] | "\(.bucket)\t\(.name)"' 2>&1)" || code=$?
  # gh returns 1 when a check fails and 8 when a check is running: the list stays valid.
  checks="$(grep -E $'^(pass|fail|pending|skipping|cancel)\t' <<<"$sortie" || true)"
  [[ -n $checks ]] && return 0
  if [[ $code -eq 0 || $sortie == *"no checks reported"* ]]; then
    return 1
  fi
  echo "wait-ci.sh: gh pr checks failed ($code): $sortie" >&2
  exit 2
}

afficher() {
  local bucket nom
  while IFS=$'\t' read -r bucket nom; do
    printf '%-8s  %s\n' "$bucket" "$nom"
  done <<<"$checks"
}

en_cours() { grep -q $'^pending\t' <<<"$checks"; }
en_echec() { grep -qE $'^(fail|cancel)\t' <<<"$checks"; }

debut=$SECONDS
# 1. The pushed commit's checks appear.
until lire; do
  if ((SECONDS - debut >= apparition)); then
    echo "ci: no check after $apparition s on PR $pr"
    exit 3
  fi
  sleep "$pause"
done

# 2. No check running any more, then a re-read that confirms the list.
confirme=0
while :; do
  if en_echec; then
    afficher
    echo "ci: red"
    exit 1
  fi
  if [[ -z $checks ]] || en_cours; then
    confirme=0
  elif ((confirme)); then
    afficher
    echo "ci: green"
    exit 0
  else
    confirme=1
  fi
  if ((SECONDS - debut >= delai)); then
    afficher
    echo "ci: timeout of $delai_min min reached, checks still running"
    exit 4
  fi
  sleep "$pause"
  lire || true
done
