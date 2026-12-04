#!/usr/bin/env bash
# Checks the shape of a security audit run and publishes its confirmed findings.
# The audit skill (decisions 189, 194 to 198) calls it; it never runs the project's code.
#
#   audit.sh new <audit folder>             creates <audit folder>/<YYYY-MM-DD>-<n>/ with the
#                                           next free n, from 1; prints its path
#   audit.sh slugs                          the known class slugs, one per line
#   audit.sh check <run>                    `audit.sh: ok`, or one line per problem
#                                           `audit.sh: <file>: <problem>` and code 1
#   audit.sh prior <audit folder>           one line per fingerprint of earlier runs whose
#                                           Files hashes all match the working tree:
#                                           <fingerprint>\t<verdict>\t<run name>
#   audit.sh visibility                     `public` or `private`
#   audit.sh advisory <run> <fingerprint> [<login>…]   draft security advisory; prints its GHSA id
#   audit.sh issue <run> <fingerprint>      issue labelled `security`; prints its number
#
# A run holds `architecture.md`, `ledger.md`, `findings.md` and `report.md`.
# - `ledger.md`: one Markdown table, header `| Id | Surface | Boundary | Class | State | Note |`.
# - `findings.md`: one `### <fingerprint>` per record, then `**<Field>:** <value>` lines.
#   The fingerprint is `<class slug>:<path>:<symbol>`: the slug ends at the first `:`, the
#   path at the second, and the symbol is the rest (it may hold `::`).
#   `Trace` holds `path:line` entries and `Files` holds `path@<git hash-object>` entries,
#   separated by `, `. The paths are relative to the root of the git repository.
# - `report.md`: a line `Partial: yes` or `Partial: no`.
#
# `prior` reads every run of the folder, the newest last: for each fingerprint, the record
# of the newest run decides, and the fingerprint is printed only when every file of its
# `Files` line still has the recorded hash. Without an earlier run it prints nothing.
#
# Only a `confirmed` record is published. `issue` refuses a public repository, where an
# issue would show the vulnerability to anyone.
#
# Codes: 0 success, 1 a check found problems or a `gh` call failed, 2 call refused.
#
# GitHub facts, read on 2026-12-04:
# - https://docs.github.com/en/rest/security-advisories/repository-advisories
#   `POST repos/{owner}/{repo}/security-advisories` requires `summary`, `description` and
#   `vulnerabilities` (each entry with `package.ecosystem`, `other` allowed); `severity` and
#   `cvss_vector_string` exclude each other. The caller must be an administrator or a
#   security manager of the repository; the endpoint answers 403 or 404 otherwise. The
#   answer carries `ghsa_id`. `collaborating_users` is set by
#   `PATCH repos/{owner}/{repo}/security-advisories/{ghsa_id}`, not at creation.
# - `gh repo view --json visibility` gives `PUBLIC`, `PRIVATE` or `INTERNAL`.
# - `templates/code/.github/workflows/security.yml` creates the label `security` with the
#   colour B60205 and the description "Failing security check".
set -euo pipefail

plugin="$(cd "$(dirname "$0")/.." && pwd)"

refuse() {
  echo "audit.sh: $*" >&2
  exit 2
}

# gh_run <label> <gh argument>…: runs gh, prints its output. Exits with 1 and a message
# if gh fails; gh's own message stays on the error output.
gh_run() {
  local etiquette=$1 sortie
  shift
  if ! sortie="$(gh "$@")"; then
    echo "audit.sh: gh failed: $etiquette" >&2
    exit 1
  fi
  [[ -z $sortie ]] || printf '%s\n' "$sortie"
}

STATES="|planned|covered|candidate|deferred|out of scope|"
SEVERITIES=" critical high medium low "
FIELDS_confirmed="Verdict Class Severity Trace Principal Boundary Result Fix Files"
FIELDS_validate="Verdict Class Trace Principal Boundary Result Missing-fact Check Files"
FIELDS_rejected="Verdict Class Trace Reason Files"

