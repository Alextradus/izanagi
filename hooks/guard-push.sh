#!/usr/bin/env bash
# PreToolUse hook on Bash: refuses a `git push` aimed at the project's main branch
# (the `branch` key of .izanagi/config.env).
#
# With `hook_push=block` (default), exits with 2 and the reason on the error output.
# With `hook_push=warn`, exits with 0 and a message for the user.
# A push of tags only, a branch deletion and any other push go through.
# The first push of the main branch to a remote that does not have it yet goes
# through too, with a message (#119): a repository created during a milestone
# needs it before its first PR. "Does not have it" means no remote-tracking
# branch <remote>/<main branch> and no such branch on the remote itself
# (`git ls-remote`); the remote must be named (`origin`), not given as a URL,
# and `--all`, `--mirror` and `--branches` are never let through.
#
# The script reads the command in the JSON input and splits it into words, quotes
# included. It is a guardrail against a push made out of habit, not a barrier: a
# command built to fool it (variable, alias, eval) gets through, and so does a
# command longer than 20,000 characters, with a warning.

# shellcheck source=../scripts/lib.sh
. "$(dirname "$0")/../scripts/lib.sh"

entree="$(cat)"
hook_enter "$entree"
racine="$(izanagi_root)" || exit 0
commande="$(json_string "$entree" command $'\n')" || exit 0
[[ $commande == *git*push* ]] || exit 0

# The split's time grows with the square of the length: about two seconds for
# 20 KB under Git Bash, measured on 2026-11-13. Beyond this limit, the hook does not
# split: it lets the command through and says so.
limite=20000
if ((${#commande} > limite)); then
  printf '{"systemMessage": "Izanagi: command longer than %s characters, push not checked."}\n' "$limite"
  exit 0
fi

principale="$(kv_get "$racine/.izanagi/config.env" branch || true)"
[[ -n $principale ]] || exit 0
courante="$(git -C "$racine" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"

# premier_push <remote>: returns 0 if <remote> is a remote of the repository,
# named, and does not have the main branch. A remote-tracking branch says it
# has it. Without one, the remote itself is asked (`git ls-remote`, exit code 2
# when no reference matches): a remote added without a fetch can have the main
# branch already. Any other answer, a network error included, counts as "has it".
premier_push() {
  [[ $1 =~ ^[A-Za-z0-9._-]+$ ]] || return 1
  git -C "$racine" remote get-url "$1" >/dev/null 2>&1 || return 1
  git -C "$racine" rev-parse -q --verify "refs/remotes/$1/$principale" >/dev/null && return 1
  local code=0
  git -C "$racine" ls-remote --exit-code --heads "$1" "refs/heads/$principale" >/dev/null 2>&1 || code=$?
  [[ $code -eq 2 ]]
}
# The remote of a push without a remote word: the current branch's, else origin.
distant_par_defaut() {
  git -C "$racine" config "branch.$courante.remote" 2>/dev/null || echo origin
}
premier=""

# vise_principale <words after `push`>: returns 0 if this push is aimed at the
# main branch. A first push of it (see premier_push) is not, and sets `premier`.
vise_principale() {
  local mot dest tags=0 saute=0 refs=() positionnels=() distant
  for mot in "$@"; do
    if ((saute)); then
      saute=0
      continue
    fi
    case "$mot" in
      --delete | -d) return 1 ;;
      # Every branch goes, the main one with them.
      --all | --mirror | --branches) return 0 ;;
      --tags) tags=1 ;;
      # The remote is given by the option: every word without a dash is a reference.
      --repo=*) positionnels=(depot "${positionnels[@]}") ;;
      -o | --push-option | --receive-pack | --exec) saute=1 ;;
      -*) ;;
      *) positionnels+=("$mot") ;;
    esac
  done
  # The first word without a dash is the remote, the next ones references.
  refs=("${positionnels[@]:1}")
  distant="${positionnels[0]:-$(distant_par_defaut)}"
  if [[ ${#refs[@]} -eq 0 ]]; then
    # `--tags` without a reference only pushes tags.
    ((tags)) && return 1
    [[ $courante == "$principale" ]] || return 1
    if premier_push "$distant"; then
      premier="$distant"
      return 1
    fi
    return 0
  fi
  for mot in "${refs[@]}"; do
    mot="${mot#+}"
    dest="${mot##*:}"
    [[ $dest == refs/tags/* ]] && continue
    dest="${dest#refs/heads/}"
    if [[ $dest == HEAD ]]; then dest="$courante"; fi
    if [[ $dest == "$principale" ]]; then
      if premier_push "$distant"; then
        premier="$distant"
        continue
      fi
      return 0
    fi
  done
  return 1
}

# examine_push <words>: returns 0 if the simple command is a `git … push` aimed at the
# main branch. `push` is the first word without a dash after `git`, once git's
# options and the value of those that take one are skipped.
examine_push() {
  local -a mots=("$@")
  local i=0 n=${#mots[@]}
  while ((i < n)) && [[ ${mots[i]} != git ]]; do i=$((i + 1)); done
  i=$((i + 1))
  while ((i < n)); do
    case "${mots[i]}" in
      -C | -c | --git-dir | --work-tree | --namespace) i=$((i + 2)) ;;
      -*) i=$((i + 1)) ;;
      *) break ;;
    esac
  done
  ((i < n)) && [[ ${mots[i]} == push ]] && vise_principale "${mots[@]:i+1}"
}

if ! commandes_simples "$commande" examine_push; then
  if [[ -n $premier ]]; then
    printf '{"systemMessage": "Izanagi: first push of %s to %s, which does not have it yet: let through."}\n' "$principale" "$premier"
  fi
  exit 0
fi
refus_noter "$racine" push "direct push to $principale"

if [[ $(kv_get "$racine/.izanagi/config.env" hook_push || true) == warn ]]; then
  printf '{"systemMessage": "Izanagi: direct push to %s."}\n' "$principale"
  exit 0
fi
echo "Izanagi: direct push to $principale refused. Go through a PR. To allow it, set hook_push=warn in .izanagi/config.env." >&2
exit 2
