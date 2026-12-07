#!/usr/bin/env bash
# PreToolUse hook on Bash: asks the user to confirm a destructive command or the
# reading of a secrets file by a Bash command.
#
# Commands aimed at: `git reset --hard`, `git clean -f`, `git push --force` without
# `--force-with-lease`, `git branch -D`, `git checkout .` and `git restore .` on a
# modified tree, `rm -rf` on the repository's root or outside it (except under the
# system temporary folder, or under a variable the same command sets from `mktemp`),
# and `cat`, `less`,
# `source`, `cp`… on `.env*` (except `.env.example`), `*.pem`, `*.key`, `id_rsa*`,
# `id_ed25519*`, `id_ecdsa*`, `credentials*`.
#
# With `hook_destructive=ask` (default), writes `permissionDecision: "ask"` and exits
# with 0: Claude Code asks for confirmation and shows the reason to the user.
# With `block`, exits with 2 and the reason on the error output. With `warn`, exits
# with 0 and a message for the user. Each case aimed at is added to
# .izanagi/refusals.log.
#
# Facts read on 2026-11-18:
# - https://code.claude.com/docs/en/hooks.md: `{"hookSpecificOutput":
#   {"hookEventName": "PreToolUse", "permissionDecision": "ask",
#   "permissionDecisionReason": "…"}}` with code 0 asks for confirmation, and the
#   reason goes to the user. In `-p` mode, nobody answers: the call is refused and
#   Claude reads the reason. The `if` field only carries one rule: this hook has
#   none, since it aims at several programs.
# - https://code.claude.com/docs/en/permissions.md: a refused `Read` rule already
#   blocks `cat`, `head`, `tail` and `sed` in Bash. This hook covers them too, twice.
#
# It is a guardrail against an action made out of habit, not a barrier: it only sees
# the typed command. A variable, an alias, an `eval` or a script run by the command
# escape it. Network sending (`curl`, `wget`) is not aimed at.

# shellcheck source=../scripts/lib.sh
. "$(dirname "$0")/../scripts/lib.sh"

entree="$(cat)"
hook_enter "$entree"
racine="$(izanagi_root)" || exit 0
commande="$(json_string "$entree" command $'\n')" || exit 0
case "$commande" in
  *git* | *rm* | *env* | *.pem* | *.key* | *id_rsa* | *id_ed25519* | *id_ecdsa* | *credentials*) ;;
  *) exit 0 ;;
esac