# fields_of <verdict>: the fields its record requires, spaces inside a name written `-`.
fields_of() {
  case "$1" in
    confirmed) echo "$FIELDS_confirmed" ;;
    'to validate') echo "$FIELDS_validate" ;;
    rejected) echo "$FIELDS_rejected" ;;
    *) return 1 ;;
  esac
}

# trim <text>: prints the text without the spaces around it.
trim() {
  local t=$1
  t="${t#"${t%%[![:space:]]*}"}"
  printf '%s' "${t%"${t##*[![:space:]]}"}"
}

# inside_repo <path>: returns 1 for an absolute path or a path with a `..` part, which
# could name a file outside the repository.
inside_repo() {
  [[ $1 != /* && $1 != [A-Za-z]:* && /$1/ != */../* ]]
}

repo_root() {
  git rev-parse --show-toplevel 2>/dev/null || refuse "not a git repository"
}

run_ok() {
  [[ -d $1 ]] || refuse "run not found: $1"
}

list_slugs() {
  local f
  for f in "$plugin"/references/types/*.md "$plugin"/references/security/domains/*.md; do
    [[ -f $f ]] || continue
    sed -n 's/^- `\([a-z0-9-]*\)` \*\*.*/\1/p' "$f" | tr -d '\r'
  done | sort -u
}

# read_findings <findings.md>: fills the arrays REC_FP (fingerprints, in order) and
# REC_FIELDS (one string per record: `<Field>\x1f<value>` lines). Prose lines, blank
# lines and the text before the first record are ignored.
read_findings() {
  local ligne i=-1 champ valeur
  REC_FP=()
  REC_FIELDS=()
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    if [[ $ligne == '### '* ]]; then
      i=$((i + 1))
      REC_FP[i]="${ligne#'### '}"
      REC_FIELDS[i]=""
    elif ((i >= 0)) && [[ $ligne =~ ^\*\*([A-Za-z][A-Za-z ]*):\*\*\ ?(.*)$ ]]; then
      champ="${BASH_REMATCH[1]// /-}"
      valeur="${BASH_REMATCH[2]}"
      REC_FIELDS[i]+="$champ"$'\x1f'"$valeur"$'\n'
    fi
  done <"$1"
}

# field <record index> <Field>: prints the value of the field, returns 1 if missing.
field() {
  local ligne
  while IFS= read -r ligne; do
    [[ -n $ligne ]] || continue
    if [[ ${ligne%%$'\x1f'*} == "$2" ]]; then
      printf '%s\n' "${ligne#*$'\x1f'}"
      return 0
    fi
  done <<<"${REC_FIELDS[$1]}"
  return 1
}

# find_record <findings.md> <fingerprint>: prints the index of the record, refuses if absent.
find_record() {
  local i
  read_findings "$1"
  for i in "${!REC_FP[@]}"; do
    if [[ ${REC_FP[i]} == "$2" ]]; then
      echo "$i"
      return 0
    fi
  done
  refuse "$2 not in $1"
}

# split_list <text>: one entry per line, the text cut at each `, `.
split_list() {
  local reste=$1
  while [[ -n $reste ]]; do
    if [[ $reste == *', '* ]]; then
      printf '%s\n' "${reste%%, *}"
      reste="${reste#*, }"
    else
      printf '%s\n' "$reste"
      reste=""
    fi
  done
}

cmd_new() {
  [[ $# -eq 1 ]] || refuse "usage: audit.sh new <audit folder>"
  local dossier=${1%/} jour n=1
  jour="$(date +%F)"
  mkdir -p -- "$dossier" || refuse "cannot create $dossier"
  while [[ -e $dossier/$jour-$n ]]; do n=$((n + 1)); done
  mkdir "$dossier/$jour-$n"
  echo "$dossier/$jour-$n"
}

cmd_check() {
  [[ $# -eq 1 ]] || refuse "usage: audit.sh check <run>"
  local run=${1%/} racine problemes=0 f partiel="" slugs
  run_ok "$run"
  racine="$(repo_root)"
  slugs="$(list_slugs)"

  probleme() {
    echo "audit.sh: $1: $2"
    problemes=$((problemes + 1))
  }

  for f in architecture.md ledger.md findings.md report.md; do
    [[ -f $run/$f ]] || probleme "$f" "missing"
  done

  if [[ -f $run/report.md ]]; then
    partiel="$(tr -d '\r' <"$run/report.md" | sed -n 's/^Partial: \(yes\|no\)$/\1/p' | tail -1)"
    [[ -n $partiel ]] || probleme report.md "no line Partial: yes or Partial: no"
  fi

  if [[ -f $run/ledger.md ]]; then
    local ligne entete=0 id etat
    local -a cellules
    while IFS= read -r ligne || [[ -n $ligne ]]; do
      ligne="${ligne%$'\r'}"
      [[ $ligne == '|'* ]] || continue
      if [[ $ligne =~ ^\|[[:space:]]*Id[[:space:]]*\| ]]; then
        entete=1
        continue
      fi
      [[ $ligne =~ ^\|[-:\ \|]+$ ]] && continue
      IFS='|' read -r -a cellules <<<"$ligne"
      id="$(trim "${cellules[1]:-}")"
      etat="$(trim "${cellules[5]:-}")"
      if [[ $STATES != *"|$etat|"* ]]; then
        probleme ledger.md "unit $id: unknown state: $etat"
      elif [[ $etat == planned && $partiel != yes ]]; then
        probleme ledger.md "unit $id is planned and the run is not partial"
      fi
    done <"$run/ledger.md"
    [[ $entete -eq 1 ]] || probleme ledger.md "no table with the header | Id | Surface | Boundary | Class | State | Note |"
  fi

  if [[ -f $run/findings.md ]]; then
    local i fp verdict attendus champ classe vu entree chemin severite
    declare -A deja=()
    read_findings "$run/findings.md"
    for i in "${!REC_FP[@]}"; do
      fp="${REC_FP[i]}"
      if [[ -n ${deja[$fp]:-} ]]; then probleme findings.md "$fp: repeated fingerprint"; fi
      deja[$fp]=1
      if ! [[ $fp =~ ^([a-z0-9]+(-[a-z0-9]+)*):([^:]+):(.+)$ ]]; then
        probleme findings.md "$fp: fingerprint not of the form <class slug>:<path>:<symbol>"
      fi
      verdict="$(field "$i" Verdict || true)"
      if ! attendus="$(fields_of "$verdict")"; then
        probleme findings.md "$fp: unknown verdict: $verdict"
        continue
      fi
      vu=" "
      while IFS= read -r champ; do
        [[ -n $champ ]] || continue
        champ="${champ%%$'\x1f'*}"
        if [[ " $attendus " != *" $champ "* ]]; then
          probleme findings.md "$fp: field not allowed for $verdict: ${champ//-/ }"
        elif [[ $vu == *" $champ "* ]]; then
          probleme findings.md "$fp: repeated field: ${champ//-/ }"
        fi
        vu+="$champ "
      done <<<"${REC_FIELDS[i]}"
      for champ in $attendus; do
        [[ $vu == *" $champ "* ]] || probleme findings.md "$fp: missing field: ${champ//-/ }"
      done
      classe="$(field "$i" Class || true)"
      if [[ -n $classe ]]; then
        grep -qxF -- "$classe" <<<"$slugs" || probleme findings.md "$fp: unknown class: $classe"
        [[ ${fp%%:*} == "$classe" ]] || probleme findings.md "$fp: fingerprint slug differs from the class $classe"
      fi
      if severite="$(field "$i" Severity)"; then
        [[ $SEVERITIES == *" $severite "* ]] || probleme findings.md "$fp: unknown severity: $severite"
      fi
      while IFS= read -r entree; do
        [[ -n $entree ]] || continue
        if ! [[ $entree =~ ^(.+):[0-9]+$ ]]; then
          probleme findings.md "$fp: trace entry not of the form path:line: $entree"
          continue
        fi
        chemin="${BASH_REMATCH[1]}"
        if ! inside_repo "$chemin"; then
          probleme findings.md "$fp: traced path outside the repository: $chemin"
        elif [[ ! -f $racine/$chemin ]]; then
          probleme findings.md "$fp: traced file not found: $chemin"
        fi
      done < <(split_list "$(field "$i" Trace || true)")
    done
  fi

  if ((problemes > 0)); then exit 1; fi
  echo "audit.sh: ok"
}

cmd_prior() {
  [[ $# -eq 1 ]] || refuse "usage: audit.sh prior <audit folder>"
  local dossier=${1%/} racine run nom i fp fichiers entree chemin hash ok
  declare -A decision=()
  racine="$(repo_root)"
  [[ -d $dossier ]] || return 0
  # Oldest first: by date, then by number.
  while IFS= read -r nom; do
    run="$dossier/$nom"
    [[ -f $run/findings.md ]] || continue
    read_findings "$run/findings.md"
    for i in "${!REC_FP[@]}"; do
      fp="${REC_FP[i]}"
      fichiers="$(field "$i" Files || true)"
      ok=1
      [[ -n $fichiers ]] || ok=0
      while IFS= read -r entree; do
        [[ -n $entree ]] || continue
        chemin="${entree%@*}"
        if [[ $entree != *@* ]] || ! inside_repo "$chemin" || [[ ! -f $racine/$chemin ]]; then
          ok=0
          break
        fi
        hash="$(git -C "$racine" hash-object -- "$chemin")"
        if [[ $hash != "${entree##*@}" ]]; then
          ok=0
          break
        fi
      done < <(split_list "$fichiers")
      if ((ok)); then
        decision[$fp]="$(field "$i" Verdict || true)"$'\t'"$nom"
      else
        decision[$fp]=""
      fi
    done
  done < <(for run in "$dossier"/*/; do
    run="${run%/}"
    printf '%s\n' "${run##*/}"
  done | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]+$' | sort -t- -k1,1n -k2,2n -k3,3n -k4,4n)
  for fp in "${!decision[@]}"; do
    [[ -z ${decision[$fp]} ]] || printf '%s\t%s\n' "$fp" "${decision[$fp]}"
  done | sort
}

cmd_visibility() {
  [[ $# -eq 0 ]] || refuse "usage: audit.sh visibility"
  local v
  v="$(gh_run "repo view" repo view --json visibility --jq .visibility)"
  case "$v" in
    PUBLIC) echo public ;;
    PRIVATE | INTERNAL) echo private ;;
    *)
      echo "audit.sh: unknown visibility: $v" >&2
      exit 1
      ;;
  esac
}

# json_text <text>: prints the text ready to go between quotes in JSON, newlines kept.
json_text() {
  local t=$1 bo
  bo=$(printf '%b' '\0134')
  t="${t//"$bo"/"$bo$bo"}"
  t="${t//\"/"$bo"\"}"
  t="${t//$'\t'/"$bo"t}"
  t="${t//$'\r'/}"
  t="${t//$'\n'/"$bo"n}"
  # JSON forbids the other control characters inside a string: they are dropped.
  printf '%s' "$t" | tr -d '\000-\010\013\014\016-\037'
}

# confirmed_record <run> <fingerprint>: sets REC (index), CLASSE and CHEMIN, refuses a
# record that is not confirmed.
confirmed_record() {
  run_ok "$1"
  [[ -f $1/findings.md ]] || refuse "findings.md not found in $1"
  REC="$(find_record "$1/findings.md" "$2")"
  read_findings "$1/findings.md"
  [[ "$(field "$REC" Verdict || true)" == confirmed ]] || refuse "$2 is not confirmed"
  # A record published with an empty section would tell the reader nothing.
  local champ
  for champ in Class Severity Trace Principal Boundary Result Fix; do
    [[ -n "$(field "$REC" "$champ" || true)" ]] || refuse "$2: missing field: $champ"
  done
  CLASSE="$(field "$REC" Class)"
  CHEMIN="${2#*:}"
  CHEMIN="${CHEMIN%%:*}"
}

# description <index>: the body of an advisory or an issue, built from the record.
description() {
  local champ
  for champ in Trace Principal Boundary Result Fix; do
    printf '### %s\n\n%s\n\n' "$champ" "$(field "$1" "$champ")"
  done
}

cmd_advisory() {
  [[ $# -ge 2 ]] || refuse "usage: audit.sh advisory <run> <fingerprint> [<login>…]"
  local run=${1%/} fp=$2 login severite nom reponse ghsa liste=""
  shift 2
  for login in "$@"; do
    [[ $login =~ ^[A-Za-z0-9-]+$ ]] || refuse "login refused: $login"
  done
  confirmed_record "$run" "$fp"
  severite="$(field "$REC" Severity || true)"
  [[ -n $severite && $SEVERITIES == *" $severite "* ]] || refuse "$fp: unknown severity: $severite"
  nom="$(gh_run "repo view" repo view --json name --jq .name)"
  corps="$(mktemp)"
  erreur="$(mktemp)"
  trap 'rm -f "$corps" "$erreur"' EXIT
  printf '{"summary":"%s","description":"%s","severity":"%s","vulnerabilities":[{"package":{"ecosystem":"other","name":"%s"}}]}\n' \
    "$(json_text "$CLASSE: $CHEMIN")" "$(json_text "$(description "$REC")")" \
    "$severite" "$(json_text "$nom")" >"$corps"
  if ! reponse="$(gh api --method POST 'repos/{owner}/{repo}/security-advisories' \
    --input "$corps" --jq .ghsa_id 2>"$erreur")"; then
    cat "$erreur" >&2
    if grep -qE 'HTTP (403|404)' "$erreur"; then
      echo "audit.sh: advisory refused: admin role needed" >&2
    else
      echo "audit.sh: gh failed: api security-advisories" >&2
    fi
    exit 1
  fi
  ghsa=$reponse
  if [[ $# -gt 0 ]]; then
    for login in "$@"; do liste+="${liste:+,}\"$login\""; done
    printf '{"collaborating_users":[%s]}\n' "$liste" >"$corps"
    if ! gh api --method PATCH "repos/{owner}/{repo}/security-advisories/$ghsa" \
      --input "$corps" >/dev/null; then
      # The draft exists: its id must reach the skill, which tells the user.
      echo "audit.sh: gh failed: api security-advisories collaborators; draft $ghsa created without them" >&2
      echo "$ghsa"
      exit 1
    fi
  fi
  echo "$ghsa"
}

cmd_issue() {
  [[ $# -eq 2 ]] || refuse "usage: audit.sh issue <run> <fingerprint>"
  local run=${1%/} fp=$2 etiquettes url
  confirmed_record "$run" "$fp"
  local visibilite
  # A gh failure stops the script here with code 1, before any write.
  visibilite="$(cmd_visibility)"
  [[ $visibilite == private ]] || refuse "issue refused: the repository is public"
  etiquettes="$(gh_run "label list" label list --search security --json name --jq '.[].name')"
  if ! grep -qxF security <<<"$etiquettes"; then
    gh_run "label create" label create security --color B60205 \
      --description "Failing security check" >/dev/null
  fi
  corps="$(mktemp)"
  trap 'rm -f "$corps"' EXIT
  description "$REC" >"$corps"
  url="$(gh_run "issue create" issue create --label security \
    --title "Security: $CLASSE in $CHEMIN" --body-file "$corps")"
  echo "${url##*/}"
}

commande="${1:-}"
[[ $# -gt 0 ]] && shift
case "$commande" in
  new) cmd_new "$@" ;;
  slugs)
    [[ $# -eq 0 ]] || refuse "usage: audit.sh slugs"
    list_slugs
    ;;
  check) cmd_check "$@" ;;
  prior) cmd_prior "$@" ;;
  visibility) cmd_visibility "$@" ;;
  advisory) cmd_advisory "$@" ;;
  issue) cmd_issue "$@" ;;
  *) refuse "usage: audit.sh new|slugs|check|prior|visibility|advisory|issue …" ;;
esac
