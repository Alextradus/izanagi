#!/usr/bin/env bash
# Reads, writes and deletes the flow state of the current branch, .izanagi/state.env.
# This script is the only one that writes that file.
#
#   state.sh start <flow> <name> [--commit]   flow: milestone, task or fix
#   state.sh set <key>=<value>… [--commit]    keys: phase, slice, round, plan,
#                                             risk, issue, fix, owner
#   state.sh restore <branch> [--with <path>]…
#                                             writes the state of <branch> (or of origin/<branch> if only
#                                             the remote has it) and commits it, with the --with paths
#   state.sh get [key]
#   state.sh clear [--commit]
#
# `--commit` commits the state file alone after writing. `--with <path>` (repeatable,
# with `--commit`) adds that file or folder, the journal for instance, to the same
# commit: one tracking commit per step instead of one for the state and one for the
# journal. If only the added paths changed, the commit holds them alone. `restore`
# always commits and takes `--with` without `--commit`: the closing line of a slice
# journal goes in the same commit as the restored state (#110).
# Codes: 0 success, 1 no state or missing key (get), 2 call or value refused.
set -euo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

refuse() {
  echo "state.sh: $*" >&2
  exit 2
}

commit=0
args=()
avec=()
while (($#)); do
  case "$1" in
    --commit) commit=1 ;;
    --with)
      [[ -n ${2:-} && $2 != -* ]] || refuse "--with needs a path"
      avec+=("$2")
      shift
      ;;
    *) args+=("$1") ;;
  esac
  shift
