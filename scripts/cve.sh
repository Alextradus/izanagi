#!/usr/bin/env bash
# Sorts the open Dependabot alerts of the project's repository into blocking and watched
# ones, and publishes an alert (decisions 206 to 209). The flows milestone, task, fix and
# status call it; it never changes an alert.
#
#   cve.sh list               one line per blocking or watched alert, blocking first, then
#                             by score:
#                             <blocking|watched>\t<number>\t<id>\t<score>\t<epss>\t<package>\t<manifest>\t<why>
#   cve.sh check              code 0 without a blocking alert; code 1 and the list lines of
#                             the blocking alerts; code 3 and
#                             `cve.sh: alerts unreadable: <reason>` when the alerts cannot be read
#   cve.sh publish <number>   draft advisory (public repository) or issue labelled
#                             `security` (private), once per alert (an open one with the same
#                             title counts); prints its GHSA id or
#                             issue number, or `cve.sh: already published: <id or number>`
#
# The score of an alert is its CVSS v4 base score when GitHub gives one, its CVSS v3 score
# otherwise. With `cve_score` and `cve_epss` of .izanagi/config.env (8.0 and 0.10 when
# missing), an alert is:
# - blocking when its score is at least cve_score and its exploitation is known; <why> is
#   the first that applies: `maturity` (vector with E:A in v4, E:H or E:F in v3), `kev`
#   (CVE in the CISA catalogue of known exploited vulnerabilities), `epss` (EPSS at least
#   cve_epss);
# - watched when its score is at least cve_score, its vector carries AV:N and PR:N, and
#   no exploitation is known; <why> is `remote`;
# - left out otherwise.
#
# The KEV catalogue lives in .izanagi/cache/kev.json, downloaded again when older than a
# day, and only when an alert above the score has no exploit maturity in its vector. A
# download that does not hold `"vulnerabilities"` is dropped. CVE_KEV_FILE, when set, names the file to read instead, for the tests. A failed
# download with no copy prints `cve.sh: KEV catalogue unavailable, decided without it` on
# the error output, and the run goes on.
#
# Codes: 0 success, 1 a blocking alert (check) or a gh call failed (publish), 2 call
# refused, 3 alerts unreadable.
#
# Facts, read on 2026-12-04:
# - https://docs.github.com/en/rest/dependabot/alerts
#   `GET repos/{owner}/{repo}/dependabot/alerts` takes `state=open` and `per_page` (100 at
#   most) and pages with the Link header, which `gh api --paginate` follows. An alert
#   carries `number`, `state`, `security_advisory.cve_id` (or null), `.ghsa_id`,
#   `.cvss_severities.cvss_v4` and `.cvss_v3` (`score`, `vector_string`), `.epss`
#   (`percentage`, `percentile`), `dependency.package.name`, `dependency.manifest_path`.
#   The token needs the `security_events` scope (`public_repo` for a public repository).
# - On a repository with the alerts disabled the endpoint answers 403 "Dependabot alerts
#   are disabled for this repository." (read on github.com).
# - `GET /advisories` on github.com gives `cvss_v4.score` 0 with a null vector when there
#   is no v4 score, and `epss.percentage` as a probability (0.99999 for CVE-2021-44228)
#   although the documentation says 0 to 100. A value above 1 is read as a percentage. A
#   percentage of 1 or less would then read as a probability and block: the safe side.
# - CISA: https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json,
#   each entry of `vulnerabilities` with its `cveID`.
set -euo pipefail

plugin="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=lib.sh
. "$plugin/scripts/lib.sh"
pub_nom=cve.sh

KEV_URL="https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json"

# The fields of an alert, one tab-separated line each. Empty values become `-`: read
# splits on tabs and would merge two tabs.
ALERTS_JQ='.[] | .security_advisory as $a | [(.state // "-"), (.number // 0), ($a.cve_id // $a.ghsa_id // "-"), ($a.cvss_severities.cvss_v4.score // 0), ($a.cvss_severities.cvss_v4.vector_string // "-"), ($a.cvss_severities.cvss_v3.score // $a.cvss.score // 0), ($a.cvss_severities.cvss_v3.vector_string // $a.cvss.vector_string // "-"), ($a.epss | if type == "array" then .[0] else . end | .percentage? // 0), (.dependency.package.name // "-"), (.dependency.manifest_path // "-")] | @tsv'

refuse() {
  echo "cve.sh: $*" >&2
  exit 2
}

