#!/usr/bin/env bash
# Creates, lists, assigns, edits and closes the GitHub issues of a milestone's slices.
# The milestone flow calls it in `group` mode only.
#
#   slices.sh whoami                         login of the gh user
#   slices.sh collaborators                  one login per line
#   slices.sh setup <milestone>              creates the `slice` label and the GitHub
#                                            milestone if missing; prints `created label slice`,
#                                            `created milestone <name>` or nothing
#   slices.sh create <milestone> <N> <login> <title> <body-file>   prints the issue number
#   slices.sh list <milestone>               one line per slice issue, sorted by N:
#                                            <N>\t#<issue>\t<open|closed>\t<login or ->\t<title>
#   slices.sh close <issue> <pr>             closes with the comment `Merged in #<pr>.`
#   slices.sh drop <issue>                   closes with the comment `Removed from the plan.`
#   slices.sh assign <issue> <login>         replaces the assignees
#   slices.sh edit <issue> <body-file>       rewrites the body
#
# The title of a slice issue is `<milestone>: slice N, <behaviour>` (the word `slice` in the
# project's language). `list` finds N with `^<milestone>: [^ ]+ ([0-9]+),`, the milestone
# name escaped, and leaves out the issues of the milestone that do not match.
# Codes: 0 success, 1 a `gh` call failed, 2 call refused (usage, login or number of the wrong
# shape, unreadable body file).
#
# gh facts, read on 2026-12-03 (https://cli.github.com/manual/ and
# https://docs.github.com/en/rest/issues/milestones):
# - `gh api repos/{owner}/{repo}/milestones?state=all --paginate --jq '.[].title'` lists the
#   milestones of every state; `-f title=<name>` on `repos/{owner}/{repo}/milestones` creates one.
#   `{owner}` and `{repo}` are filled in by gh from the current repository.
# - `gh issue create --milestone <title>` takes the milestone's title, not its number.
# - `gh api repos/{owner}/{repo}/collaborators --jq '.[].login'` lists the collaborators.
# - `gh issue edit` has `--add-assignee`, `--remove-assignee` and `--body-file`;
#   `gh issue list` stops at 30 issues unless `--limit` is given.
set -euo pipefail

refuse() {
  echo "slices.sh: $*" >&2
  exit 2
}

# gh_run <label> <gh argument>…: runs gh, prints its output. Exits with 1 and a message
# if gh fails; gh's own message stays on the error output.
gh_run() {
  local etiquette=$1 sortie
  shift
  if ! sortie="$(gh "$@")"; then
    echo "slices.sh: gh failed: $etiquette" >&2
    exit 1
  fi
  [[ -z $sortie ]] || printf '%s\n' "$sortie"
}

login_ok() { [[ $1 =~ ^[A-Za-z0-9-]+$ ]] || refuse "login refused: $1"; }
number_ok() { [[ $2 =~ ^[0-9]+$ ]] || refuse "$1 refused: $2"; }
milestone_ok() {
  [[ -n $1 && $1 != *$'\n'* ]] || refuse "milestone name refused"
}
file_ok() { [[ -f $1 && -r $1 ]] || refuse "file not readable: $1"; }