done
commande="${args[0]:-}"
if ((${#avec[@]} && !commit)) && [[ $commande != restore ]]; then refuse "--with needs --commit"; fi

racine="$(project_root)" || refuse "not an Izanagi project"
[[ -f $racine/.izanagi/config.env ]] || refuse "not an Izanagi project"
fichier="$racine/.izanagi/state.env"
for p in "${avec[@]}"; do
  [[ $p != /* && $p != *..* && -e $racine/$p ]] || refuse "--with path refused or not found: $p"
done

cles=(flow name owner phase slice round plan risk issue fix updated)
declare -A etat=()

charger() {
  local c v
  for c in "${cles[@]}"; do
    if v="$(kv_get "$fichier" "$c")"; then etat[$c]="$v"; fi
  done
}

# Writes the state through a temporary file of the same folder, then renames it.
# If nothing changes apart from the `updated` date, the file stays as it is: a write
# without a change makes no commit.
ecrire() {
  local c tmp contenu=""
  for c in "${cles[@]}"; do
    [[ $c == updated ]] && continue
    [[ -n ${etat[$c]:-} ]] && contenu+="$c=${etat[$c]}"$'\n'
  done
  if [[ -f $fichier && $(grep -v '^updated=' "$fichier") == "${contenu%$'\n'}" ]]; then
    return 0
  fi
  tmp="$(mktemp "$racine/.izanagi/state.XXXXXX")"
  printf '%supdated=%s\n' "$contenu" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >"$tmp"
  mv "$tmp" "$fichier"
}

# commiter <end of message> [<message without a state change>]: commits the state
# file, if it changed, with the `--with` paths that changed. Nothing else goes in:
# the commit names its paths.
commiter() {
  [[ $commit -eq 1 ]] || return 0
  local -a chemins=() cibles=()
  local p etat_change=0 message="state $1" sans_etat="${2:-journal $1}"
  git -C "$racine" add -A -- .izanagi/state.env 2>/dev/null || true
  git -C "$racine" diff --cached --quiet -- .izanagi/state.env || etat_change=1
  ((etat_change)) && chemins+=(.izanagi/state.env)
  for p in "${avec[@]}"; do
    git -C "$racine" add -A -- "$p"
    git -C "$racine" diff --cached --quiet -- "$p" || cibles+=("$p")
  done
  chemins+=("${cibles[@]}")
  ((${#chemins[@]})) || return 0
  ((etat_change)) || message="$sans_etat"
  git -C "$racine" commit -q -m "chore(izanagi): $message" -- "${chemins[@]}"
}

case "$commande" in
  start)
    [[ ${#args[@]} -eq 3 ]] || refuse "usage: state.sh start <flow> <name>"
    flux="${args[1]}"
    nom="${args[2]}"
    [[ $flux == milestone || $flux == task || $flux == fix ]] || refuse "flow refused: $flux"
    [[ $nom =~ ^[a-z0-9][a-z0-9-]*$ ]] || refuse "name refused: $nom"
    [[ ! -e $fichier ]] || refuse "a flow is already in progress on this branch"
    etat[flow]="$flux"
    etat[name]="$nom"
    if [[ $flux == milestone ]]; then
      if login="$(gh api user --jq .login 2>/dev/null)" && [[ $login =~ ^[A-Za-z0-9-]+$ ]]; then
        etat[owner]="$login"
      elif [[ $(kv_get "$racine/.izanagi/config.env" team 2>/dev/null || true) == group ]]; then
        # Only group needs the owner: solo stays quiet.
        echo "state.sh: gh did not give the login, owner not written" >&2
      fi
    fi
    case "$flux" in
      milestone) etat[phase]=framing ;;
      fix) etat[phase]=diagnosis ;;
      *) etat[phase]=start ;;
    esac
    ecrire
    commiter "$flux $nom, ${etat[phase]}"
    ;;
  set)
    [[ -f $fichier ]] || refuse "no flow in progress on this branch"
    [[ ${#args[@]} -ge 2 ]] || refuse "usage: state.sh set <key>=<value>…"
    charger
    for paire in "${args[@]:1}"; do
      [[ $paire == *=* ]] || refuse "pair refused: $paire"
      cle="${paire%%=*}"
      valeur="${paire#*=}"
      case "$cle" in
        phase)
          [[ $valeur =~ ^(framing|plan|slices|review|test|closing|start|diagnosis|work)$ ]] || refuse "phase refused: $valeur"
          ;;
        slice | round | issue)
          [[ $valeur =~ ^[0-9]+$ ]] || refuse "$cle refused: $valeur"
          ;;
        risk)
          [[ $valeur =~ ^(low|normal|high)$ ]] || refuse "risk refused: $valeur"
          ;;
        fix)
          # An empty value removes the key: a milestone's fix is finished.
          [[ -z $valeur || $valeur =~ ^[a-z0-9][a-z0-9-]*$ ]] || refuse "fix refused: $valeur"
          ;;
        owner)
          [[ $valeur =~ ^[A-Za-z0-9-]+$ ]] || refuse "owner refused: $valeur"
          ;;
        plan)
          [[ -n $valeur && $valeur != *$'\n'* ]] || refuse "plan refused"
          ;;
        *) refuse "key refused: $cle" ;;
      esac
      etat[$cle]="$valeur"
    done
    ecrire
    commiter "${etat[flow]:-} ${etat[name]:-}, ${etat[phase]:-}"
    ;;
  restore)
    [[ ${#args[@]} -eq 2 ]] || refuse "usage: state.sh restore <branch>"
    branche="${args[1]}"
    [[ -n $branche && $branche != -* ]] || refuse "branch refused: $branche"
    # A branch that exists only on the remote is read as origin/<branch>.
    ref="$branche"
    if ! git -C "$racine" rev-parse --verify --quiet "refs/heads/$branche" >/dev/null &&
      git -C "$racine" rev-parse --verify --quiet "refs/remotes/origin/$branche" >/dev/null; then
      ref="origin/$branche"
    fi
    # The `<reference>:<path>` name goes through standard input: as an argument, Git Bash
    # on Windows takes `origin/x:…` for a list of paths and rewrites it.
    contenu="$(printf '%s:.izanagi/state.env\n' "$ref" | git -C "$racine" cat-file --batch 2>/dev/null || true)"
    if [[ ${contenu%%$'\n'*} != *" blob "* ]]; then
      echo "state.sh: no state on $branche" >&2
      exit 1
    fi
    contenu="${contenu#*$'\n'}"
    # $(…) drops the trailing newlines: compare and write with one added back.
    if [[ -f $fichier && $(<"$fichier") == "$contenu" ]]; then
      echo "state.sh: state already matches $branche"
    else
      tmp="$(mktemp "$racine/.izanagi/state.XXXXXX")"
      printf '%s\n' "$contenu" >"$tmp"
      mv "$tmp" "$fichier"
    fi
    commit=1
    commiter "restored from $branche" "journal, state matches $branche"
    ;;
  get)
    [[ -f $fichier ]] || exit 1
    if [[ ${#args[@]} -ge 2 ]]; then
      kv_get "$fichier" "${args[1]}"
    else
      cat "$fichier"
    fi
    ;;
  clear)
    [[ -f $fichier ]] || exit 0
    charger
    rm -f "$fichier"
    commiter "${etat[flow]:-} ${etat[name]:-}, end"
    ;;
  *)
    refuse "usage: state.sh start|set|restore|get|clear"
    ;;
esac
