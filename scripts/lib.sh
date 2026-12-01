# shellcheck shell=bash
# Functions shared by Izanagi's scripts and hooks. To be sourced, not run:
#
#   . "$(dirname "$0")/lib.sh"
#
# The files read carry one value per line (`key=value`). They are never loaded
# with `source`: a value can contain spaces and backticks.

izanagi_lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Prints the git root of the current folder. Returns 1 outside a repository.
project_root() {
  git rev-parse --show-toplevel 2>/dev/null
}

# kv_get <file> <key>: prints the value of the last `key=…` line, everything after
# the first `=`. Returns 1, printing nothing, if the key or the file is missing.
kv_get() {
  local fichier=$1 cle=$2 ligne valeur trouve=1
  [[ -f $fichier ]] || return 1
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    [[ -z $ligne || $ligne == \#* ]] && continue
    if [[ $ligne == "$cle="* ]]; then
      valeur="${ligne#*=}"
      trouve=0
    fi
  done <"$fichier"
  [[ $trouve -eq 0 ]] || return 1
  printf '%s\n' "$valeur"
}

# Prints the plugin's version, read in its plugin.json.
plugin_version() {
  sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
    "$izanagi_lib_dir/../.claude-plugin/plugin.json" | head -1
}

# version_lt <a> <b>: returns 0 if version a comes before version b.
version_lt() {
  local a1 a2 a3 b1 b2 b3
  IFS=. read -r a1 a2 a3 <<<"$1"
  IFS=. read -r b1 b2 b3 <<<"$2"
  # `10#`: a number that starts with 0 is read in base ten, not in octal.
  ((10#${a1:-0} != 10#${b1:-0})) && { ((10#${a1:-0} < 10#${b1:-0})); return; }
  ((10#${a2:-0} != 10#${b2:-0})) && { ((10#${a2:-0} < 10#${b2:-0})); return; }
  ((10#${a3:-0} < 10#${b3:-0}))
}

# json_string <text> <key> [newline]: prints the value of the first string
# `"key": "…"` of a JSON text, escapes undone. A newline becomes a space, or the
# `newline` text if it is given.
# Returns 1 if the key is missing. Enough for a hook's input, without a JSON decoder.
json_string() {
  local motif brut resultat="" i=0 c bo saut="${3- }"
  # bo: a backslash. The pattern reads a JSON string, where `bo` followed by a
  # character forms an escape.
  bo=$(printf '%b' '\0134')
  motif='"'"$2"'"[[:space:]]*:[[:space:]]*"(([^"'"$bo"']|'"$bo$bo"'.)*)"'
  [[ $1 =~ $motif ]] || return 1
  brut="${BASH_REMATCH[1]}"
  while ((i < ${#brut})); do
    c="${brut:i:1}"
    if [[ $c == "$bo" ]]; then
      i=$((i + 1))
      c="${brut:i:1}"
      case "$c" in
        n) resultat+="$saut" ;;
        r | t) resultat+=" " ;;
        u) resultat+="${bo}u" ;;
        *) resultat+="$c" ;;
      esac
    else
      resultat+="$c"
    fi
    i=$((i + 1))
  done
  printf '%s\n' "$resultat"
}

# hook_enter <JSON input>: moves into the `cwd` folder of a hook's input, if it
# exists. Otherwise the hook stays in the folder it was started in.
hook_enter() {
  local dossier
  if dossier="$(json_string "$1" cwd)" && [[ -d $dossier ]]; then
    cd "$dossier" || true
  fi
}

# izanagi_root: prints the project's root if it is an Izanagi project, that is a
# git repository whose root contains .izanagi/config.env. Returns 1 otherwise.
izanagi_root() {
  local racine
  racine="$(project_root)" || return 1
  [[ -f $racine/.izanagi/config.env ]] || return 1
  printf '%s\n' "$racine"
}

# commandes_simples <command> <function>: splits a Bash command into simple
# commands and calls `<function> <word>…` for each, with its words. Returns 0 if at
# least one call of the function returned 0, and 1 otherwise: "a command is aimed".
#
# Outside quotes, a space ends a word, and `;`, `&`, `|`, `(`, `)`, the backtick and
# the newline end a simple command. Inside quotes, every character belongs to the
# word: the `;` of a commit message cuts nothing. A backslash at the end of a line
# continues the line. The split expands no variable, alias or `eval`: a command
# built to fool it gets through.
# Time grows with the square of the length: limit the command before the call.
commandes_simples() {
  local commande=$1 fonction=$2 c bo n k=0 mot="" dans_mot=0 guillemet="" vise=1
  local -a mots=()
  bo=$(printf '%b' '\0134')
  n=${#commande}
  while ((k <= n)); do
    if ((k == n)); then
      c=$'\n'
    else
      c="${commande:k:1}"
    fi
    if [[ -n $guillemet ]] && ((k < n)); then
      if [[ $c == "$guillemet" ]]; then
        guillemet=""
      elif [[ $c == "$bo" && $guillemet == '"' ]]; then
        # Inside double quotes, the backslash only escapes $, `, ", itself and the
        # newline. Before another character, it stays in the word.
        case "${commande:k+1:1}" in
          '$' | '`' | '"' | "$bo")
            k=$((k + 1))
            mot+="${commande:k:1}"
            ;;
          $'\n') k=$((k + 1)) ;;
          *) mot+="$c" ;;
        esac
      else
        mot+="$c"
      fi
    else
      case "$c" in
        '"' | "'")
          guillemet="$c"
          dans_mot=1
          ;;
        "$bo")
          k=$((k + 1))
          if [[ ${commande:k:1} != $'\n' ]]; then
            mot+="${commande:k:1}"
            dans_mot=1
          fi
          ;;
        ' ' | $'\t')
          if ((dans_mot)); then mots+=("$mot"); fi
          mot=""
          dans_mot=0
          ;;
        ';' | '&' | '|' | '(' | ')' | '`' | $'\n')
          if ((dans_mot)); then mots+=("$mot"); fi
          mot=""
          dans_mot=0
          if ((${#mots[@]})) && "$fonction" "${mots[@]}"; then vise=0; fi
          mots=()
          ;;
        *)
          mot+="$c"
          dans_mot=1
          ;;
      esac
    fi
    k=$((k + 1))
  done
  return "$vise"
}

# refus_noter <root> <hook> <pattern>: appends to .izanagi/refusals.log the line
# `<UTC date>|<current branch>|<hook>|<pattern>`, which the retrospective reads. The
# `|` of the branch and of the pattern, and the pattern's newlines, become spaces.
# Never fails: a failed write does not change the hook's decision.
refus_noter() {
  local racine=$1 hook=$2 motif=$3 branche
  branche="$(git -C "$racine" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  # git allows `|` in a branch name: it would become a field separator.
  branche="${branche//|/ }"
  motif="${motif//|/ }"
  motif="${motif//$'\n'/ }"
  printf '%s|%s|%s|%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$branche" "$hook" "$motif" \
    >>"$racine/.izanagi/refusals.log" 2>/dev/null || true
}

# regles_deny: prints one per line the `permissions.deny` rules of the template
# templates/core/.claude/settings.json (`Read(.env*)`…).
regles_deny() {
  sed -n 's/^ *"\(\(Read\|Edit\)([^"]*)\)",\{0,1\}$/\1/p' \
    "$izanagi_lib_dir/../templates/core/.claude/settings.json" | tr -d '\r'
}

# regles_deny_absentes <settings.json>: prints the template's rules the file does not
# contain, searched as text between quotes, without a JSON decoder.
# Missing file: all of them.
regles_deny_absentes() {
  local regle
  while IFS= read -r regle; do
    grep -qF "\"$regle\"" "$1" 2>/dev/null || printf '%s\n' "$regle"
  done < <(regles_deny)
}

# json_echappe <text>: prints the text ready to go between quotes in JSON.
json_echappe() {
  local t=$1 bo
  bo=$(printf '%b' '\0134')
  t="${t//"$bo"/"$bo$bo"}"
  t="${t//\"/"$bo"\"}"
  t="${t//$'\n'/ }"
  printf '%s' "$t"
}

# info_couche <stack> <layer>: prints `<folder>|<command>` of a layer for
# harness.md (decision 94), the folder relative to the component. The commands are
# those of the `test-<layer>.sh` fragments. A stack without a template gives
# `à préciser|à préciser`.
info_couche() {
  case "$1:$2" in
    rust:unitaire) printf '%s' 'src|cargo test --workspace --locked --lib --bins, puis --doc' ;;
    rust:integration) printf '%s' 'tests|cargo test --workspace --locked --test <nom>, pour chaque test hors fonctionnel_*' ;;
    rust:fonctionnelle) printf '%s' "tests/fonctionnel_*.rs|cargo test --workspace --locked --features fonctionnel --test 'fonctionnel_*'" ;;
    typescript:unitaire) printf '%s' 'src|npm run test:unitaire' ;;
    typescript:integration) printf '%s' 'tests/integration|npm run test:integration' ;;
    typescript:fonctionnelle) printf '%s' 'tests/fonctionnels|npm run test:fonctionnel' ;;
    python:unitaire) printf '%s' 'tests/unitaires|uv run pytest tests/unitaires' ;;
    python:integration) printf '%s' 'tests/integration|uv run pytest tests/integration' ;;
    python:fonctionnelle) printf '%s' 'tests/fonctionnels|uv run pytest tests/fonctionnels' ;;
    *) printf '%s' 'à préciser|à préciser' ;;
  esac
}