# ere_escape <text>: prints the text with the characters of an extended regular
# expression preceded by a backslash.
ere_escape() {
  local texte=$1 sortie="" c i
  for ((i = 0; i < ${#texte}; i++)); do
    c="${texte:i:1}"
    case "$c" in
      '\' | '.' | '[' | ']' | '(' | ')' | '*' | '+' | '?' | '{' | '}' | '|' | '^' | '$')
        sortie+="\\$c"
        ;;
      *) sortie+="$c" ;;
    esac
  done
  printf '%s' "$sortie"
}

commande="${1:-}"
[[ $# -gt 0 ]] && shift

case "$commande" in
  whoami)
    [[ $# -eq 0 ]] || refuse "usage: slices.sh whoami"
    gh_run "api user" api user --jq .login
    ;;
  collaborators)
    [[ $# -eq 0 ]] || refuse "usage: slices.sh collaborators"
    gh_run "api collaborators" api 'repos/{owner}/{repo}/collaborators' --paginate --jq '.[].login'
    ;;
  setup)
    [[ $# -eq 1 ]] || refuse "usage: slices.sh setup <milestone>"
    milestone_ok "$1"
    nom=$1
    etiquettes="$(gh_run "label list" label list --limit 1000 --json name --jq '.[].name')"
    if ! grep -qxF slice <<<"$etiquettes"; then
      gh_run "label create" label create slice --color 0E8A16 \
        --description "Slice of a milestone" >/dev/null
      echo "created label slice"
    fi
    jalons="$(gh_run "api milestones" api 'repos/{owner}/{repo}/milestones?state=all' --paginate --jq '.[].title')"
    if ! grep -qxF -- "$nom" <<<"$jalons"; then
      gh_run "api milestones create" api 'repos/{owner}/{repo}/milestones' -f "title=$nom" >/dev/null
      echo "created milestone $nom"
    fi
    ;;
  create)
    [[ $# -eq 5 ]] || refuse "usage: slices.sh create <milestone> <N> <login> <title> <body-file>"
    milestone_ok "$1"
    number_ok number "$2"
    login_ok "$3"
    [[ -n $4 && $4 != *$'\n'* ]] || refuse "title refused"
    file_ok "$5"
    url="$(gh_run "issue create" issue create --title "$4" --body-file "$5" \
      --milestone "$1" --label slice --assignee "$3")"
    numero="${url##*/}"
    [[ $numero =~ ^[0-9]+$ ]] || {
      echo "slices.sh: gh failed: issue create (no issue number in: $url)" >&2
      exit 1
    }
    echo "$numero"
    ;;
  list)
    [[ $# -eq 1 ]] || refuse "usage: slices.sh list <milestone>"
    milestone_ok "$1"
    motif="^$(ere_escape "$1"): [^ ]+ ([0-9]+),"
    brut="$(gh_run "issue list" issue list --milestone "$1" --label slice --state all --limit 1000 \
      --json number,title,state,assignees \
      --jq '.[] | "\(.number)\t\(.state | ascii_downcase)\t\(.assignees[0].login // "-")\t\(.title)"')"
    lignes=""
    while IFS=$'\t' read -r issue etat login titre; do
      [[ -n $issue ]] || continue
      if [[ $titre =~ $motif ]]; then
        lignes+="${BASH_REMATCH[1]}"$'\t'"#$issue"$'\t'"$etat"$'\t'"$login"$'\t'"$titre"$'\n'
      fi
    done <<<"$brut"
    [[ -z $lignes ]] || printf '%s' "$lignes" | sort -s -t $'\t' -k1,1n
    ;;
  close)
    [[ $# -eq 2 ]] || refuse "usage: slices.sh close <issue> <pr>"
    number_ok issue "$1"
    number_ok pr "$2"
    gh_run "issue close" issue close "$1" --comment "Merged in #$2." >/dev/null
    ;;
  drop)
    [[ $# -eq 1 ]] || refuse "usage: slices.sh drop <issue>"
    number_ok issue "$1"
    gh_run "issue close" issue close "$1" --comment "Removed from the plan." >/dev/null
    ;;
  assign)
    [[ $# -eq 2 ]] || refuse "usage: slices.sh assign <issue> <login>"
    number_ok issue "$1"
    login_ok "$2"
    actuels="$(gh_run "issue view" issue view "$1" --json assignees --jq '.assignees[].login')"
    retirer=""
    deja=0
    while IFS= read -r l; do
      [[ -n $l ]] || continue
      # Logins compare without case. The login to assign never goes into the removal
      # list: gh adds, then removes, so the removal would win.
      if [[ ${l,,} == "${2,,}" ]]; then
        deja=1
      else
        retirer+="${retirer:+,}$l"
      fi
    done <<<"$actuels"
    if [[ $deja -eq 1 && -z $retirer ]]; then
      : # already the only assignee
    elif [[ $deja -eq 1 ]]; then
      gh_run "issue edit" issue edit "$1" --remove-assignee "$retirer" >/dev/null
    elif [[ -n $retirer ]]; then
      gh_run "issue edit" issue edit "$1" --remove-assignee "$retirer" --add-assignee "$2" >/dev/null
    else
      gh_run "issue edit" issue edit "$1" --add-assignee "$2" >/dev/null
    fi
    ;;
  edit)
    [[ $# -eq 2 ]] || refuse "usage: slices.sh edit <issue> <body-file>"
    number_ok issue "$1"
    file_ok "$2"
    gh_run "issue edit" issue edit "$1" --body-file "$2" >/dev/null
    ;;
  *)
    refuse "usage: slices.sh whoami|collaborators|setup|create|list|close|drop|assign|edit"
    ;;
esac