racine="$(git rev-parse --show-toplevel 2>/dev/null)" || refuse "not a git repository"
config="$racine/.izanagi/config.env"

# number_ok <text>: a decimal number written with a dot.
number_ok() {
  [[ $1 =~ ^[0-9]+(\.[0-9]+)?$ ]]
}

# at_least <a> <b>: returns 0 when a >= b. Decimals go through awk.
at_least() {
  LC_ALL=C awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 >= b + 0) }'
}

seuil_score="$(kv_get "$config" cve_score || true)"
seuil_epss="$(kv_get "$config" cve_epss || true)"
seuil_score=${seuil_score:-8.0}
seuil_epss=${seuil_epss:-0.10}
number_ok "$seuil_score" || refuse "cve_score is not a number: $seuil_score"
number_ok "$seuil_epss" || refuse "cve_epss is not a number: $seuil_epss"

# kev_file: prints the path of the KEV catalogue, downloaded when the copy is older than
# a day, or nothing when there is none.
kev_file() {
  if [[ -n ${CVE_KEV_FILE:-} ]]; then
    [[ -f $CVE_KEV_FILE ]] && echo "$CVE_KEV_FILE"
    return 0
  fi
  local cache kev tmp
  if [[ -d $racine/.izanagi ]]; then
    cache="$racine/.izanagi/cache"
  else
    cache="$(git rev-parse --absolute-git-dir)/izanagi-cache"
  fi
  kev="$cache/kev.json"
  if [[ ! -f $kev || -z $(find "$kev" -mmin -1440 2>/dev/null) ]]; then
    mkdir -p "$cache"
    tmp="$(mktemp "$cache/kev.XXXXXX")"
    # A page that is not the catalogue (a proxy, a captive portal) must not replace a good
    # copy for a day.
    if curl -fsSL "$KEV_URL" -o "$tmp" 2>/dev/null && grep -q '"vulnerabilities"' "$tmp"; then
      mv "$tmp" "$kev"
    else
      rm -f "$tmp"
    fi
  fi
  [[ -f $kev ]] && echo "$kev"
  return 0
}

# alerts_raw: the fields of the open alerts (ALERTS_JQ). Exits with 3 and the reason when
# they cannot be read.
alerts_raw() {
  local erreur sortie raison
  erreur="$(mktemp)"
  if ! sortie="$(gh api 'repos/{owner}/{repo}/dependabot/alerts?state=open&per_page=100' \
    --paginate --jq "$ALERTS_JQ" 2>"$erreur")"; then
    if grep -qi 'disabled' "$erreur"; then
      raison="Dependabot alerts are disabled for this repository"
    elif grep -qE 'HTTP (401|403|404)' "$erreur"; then
      raison="no access to the alerts (the token needs the security_events scope)"
    else
      raison="gh failed: $(tr -d '\r' <"$erreur" | grep -v '^[[:space:]]*$' | tail -1)"
    fi
    rm -f "$erreur"
    echo "cve.sh: alerts unreadable: $raison" >&2
    exit 3
  fi
  rm -f "$erreur"
  [[ -z $sortie ]] || printf '%s\n' "$sortie"
}

