#!/usr/bin/env bash
# Tests scripts/cve.sh: the sorting of the Dependabot alerts, check and publish.
# A fake gh on the PATH answers the lines `gh api --jq` would print for the alerts, and
# logs its calls; a fake curl serves or refuses the KEV catalogue.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
cve="$racine/scripts/cve.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echoue() { echo "FAILED: $*" >&2; exit 1; }

[[ -f $cve ]] || echoue "scripts/cve.sh missing"

# lancer <arguments…>: fills $sortie, $erreur and $code.
lancer() {
  code=0
  sortie="$(bash "$cve" "$@" 2>"$tmp/err")" || code=$?
  erreur="$(cat "$tmp/err")"
}

# --- Fake gh and curl ---
# FAUX_ALERTES: file of alert lines (the fields of ALERTS_JQ, tab-separated).
# FAUX_ALERTES_ERR: when set, the alerts call fails with this message.
# FAUX_VIS: PUBLIC or PRIVATE. $tmp/advisories, $tmp/issues, $tmp/labels: the state.
mkdir -p "$tmp/bin"
cat >"$tmp/bin/gh" <<'FIN'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAUX_DIR/gh.log"
case "$*" in
  'api repos/{owner}/{repo}/dependabot/alerts?state=open&per_page=100 --paginate --jq '*)
    if [[ -n ${FAUX_ALERTES_ERR:-} ]]; then
      printf 'gh: %s\n' "$FAUX_ALERTES_ERR" >&2
      exit 1
    fi
    cat "$FAUX_ALERTES"
    ;;
  'repo view --json visibility --jq .visibility') echo "$FAUX_VIS" ;;
  'repo view --json name --jq .name') echo essai ;;
  'api repos/{owner}/{repo}/security-advisories?per_page=100 --paginate --jq '*)
    cat "$FAUX_DIR/advisories" 2>/dev/null || true
    ;;
  'api --method POST repos/{owner}/{repo}/security-advisories --input '*)
    n=$(($(wc -l <"$FAUX_DIR/advisories" 2>/dev/null || echo 0) + 1))
    cp "$6" "$FAUX_DIR/advisory$n.json"
    resume="$(sed -n 's/.*"summary":"\([^"]*\)".*/\1/p' "$6")"
    printf 'GHSA-0000-0000-000%s\tdraft\t%s\n' "$n" "$resume" >>"$FAUX_DIR/advisories"
    echo "GHSA-0000-0000-000$n"
    ;;
  'label list --search '*) cat "$FAUX_DIR/labels" 2>/dev/null || true ;;
  'label create '*) echo "$3" >>"$FAUX_DIR/labels" ;;
  'issue list '*) cat "$FAUX_DIR/issues" 2>/dev/null || true ;;
  'issue create '*)
    titre=""
    while [[ $# -gt 0 ]]; do
      [[ $1 == --title ]] && titre=$2
      [[ $1 == --body-file ]] && cp "$2" "$FAUX_DIR/issue-body"
      shift
    done
    n=$(($(wc -l <"$FAUX_DIR/issues" 2>/dev/null || echo 0) + 41))
    printf '%s\t%s\n' "$n" "$titre" >>"$FAUX_DIR/issues"
    echo "https://github.com/acme/essai/issues/$n"
    ;;
  *)
    echo "fake gh: unexpected call: $*" >&2
    exit 1
    ;;
esac
FIN
cat >"$tmp/bin/curl" <<'FIN'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAUX_DIR/curl.log"
[[ ${FAUX_CURL:-ok} == ok ]] || exit 22
while [[ $# -gt 0 ]]; do
  [[ $1 == -o ]] && cp "$FAUX_DIR/kev-source.json" "$2"
  shift
done
FIN
chmod +x "$tmp/bin/gh" "$tmp/bin/curl"
export PATH="$tmp/bin:$PATH" FAUX_DIR="$tmp" FAUX_VIS=PRIVATE

cat >"$tmp/kev-source.json" <<'FIN'
{
  "catalogVersion": "2026.12.04",
  "count": 1,
  "vulnerabilities": [
    {
      "cveID": "CVE-2026-0005",
      "vendorProject": "Essai"
    }
  ]
}
FIN
# A KEV file without the CVEs of the tests, for the cases that do not test it.
printf '{"vulnerabilities": []}\n' >"$tmp/kev-vide.json"
export CVE_KEV_FILE="$tmp/kev-vide.json"

projet="$tmp/p"
mkdir -p "$projet/.izanagi"
cd "$projet"
git init -q -b main
printf 'izanagi_version=0.12.0\n' >.izanagi/config.env

# alertes <line>…: writes the fixture the fake gh answers. A line holds the fields
# state, number, id, v4 score, v4 vector, v3 score, v3 vector, epss, package, manifest
# separated by spaces (none of them holds one).
alertes() {
  local l
  : >"$tmp/alertes"
  for l in "$@"; do tr ' ' '\t' <<<"$l" >>"$tmp/alertes"; done
  export FAUX_ALERTES="$tmp/alertes"
}

V3_EH='CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H/E:H'
V3_EF='CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H/E:F'
V3_NET='CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H'
V3_LOCAL='CVSS:3.1/AV:L/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H'
V3_PRIV='CVSS:3.1/AV:N/AC:L/PR:L/UI:N/S:U/C:H/I:H/A:H'
V4_NET='CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N'
V4_EA='CVSS:4.0/AV:L/AC:L/AT:N/PR:L/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N/E:A'

# ============ The three alerts of "To try" ============
alertes "open 1 CVE-2026-0001 0 - 9.1 $V3_EH 0.02 lodash package-lock.json" \
  "open 2 CVE-2026-0002 8.4 $V4_NET 0 - 0.01 serde Cargo.lock" \
  "open 3 CVE-2026-0003 0 - 6.0 $V3_NET 0.5 tar Cargo.lock"
lancer list
[[ $code -eq 0 ]] || echoue "list: code $code: $erreur"
attendu=$'blocking\t1\tCVE-2026-0001\t9.1\t0.02\tlodash\tpackage-lock.json\tmaturity\nwatched\t2\tCVE-2026-0002\t8.4\t0.01\tserde\tCargo.lock\tremote'
[[ $sortie == "$attendu" ]] || echoue "list: $sortie"
lancer check
[[ $code -eq 1 ]] || echoue "check with a blocking alert: code $code"
[[ $sortie == $'blocking\t1\tCVE-2026-0001\t9.1\t0.02\tlodash\tpackage-lock.json\tmaturity' ]] || echoue "check: $sortie"

# ============ Exploitation ============
# v4 with E:A, at the threshold: blocking. The v4 score wins over the v3 one.
alertes "open 4 CVE-2026-0004 8.0 $V4_EA 5.0 $V3_LOCAL 0 openssl Cargo.lock"
lancer list
[[ $sortie == $'blocking\t4\tCVE-2026-0004\t8.0\t0\topenssl\tCargo.lock\tmaturity' ]] || echoue "v4 E:A: $sortie"
# v3.1 with E:F, local: blocking.
alertes "open 6 CVE-2026-0006 0 - 8.8 $V3_EF 0 zlib Cargo.lock"
lancer list
[[ $(cut -f1,8 <<<"$sortie") == $'blocking\tmaturity' ]] || echoue "v3 E:F: $sortie"
# EPSS 0.12 at 9 blocks; 0.08 at 9, local, is left out; 0.08 at 9, remote, is watched.
alertes "open 7 CVE-2026-0007 0 - 9.0 $V3_LOCAL 0.12 a Cargo.lock" \
  "open 8 CVE-2026-0008 0 - 9.0 $V3_LOCAL 0.08 b Cargo.lock" \
  "open 9 CVE-2026-0009 0 - 9.0 $V3_NET 0.08 c Cargo.lock"
lancer list
[[ $(cut -f1,2,8 <<<"$sortie") == $'blocking\t7\tepss\nwatched\t9\tremote' ]] || echoue "epss: $sortie"
# An EPSS above 1 is a percentage: 12 is 0.12.
alertes "open 10 CVE-2026-0010 0 - 9.0 $V3_LOCAL 12 d Cargo.lock"
lancer list
[[ $(cut -f1,5,8 <<<"$sortie") == $'blocking\t0.12000\tepss' ]] || echoue "epss as a percentage: $sortie"
# Remote but with a privilege: left out.
alertes "open 11 CVE-2026-0011 0 - 9.0 $V3_PRIV 0 e Cargo.lock"
lancer list
[[ -z $sortie ]] || echoue "PR:L is not watched: $sortie"
# A dismissed alert does not show, a GHSA id stands for a missing CVE.
alertes "dismissed 12 CVE-2026-0012 0 - 9.8 $V3_EH 0.9 f Cargo.lock" \
  "open 13 GHSA-aaaa-bbbb-cccc 0 - 9.8 $V3_EH 0 g go.sum"
lancer list
[[ $(cut -f2,3 <<<"$sortie") == $'13\tGHSA-aaaa-bbbb-cccc' ]] || echoue "dismissed or GHSA: $sortie"
# Order: blocking first, then by score.
alertes "open 20 CVE-2026-0020 0 - 8.1 $V3_NET 0 h Cargo.lock" \
  "open 21 CVE-2026-0021 0 - 8.2 $V3_EH 0 i Cargo.lock" \
  "open 22 CVE-2026-0022 0 - 9.9 $V3_NET 0 j Cargo.lock" \
  "open 23 CVE-2026-0023 0 - 9.5 $V3_EH 0 k Cargo.lock"
lancer list
[[ $(cut -f2 <<<"$sortie" | tr '\n' ' ') == '23 21 22 20 ' ]] || echoue "order: $sortie"

# ============ Thresholds ============
alertes "open 30 CVE-2026-0030 0 - 7.6 $V3_NET 0 l Cargo.lock"
lancer list
[[ -z $sortie ]] || echoue "7.6 under the default threshold: $sortie"
printf 'cve_score=7.5\ncve_epss=0.10\n' >>.izanagi/config.env
lancer list
[[ $(cut -f1,2 <<<"$sortie") == $'watched\t30' ]] || echoue "cve_score=7.5: $sortie"
printf 'cve_score=huit\n' >>.izanagi/config.env
lancer list
[[ $code -eq 2 && $erreur == *'cve_score is not a number: huit'* ]] || echoue "cve_score refused: $code $erreur"
printf 'izanagi_version=0.12.0\n' >.izanagi/config.env

# ============ KEV catalogue ============
alertes "open 5 CVE-2026-0005 0 - 8.5 $V3_LOCAL 0 m Cargo.lock"
CVE_KEV_FILE="$tmp/kev-source.json" lancer list
[[ $(cut -f1,8 <<<"$sortie") == $'blocking\tkev' ]] || echoue "kev: $sortie"
# Without CVE_KEV_FILE: download into the cache, once a day.
( unset CVE_KEV_FILE; lancer list; echo "$sortie" >"$tmp/kev1" )
[[ $(cut -f8 "$tmp/kev1") == kev ]] || echoue "downloaded kev: $(cat "$tmp/kev1")"
[[ -f .izanagi/cache/kev.json ]] || echoue "kev.json not in the cache"
[[ $(wc -l <"$tmp/curl.log") -eq 1 ]] || echoue "curl call"
grep -qF 'https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json' "$tmp/curl.log" || echoue "kev address"
( unset CVE_KEV_FILE; FAUX_CURL=fail lancer list; echo "$sortie" >"$tmp/kev2" )
[[ $(wc -l <"$tmp/curl.log") -eq 1 ]] || echoue "fresh copy downloaded again"
[[ $(cut -f8 "$tmp/kev2") == kev ]] || echoue "kev from the cache: $(cat "$tmp/kev2")"
# A copy older than a day is downloaded again.
touch -d '2 days ago' .izanagi/cache/kev.json
( unset CVE_KEV_FILE; lancer list )
[[ $(wc -l <"$tmp/curl.log") -eq 2 ]] || echoue "old copy not downloaded again"
# Download failing and no copy: a warning, the run goes on.
rm -rf .izanagi/cache
( unset CVE_KEV_FILE; FAUX_CURL=fail lancer list; echo "$code|$sortie|$erreur" >"$tmp/kev3" )
[[ $(cat "$tmp/kev3") == '0||cve.sh: KEV catalogue unavailable, decided without it' ]] || echoue "kev unavailable: $(cat "$tmp/kev3")"
# A page that is not the catalogue does not replace a good copy.
( unset CVE_KEV_FILE; lancer list )
printf '<html>proxy</html>\n' >"$tmp/kev-source.json.page"
mv "$tmp/kev-source.json" "$tmp/kev-source.json.bon"
mv "$tmp/kev-source.json.page" "$tmp/kev-source.json"
touch -d '2 days ago' .izanagi/cache/kev.json
( unset CVE_KEV_FILE; lancer list; echo "$sortie" >"$tmp/kev4" )
[[ $(cut -f8 "$tmp/kev4") == kev ]] || echoue "a proxy page replaced the catalogue: $(cat "$tmp/kev4")"
grep -qF 'CVE-2026-0005' .izanagi/cache/kev.json || echoue "kev.json overwritten by a proxy page"
mv "$tmp/kev-source.json.bon" "$tmp/kev-source.json"
# An alert whose vector says exploited needs no catalogue: no download.
rm -rf .izanagi/cache
: >"$tmp/curl.log"
alertes "open 1 CVE-2026-0001 0 - 9.1 $V3_EH 0.02 lodash package-lock.json" \
  "open 3 CVE-2026-0003 0 - 6.0 $V3_NET 0.5 tar Cargo.lock"
( unset CVE_KEV_FILE; FAUX_CURL=fail lancer list; echo "$erreur" >"$tmp/kev5" )
[[ ! -s $tmp/curl.log && -z $(cat "$tmp/kev5") ]] || echoue "catalogue downloaded without need: $(cat "$tmp/curl.log" "$tmp/kev5")"
alertes "open 5 CVE-2026-0005 0 - 8.5 $V3_LOCAL 0 m Cargo.lock"

# ============ Alerts unreadable ============
alertes "open 1 CVE-2026-0001 0 - 9.1 $V3_EH 0.02 lodash package-lock.json"
FAUX_ALERTES_ERR='Dependabot alerts are disabled for this repository. (HTTP 403)' lancer check
[[ $code -eq 3 && $erreur == *'cve.sh: alerts unreadable: Dependabot alerts are disabled for this repository'* ]] ||
  echoue "alerts disabled: $code $erreur"
FAUX_ALERTES_ERR='Resource not accessible by integration (HTTP 403)' lancer check
[[ $code -eq 3 && $erreur == *'alerts unreadable: no access to the alerts'* ]] || echoue "no access: $code $erreur"
FAUX_ALERTES_ERR='connection refused' lancer list
[[ $code -eq 3 && $erreur == *'alerts unreadable: gh failed: gh: connection refused'* ]] || echoue "gh down: $code $erreur"
alertes "open 2 CVE-2026-0002 8.4 $V4_NET 0 - 0.01 serde Cargo.lock"
lancer check
[[ $code -eq 0 && -z $sortie ]] || echoue "check with a watched alert only: $code $sortie"

# ============ publish ============
alertes "open 1 CVE-2026-0001 0 - 9.1 $V3_EH 0.02 lodash package-lock.json" \
  "open 2 CVE-2026-0002 8.4 $V4_NET 0 - 0.01 serde Cargo.lock" \
  "open 3 CVE-2026-0003 0 - 6.0 $V3_NET 0.5 tar Cargo.lock"
: >"$tmp/gh.log"
# Private repository: an issue, labels security and blocking created first.
lancer publish 1
[[ $code -eq 0 && $sortie == 41 ]] || echoue "publish private: $code $sortie $erreur"
grep -qF $'41\tCVE CVE-2026-0001: lodash package-lock.json' "$tmp/issues" || echoue "issue title: $(cat "$tmp/issues")"
grep -qF -- '--label security --label blocking' "$tmp/gh.log" || echoue "issue labels: $(cat "$tmp/gh.log")"
[[ $(cat "$tmp/labels") == $'security\nblocking' ]] || echoue "labels created: $(cat "$tmp/labels")"
grep -qF 'Dependabot alert 1: CVE-2026-0001' "$tmp/issue-body" || echoue "issue body"
lancer publish 1
[[ $code -eq 0 && $sortie == 'cve.sh: already published: 41' ]] || echoue "publish twice: $code $sortie"
[[ $(grep -c '^issue create' "$tmp/gh.log") -eq 1 ]] || echoue "two issue creations"
# A watched alert: label security only.
lancer publish 2
[[ $sortie == 42 ]] || echoue "publish watched: $sortie $erreur"
[[ $(grep '^issue create' "$tmp/gh.log" | tail -1) == 'issue create --label security --title '* ]] || echoue "watched labels: $(tail -1 "$tmp/gh.log")"
# The same CVE in another package is another alert: its own issue.
alertes "open 1 CVE-2026-0001 0 - 9.1 $V3_EH 0.02 lodash package-lock.json" \
  "open 2 CVE-2026-0002 8.4 $V4_NET 0 - 0.01 serde Cargo.lock" \
  "open 3 CVE-2026-0003 0 - 6.0 $V3_NET 0.5 tar Cargo.lock" \
  "open 14 CVE-2026-0001 0 - 9.1 $V3_EH 0.02 lodash web/package-lock.json"
lancer publish 14
[[ $code -eq 0 && $sortie == 43 ]] || echoue "same CVE in another manifest: $code $sortie $erreur"
# An alert neither blocking nor watched is refused.
lancer publish 3
[[ $code -eq 2 && $erreur == *'alert 3 is neither blocking nor watched'* ]] || echoue "publish left out: $code $erreur"
lancer publish abc
[[ $code -eq 2 ]] || echoue "publish abc: $code"
# Public repository: a draft advisory, no issue.
export FAUX_VIS=PUBLIC
: >"$tmp/gh.log"
lancer publish 1
[[ $code -eq 0 && $sortie == GHSA-0000-0000-0001 ]] || echoue "publish public: $code $sortie $erreur"
grep -qF '"summary":"CVE CVE-2026-0001: lodash package-lock.json"' "$tmp/advisory1.json" || echoue "advisory summary: $(cat "$tmp/advisory1.json")"
grep -qF '"severity":"critical"' "$tmp/advisory1.json" || echoue "advisory severity"
! grep -q '^issue create' "$tmp/gh.log" || echoue "issue on a public repository"
lancer publish 1
[[ $sortie == 'cve.sh: already published: GHSA-0000-0000-0001' ]] || echoue "advisory twice: $sortie"
[[ $(grep -c 'method POST' "$tmp/gh.log") -eq 1 ]] || echoue "two advisories"
lancer publish 2
grep -qF '"severity":"high"' "$tmp/advisory2.json" || echoue "advisory severity of 8.4"

echo "cve.sh: all cases pass"