limite=20000
if ((${#commande} > limite)); then
  printf '{"systemMessage": "Izanagi: command longer than %s characters, destructive actions not checked."}\n' "$limite"
  exit 0
fi

# Paths are compared in the form `pwd` gives (/c/… under Git Bash). `ici` follows
# the command's `cd`, in order; empty when the hook cannot resolve the folder
# (`cd "$X"`, `cd -`): a relative target then counts as outside the repository.
#
# Under Git Bash, one folder has several forms: /tmp/x, /c/Users/u/Temp/x, and the same
# with an 8.3 short name (RUNNER~1). `canon` gives the form with the long names under /c/.
canon() {
  local base=$1 reste="" c
  [[ ($OSTYPE == msys* || $OSTYPE == cygwin*) && $1 == /* ]] || { printf '%s' "$1"; return; }
  # The long names only exist for a folder that exists: convert its deepest existing parent.
  while [[ $base != / && $base != . && ! -e $base ]]; do
    reste="/${base##*/}$reste"
    base="${base%/*}"
    [[ -n $base ]] || base=/
  done
  if c="$(cygpath -u "$(cygpath -w -l "$base")" 2>/dev/null)" && [[ -n $c ]]; then
    c="${c%/}$reste"
    printf '%s' "${c:-/}"
  else
    printf '%s' "$1"
  fi
}
racine_abs="$(canon "$(cd "$racine" && pwd)")"
ici="$(canon "$(pwd)")"
motif=""
depot_git=""

# Variables the command sets from `mktemp` (`T=$(mktemp -d)`), as a list of names
# each surrounded by spaces. `rm -rf "$T"` of such a variable removes a folder the
# command just created.
vars_tmp=" "
re_mktemp='(^|[^A-Za-z0-9_])([A-Za-z_][A-Za-z0-9_]*)=("?)(\$\(|`)[[:space:]]*mktemp'
reste="$commande"
while [[ $reste =~ $re_mktemp ]]; do
  vars_tmp+="${BASH_REMATCH[2]} "
  reste="${reste#*"${BASH_REMATCH[0]}"}"
done

# Roots of the temporary folders of the system, in the form `pwd` gives. The roots
# themselves are not removable without a request: only what they hold is. A root that
# holds the repository is left out: the folders next to the repository are not
# temporary.
racines_tmp=()
tmp_abs=""
for r in /tmp /var/tmp /private/tmp "${TMPDIR:-}"; do
  [[ -n $r ]] || continue
  r_abs="$(cd "$r" 2>/dev/null && pwd)" || continue
  r_abs="$(canon "$r_abs")"
  [[ $r == "${TMPDIR:-}" ]] && tmp_abs="$r_abs"
  [[ $racine_abs == "$r_abs" || $racine_abs == "$r_abs"/* ]] && continue
  racines_tmp+=("$r_abs")
done

# sous_tmp <target>: returns 0 if the target is below a temporary folder of the
# system, or below a variable set from `mktemp` by the command. A `..` never counts.
sous_tmp() {
  local cible=$1 nom reste_c r chemin
  cible="${cible//\\//}"
  if [[ $cible =~ ^\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?/(.+)$ ]]; then
    nom="${BASH_REMATCH[1]}"
    reste_c="${BASH_REMATCH[2]}"
    if [[ $nom == TMPDIR ]]; then
      [[ -n $tmp_abs ]] || return 1
      cible="$tmp_abs/$reste_c"
    elif [[ $vars_tmp == *" $nom "* ]]; then
      [[ $reste_c == *'$'* || $reste_c == *'`'* ]] && return 1
      [[ /$reste_c/ == */../* ]] && return 1
      return 0
    else
      return 1
    fi
  elif [[ $cible =~ ^\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?$ ]]; then
    [[ $vars_tmp == *" ${BASH_REMATCH[1]} "* ]]
    return
  fi
  chemin="$(absolu "$cible")" || return 1
  # A last segment with a wildcard counts as its folder, as in `hors_depot`.
  if [[ ${chemin##*/} == *[*?[]* ]]; then
    chemin="${chemin%/*}"
    chemin="${chemin:-/}"
  fi
  for r in "${racines_tmp[@]}"; do
    [[ $chemin == "$r"/* ]] && return 0
  done
  return 1
}

# normaliser <absolute path>: removes `.`, `..` and extra slashes, without reading the disk.
normaliser() {
  local -a parties=() garde=()
  local p
  IFS=/ read -r -a parties <<<"$1"
  for p in "${parties[@]}"; do
    case "$p" in
      "" | .) ;;
      ..) if ((${#garde[@]})); then unset 'garde[${#garde[@]}-1]'; fi ;;
      *) garde+=("$p") ;;
    esac
  done
  local IFS=/
  printf '/%s' "${garde[*]}"
}

# absolu <path>: prints the absolute path, resolved from `ici`, without reading the
# disk. Returns 1 if the path does not resolve: variable, substitution, or relative
# to an unknown folder.
absolu() {
  local cible=$1
  [[ $cible == *'$'* || $cible == *'`'* ]] && return 1
  cible="${cible//\\//}"
  if [[ $cible == '~' || $cible == '~/'* ]]; then cible="$HOME${cible:1}"; fi
  if [[ $cible =~ ^([A-Za-z]):/(.*)$ ]]; then
    cible="/${BASH_REMATCH[1],,}/${BASH_REMATCH[2]}"
  fi
  if [[ $cible != /* ]]; then
    [[ -n $ici ]] || return 1
    cible="$ici/$cible"
  fi
  canon "$(normaliser "$cible")"
}

# suivre_cd <cd arguments>: updates `ici` after a `cd` or a `pushd` of the command.
# The options (`-P`, `-L`, `--`) are not the folder. Without a folder, `cd` goes to
# `$HOME`; `cd -` and an unresolved folder make `ici` unknown.
suivre_cd() {
  while (($#)) && [[ $1 == -?* ]]; do
    if [[ $1 == -- ]]; then
      shift
      break
    fi
    shift
  done
  if (($# == 0)); then
    ici="$(canon "$(normaliser "$HOME")")"
  elif [[ $1 == - ]] || ! ici="$(absolu "$1")"; then
    ici=""
  fi
}

# hors_depot <target>: returns 0 if the `rm` target is the repository's root or
# outside it, or if it does not resolve.
hors_depot() {
  local chemin
  sous_tmp "$1" && return 1
  chemin="$(absolu "$1")" || return 0
  # A last segment with a wildcard counts as its folder: `rm -rf *` aims at the folder.
  if [[ ${chemin##*/} == *[*?[]* ]]; then
    chemin="${chemin%/*}"
    chemin="${chemin:-/}"
  fi
  [[ $chemin == "$racine_abs" || $chemin != "$racine_abs"/* ]]
}

# secret <path>: returns 0 if the file's name is that of a secrets file.
secret() {
  local nom="${1##*/}"
  [[ $nom == .env.example ]] && return 1
  case "$nom" in
    .env* | *.pem | *.key | id_rsa* | id_ed25519* | id_ecdsa* | credentials*) return 0 ;;
  esac
  return 1
}

# examine_git <subcommand> <arguments>: returns 0 and fills `motif` if aimed at.
examine_git() {
  local sous=$1 mot force=0 bail=0 supprime=0
  shift
  case "$sous" in
    reset)
      for mot in "$@"; do
        if [[ $mot == --hard ]]; then motif="git reset --hard"; return 0; fi
      done
      ;;
    clean)
      for mot in "$@"; do
        if [[ $mot == --force || $mot =~ ^-[^-]*f ]]; then motif="git clean -f"; return 0; fi
      done
      ;;
    push)
      for mot in "$@"; do
        case "$mot" in
          --force-with-lease*) bail=1 ;;
          --force) force=1 ;;
          --*) ;;
          -*f*) force=1 ;;
          +*) force=1 ;;
        esac
      done
      if ((force && !bail)); then motif="git push --force"; return 0; fi
      ;;
    branch)
      for mot in "$@"; do
        case "$mot" in
          --delete) supprime=1 ;;
          --force) force=1 ;;
          --*) ;;
          -*D*) motif="git branch -D"; return 0 ;;
          -*)
            if [[ $mot == *d* ]]; then supprime=1; fi
            if [[ $mot == *f* ]]; then force=1; fi
            ;;
        esac
      done
      if ((supprime && force)); then motif="git branch -D"; return 0; fi
      ;;
    checkout | restore)
      for mot in "$@"; do
        [[ $mot == . ]] || continue
        # The tree looked at is the targeted repository's: `git -C <folder>`, otherwise
        # the command's current folder. An unknown folder asks.
        if [[ -z $depot_git ]] || [[ -n $(git -C "$depot_git" status --porcelain --untracked-files=no 2>/dev/null) ]]; then
          motif="git $sous . on a modified tree"
          return 0
        fi
      done
      ;;
  esac
  return 1
}