# rendre_couche <name> <path> <stack> <layer> <declared> [command [folder]]:
# renders a component's layer for the "Couches de test" section of harness.md
# (decision 101). Fills `couche_rang`, the table row, and `couche_ligne`, the line
# `- couche : <name> | <layer> | <folder> | <command>`, empty when <declared> is 0.
# The command and the folder, relative to the component, replace the template's
# when they are given.
rendre_couche() {
  local nom="$1" chemin="$2" pile="$3" couche="$4" declaree="$5" info dossier commande libelle cellule_d cellule_c
  info="$(info_couche "$pile" "$couche")"
  dossier="${7:-${info%%|*}}"
  commande="${6:-${info#*|}}"
  [[ $chemin != . && $dossier != 'à préciser' ]] && dossier="$chemin/$dossier"
  libelle="${couche/integration/intégration}"
  couche_ligne=""
  if [[ $declaree -eq 0 ]]; then
    couche_rang="| $nom | $libelle | sans objet | sans objet |"
    return 0
  fi
  cellule_d='à préciser'
  [[ $dossier == 'à préciser' ]] || cellule_d="\`$dossier\`"
  cellule_c='à préciser'
  [[ $commande == 'à préciser' ]] || cellule_c="\`${commande//|/\\|}\`"
  couche_rang="| $nom | $libelle | $cellule_d | $cellule_c |"
  couche_ligne="- couche : $nom | $couche | $dossier | $commande"
}

# tableau_des_couches <rows>: prints the layers table of harness.md, header
# included, or the sentence that says there are none.
tableau_des_couches() {
  if [[ -n $1 ]]; then
    printf '| Composant | Couche | Dossier | Commande |\n| --- | --- | --- | --- |\n%s' "$1"
  else
    printf '%s' "Aucune couche sans composant."
  fi
}