# classify: reads the alerts_raw lines, prints the list lines, sorted.
classify() {
  local kev="" kev_lu=0 maturite etat numero id s4 v4 s3 v3 epss paquet manifeste score vecteur statut pourquoi
  while IFS=$'\t' read -r etat numero id s4 v4 s3 v3 epss paquet manifeste; do
    [[ $etat == open ]] || continue
    if number_ok "$s4" && at_least "$s4" 0.1; then
      score=$s4 vecteur=$v4
    else
      score=$s3 vecteur=$v3
    fi
    number_ok "$score" || continue
    at_least "$score" "$seuil_score" || continue
    # An EPSS above 1 is a percentage.
    if number_ok "$epss" && ! at_least 1 "$epss"; then
      epss="$(LC_ALL=C awk -v e="$epss" 'BEGIN { printf "%.5f", e / 100 }')"
    fi
    number_ok "$epss" || epss=0
    statut="" pourquoi=""
    maturite=0
    [[ /$vecteur/ == */E:A/* || /$vecteur/ == */E:H/* || /$vecteur/ == */E:F/* ]] && maturite=1
    # The catalogue is read, and downloaded, only when an alert needs it.
    if [[ $maturite -eq 0 && $id == CVE-* && $kev_lu -eq 0 ]]; then
      kev="$(kev_file)"
      kev_lu=1
      [[ -n $kev ]] || echo "cve.sh: KEV catalogue unavailable, decided without it" >&2
    fi
    if [[ $maturite -eq 1 ]]; then
      statut=blocking pourquoi=maturity
    elif [[ -n $kev && $id == CVE-* ]] && grep -qE "\"cveID\"[[:space:]]*:[[:space:]]*\"$id\"" "$kev"; then
      statut=blocking pourquoi=kev
    elif at_least "$epss" "$seuil_epss"; then
      statut=blocking pourquoi=epss
    elif [[ /$vecteur/ == */AV:N/* && /$vecteur/ == */PR:N/* ]]; then
      statut=watched pourquoi=remote
    fi
    [[ -n $statut ]] || continue
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$statut" "$numero" "$id" "$score" "$epss" \
      "$paquet" "$manifeste" "$pourquoi"
  done | LC_ALL=C sort -t $'\t' -k1,1 -k4,4gr -k2,2n
}

cmd_list() {
  [[ $# -eq 0 ]] || refuse "usage: cve.sh list"
  local brut
  brut="$(alerts_raw)" || exit $?
  [[ -z $brut ]] || classify <<<"$brut"
}

cmd_check() {
  [[ $# -eq 0 ]] || refuse "usage: cve.sh check"
  local liste bloquantes
  liste="$(cmd_list)" || exit $?
  bloquantes="$(grep '^blocking' <<<"$liste" || true)"
  [[ -z $bloquantes ]] && exit 0
  printf '%s\n' "$bloquantes"
  exit 1
}

# severity_of <score>: the severity GitHub gives a CVSS score.
severity_of() {
  if at_least "$1" 9; then echo critical
  elif at_least "$1" 7; then echo high
  elif at_least "$1" 4; then echo medium
  else echo low
  fi
}

cmd_publish() {
  [[ $# -eq 1 && $1 =~ ^[0-9]+$ ]] || refuse "usage: cve.sh publish <alert number>"
  local liste ligne statut numero id score epss paquet manifeste pourquoi titre visibilite \
    existant etat ghsa resume num titre_i etiquettes
  liste="$(cmd_list)" || exit $?
  ligne="$(awk -F '\t' -v n="$1" '$2 == n' <<<"$liste")"
  [[ -n $ligne ]] || refuse "alert $1 is neither blocking nor watched"
  IFS=$'\t' read -r statut numero id score epss paquet manifeste pourquoi <<<"$ligne"
  titre="CVE $id: $paquet $manifeste"
  visibilite="$(repo_visibility)"
  corps="$(mktemp)"
  trap 'rm -f "$corps"' EXIT
  {
    printf 'Dependabot alert %s: %s in `%s`, declared in `%s`.\n\n' "$numero" "$id" "$paquet" "$manifeste"
    printf -- '- Status: %s (%s)\n- Score: %s\n- EPSS: %s\n\n' "$statut" "$pourquoi" "$score" "$epss"
    printf 'Fix: update the dependency to a patched version, or dismiss the alert on GitHub with a reason and a comment.\n'
  } >"$corps"
  if [[ $visibilite == public ]]; then
    existant="$(pub_gh "api security-advisories" api 'repos/{owner}/{repo}/security-advisories?per_page=100' \
      --paginate --jq '.[] | [.ghsa_id, .state, .summary] | @tsv')"
    while IFS=$'\t' read -r ghsa etat resume; do
      [[ -n $ghsa && $etat != closed && $resume == "$titre" ]] || continue
      echo "cve.sh: already published: $ghsa"
      return 0
    done <<<"$existant"
    publish_advisory "$titre" "$corps" "$(severity_of "$score")"
  else
    existant="$(pub_gh "issue list" issue list --state open --search "\"CVE $id:\" in:title" \
      --json number,title --jq '.[] | [.number, .title] | @tsv')"
    while IFS=$'\t' read -r num titre_i; do
      [[ -n $num && $titre_i == "$titre" ]] || continue
      echo "cve.sh: already published: $num"
      return 0
    done <<<"$existant"
    etiquettes=security
    [[ $statut == blocking ]] && etiquettes=security,blocking
    publish_issue "$titre" "$corps" "$etiquettes"
  fi
}

commande="${1:-}"
[[ $# -gt 0 ]] && shift
case "$commande" in
  list) cmd_list "$@" ;;
  check) cmd_check "$@" ;;
  publish) cmd_publish "$@" ;;
  *) refuse "usage: cve.sh list|check|publish …" ;;
esac