# examine_rm <arguments>: returns 0 and fills `motif` for a recursive and forced `rm`
# one of whose targets is the repository's root or outside it.
examine_rm() {
  local mot recursif=0 force=0 fin_options=0
  local -a cibles=()
  for mot in "$@"; do
    if ((fin_options)) || [[ $mot != -* ]]; then
      cibles+=("$mot")
      continue
    fi
    case "$mot" in
      --) fin_options=1 ;;
      --recursive) recursif=1 ;;
      --force) force=1 ;;
      --*) ;;
      *)
        if [[ $mot == *[rR]* ]]; then recursif=1; fi
        if [[ $mot == *f* ]]; then force=1; fi
        ;;
    esac
  done
  ((recursif && force)) || return 1
  # Without a visible target, the target comes from a substitution (`rm -rf `pwd`/x`),
  # which the split cuts at the backtick: it is unknown, so outside the repository.
  if ((${#cibles[@]} == 0)); then
    motif="rm -rf <computed target>"
    return 0
  fi
  for mot in "${cibles[@]}"; do
    if hors_depot "$mot"; then motif="rm -rf $mot"; return 0; fi
  done
  return 1
}

# examine <words>: returns 0 and fills `motif` if the simple command is aimed at.
examine() {
  local -a mots=("$@")
  local i=0 n=${#mots[@]} mot
  # Leading assignments (`FOO=1 cmd`) and common prefixes (`sudo`, `env`, `command`,
  # `time`, `nohup`, `exec`, with their options) do not change the command. A prefix
  # option that takes a value (`sudo -u root`, `env -u NAME`) also skips its value.
  #
  local prefixe=""
  while ((i < n)); do
    case "${mots[i]}" in
      sudo | env | command | time | nohup | exec) prefixe="${mots[i]}" ;;
      -*)
        [[ -n $prefixe ]] || break
        case "$prefixe:${mots[i]}" in
          sudo:-u | sudo:-g | sudo:-h | sudo:-p | sudo:-C | sudo:-U | sudo:-r | sudo:-t | sudo:-D | \
            sudo:--user | sudo:--group | sudo:--host | sudo:--prompt | sudo:--chdir | \
            env:-u | env:-C | env:-S | time:-f | time:-o) i=$((i + 1)) ;;
        esac
        ;;
      *)
        [[ ${mots[i]} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || break
        ;;
    esac
    i=$((i + 1))
  done
  ((i < n)) || return 1
  case "${mots[i]}" in
    cd)
      suivre_cd "${mots[@]:i+1}"
      return 1
      ;;
    pushd)
      # Without an argument or with `+n`/`-n`, `pushd` takes an entry of the stack: unknown.
      if [[ -z ${mots[i + 1]:-} || ${mots[i + 1]} == [+-][0-9]* ]]; then ici=""; else suivre_cd "${mots[@]:i+1}"; fi
      return 1
      ;;
    popd)
      ici=""
      return 1
      ;;
    git)
      depot_git="$ici"
      i=$((i + 1))
      while ((i < n)); do
        case "${mots[i]}" in
          -C)
            depot_git="$(absolu "${mots[i + 1]:-}")" || depot_git=""
            i=$((i + 2))
            ;;
          -c | --git-dir | --work-tree | --namespace) i=$((i + 2)) ;;
          -*) i=$((i + 1)) ;;
          *) break ;;
        esac
      done
      ((i < n)) && examine_git "${mots[@]:i}"
      ;;
    rm) examine_rm "${mots[@]:i+1}" ;;
    cat | less | more | head | tail | grep | source | . | cp | mv | base64 | xxd | strings)
      for mot in "${mots[@]:i+1}"; do
        [[ $mot == -* ]] && continue
        if secret "$mot"; then motif="reading $mot"; return 0; fi
      done
      return 1
      ;;
    *) return 1 ;;
  esac
}

commandes_simples "$commande" examine || exit 0
refus_noter "$racine" destructive "$motif"

case "$(kv_get "$racine/.izanagi/config.env" hook_destructive || true)" in
  block)
    echo "Izanagi: $motif refused. To be asked instead, set hook_destructive=ask in .izanagi/config.env." >&2
    exit 2
    ;;
  warn)
    printf '{"systemMessage": "Izanagi: %s."}\n' "$(json_echappe "$motif")"
    ;;
  *)
    printf '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "ask", "permissionDecisionReason": "Izanagi: %s. Confirm that this command is intended."}}\n' "$(json_echappe "$motif")"
    ;;
esac
exit 0
