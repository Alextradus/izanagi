#!/usr/bin/env bash
# Lists the open flows of the current project, from its branches.
#
#   status.sh
#
# One line per local or remote branch named milestone/*, task/* or fix/*, with the
# state read in that branch's .izanagi/state.env. A slice branch (milestone/x-t1) is
# indented under its milestone, like the fix/y branch of a fix born from that
# milestone. `*` marks the current branch.
# In `group` (the `team` key of .izanagi/config.env), the line of a milestone is followed
# by one line per slice issue of its GitHub milestone (slices.sh list), with the open PR
# of the slice, then `all slices merged: milestone review by <owner>` when they are all
# closed. `solo` calls no `gh`, nor does a milestone whose plan has no `**Issue:**` line.
# A `gh` failure prints `slice issues unavailable (gh)`. A slice branch (name ending in
# `-t<N>`) gets none of these lines, even when its state was restored from the milestone's
# and has no `slice` field.
# Without a flow branch, prints `no open flow`.
#
#   status.sh --cve
#
# Prints only the count of the CVE alerts (decision 211): `CVE alerts: <n> blocking, <m>
# watched`, or `CVE alerts: unreadable (<reason>)`, with code 0 in both cases. It reads
# GitHub through cve.sh; IZANAGI_CVE, when set, names the script to run instead, for the
# tests. The listing of the flows stays without it, so that solo calls no `gh`.
set -euo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if [[ ${1:-} == --cve ]]; then
  err_cve="$(mktemp)"
  trap 'rm -f "$err_cve"' EXIT
  if liste="$(bash "${IZANAGI_CVE:-$(dirname "$0")/cve.sh}" list 2>"$err_cve")"; then
    bloquantes="$(grep -c "^blocking" <<<"$liste" || true)"
    surveillees="$(grep -c "^watched" <<<"$liste" || true)"
    echo "CVE alerts: $bloquantes blocking, $surveillees watched"
  else
    raison="$(sed -n "s/^cve.sh: alerts unreadable: //p" "$err_cve" | tail -1)"
    [[ -n $raison ]] || raison="$(tail -1 "$err_cve")"
    echo "CVE alerts: unreadable (${raison:-cve.sh failed})"
  fi
  exit 0
fi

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

# `team` is solo or group; a missing key reads as solo. Only `group` reads GitHub.
equipe="$(kv_get "$racine/.izanagi/config.env" team 2>/dev/null || true)"

# plan_a_des_issues <reference> <plan path>: succeeds if the plan, read in that reference,
# has a `**Issue:**` line. A milestone opened before the project switched to group has
# none, and gets no slice issue. The `<reference>:<path>` name goes through standard
# input, like the state file below.
plan_a_des_issues() {
  local contenu
  [[ -n $2 ]] || return 1
  contenu="$(printf '%s:%s\n' "$1" "$2" | git -C "$racine" cat-file --batch 2>/dev/null || true)"
  [[ ${contenu%%$'\n'*} == *" blob "* ]] || return 1
  [[ $contenu == *"**Issue:** #"* ]]
}

# issues_tranches <branch> <name> <owner>: prints, with a sort key that puts them right
# under the milestone line, one line per slice issue of the milestone, then the line
# that says the milestone review is the owner's when all of them are closed.
# Sort keys: the byte 013 octal sorts after the tab of the milestone line and before the
# space of its fixes, so the issues come right under the milestone.
issues_tranches() {
  local branche=$1 nom=$2 proprio=$3 liste prs n numero etat login titre pr tete clos=1 total=0
  if ! liste="$(bash "$(dirname "$0")/slices.sh" list "$nom" 2>/dev/null </dev/null)"; then
    printf '%s\t%s\n' "$branche"$'\013' "    slice issues unavailable (gh)"
    return 0
  fi
  prs="$(gh pr list --base "$branche" --state open --json number,headRefName \
    --jq '.[] | "\(.headRefName)\t\(.number)"' 2>/dev/null </dev/null || true)"
  while IFS=$'\t' read -r n numero etat login titre; do
    [[ -n $n ]] || continue
    total=$((total + 1))
    [[ $etat == closed ]] || clos=0
    pr=""
    while IFS=$'\t' read -r tete num; do
      if [[ $tete == "$branche-t$n" ]]; then pr=", PR #$num"; fi
    done <<<"$prs"
    printf '%s\t%s\n' "$branche"$'\013'"$(printf '%06d' "$n")" "    $numero $etat $login$pr  $titre"
  done <<<"$liste"
  if [[ $total -gt 0 && $clos -eq 1 ]]; then
    printf '%s\t%s\n' "$branche"$'\014' "    all slices merged: milestone review by ${proprio:-?}"
  fi
}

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
  if [[ $equipe == group && $nom == milestone/* && ! $nom =~ $re_tranche ]] &&
    [[ $(kv_get "$tmp" flow || true) == milestone ]] && ! kv_get "$tmp" slice >/dev/null &&
    ! kv_get "$tmp" fix >/dev/null &&
    plan_a_des_issues "${refs[$nom]}" "$(kv_get "$tmp" plan || true)"; then
    issues_tranches "$nom" "$(kv_get "$tmp" name || true)" "$(kv_get "$tmp" owner || true)"
  fi
done < <(printf '%s\n' "${!refs[@]}") | LC_ALL=C sort | cut -f2-
