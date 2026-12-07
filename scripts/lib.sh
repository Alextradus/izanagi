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

# plugin_declared <settings.json>: prints `disabled` when the file sets the plugin to false
# (`"izanagi@izanagi": false`), `yes` when it enables it (`true`) and its
# `extraKnownMarketplaces` names `izanagi` too, `no` otherwise (file missing included,
# or enabled without the marketplace). Text search, without a JSON decoder.
plugin_declared() {
  if grep -qE '"izanagi@izanagi"[[:space:]]*:[[:space:]]*false' "$1" 2>/dev/null; then
    echo disabled
  elif grep -qE '"izanagi@izanagi"[[:space:]]*:[[:space:]]*true' "$1" 2>/dev/null &&
    grep -qE '"extraKnownMarketplaces"' "$1" 2>/dev/null &&
    grep -qE '"izanagi"[[:space:]]*:[[:space:]]*{' "$1" 2>/dev/null; then
    echo yes
  else
    echo no
  fi
}

# The security domains of decision 182 of the 0.12 spec, one file each in
# references/security/domains/.
SECURITY_DOMAINS="supply-chain llm-agents auth-sessions data-isolation resource-exhaustion cloud-deployment native-memory"

# security_domain_known <name>: returns 0 when the name is one of SECURITY_DOMAINS.
security_domain_known() {
  [[ " $SECURITY_DOMAINS " == *" $1 "* ]]
}

# security_domains_line <harness.md>: prints the value of the `**Security domains**` line,
# the names separated by commas, without the final dot. Prints nothing when the line or
# the file is missing.
security_domains_line() {
  [[ -f $1 ]] || return 0
  local ligne
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    if [[ $ligne == '- **Security domains**:'* ]]; then
      ligne="${ligne#'- **Security domains**:'}"
      ligne="${ligne# }"
      printf '%s\n' "${ligne%.}"
      return 0
    fi
  done <"$1"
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

# layer_info <stack> <layer>: prints `<folder>|<command>` of a layer for
# harness.md (decision 94), the folder relative to the component. The commands are
# those of the `test-<layer>.sh` fragments. A stack without a template gives
# `to define|to define`.
layer_info() {
  case "$1:$2" in
    rust:unit) printf '%s' 'src|cargo test --workspace --locked --lib --bins, then --doc' ;;
    rust:integration) printf '%s' 'tests|cargo test --workspace --locked --test <name>, for each test outside functional_*' ;;
    rust:functional) printf '%s' "tests/functional_*.rs|cargo test --workspace --locked --features functional --test 'functional_*'" ;;
    typescript:unit) printf '%s' 'src|npm run test:unit' ;;
    typescript:integration) printf '%s' 'tests/integration|npm run test:integration' ;;
    typescript:functional) printf '%s' 'tests/functional|npm run test:functional' ;;
    python:unit) printf '%s' 'tests/unit|uv run pytest tests/unit' ;;
    python:integration) printf '%s' 'tests/integration|uv run pytest tests/integration' ;;
    python:functional) printf '%s' 'tests/functional|uv run pytest tests/functional' ;;
    godot:unit) printf '%s' 'test/unit|godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -gexit' ;;
    godot:integration) printf '%s' 'test/integration|godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/integration -gexit' ;;
    godot:functional) printf '%s' 'test/functional|godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/functional -gexit' ;;
    *) printf '%s' 'to define|to define' ;;
  esac
}

# render_layer <name> <path> <stack> <layer> <declared> [command [folder]]:
# renders a component's layer for the "Test layers" section of harness.md
# (decision 101). Fills `layer_row`, the table row, and `layer_line`, the line
# `- layer: <name> | <layer> | <folder> | <command>`, empty when <declared> is 0.
# The command and the folder, relative to the component, replace the template's
# when they are given.
render_layer() {
  local name="$1" path="$2" stack="$3" layer="$4" declared="$5" info folder command folder_cell command_cell
  info="$(layer_info "$stack" "$layer")"
  folder="${7:-${info%%|*}}"
  command="${6:-${info#*|}}"
  [[ $path != . && $folder != 'to define' ]] && folder="$path/$folder"
  layer_line=""
  if [[ $declared -eq 0 ]]; then
    layer_row="| $name | $layer | not applicable | not applicable |"
    return 0
  fi
  folder_cell='to define'
  [[ $folder == 'to define' ]] || folder_cell="\`$folder\`"
  command_cell='to define'
  [[ $command == 'to define' ]] || command_cell="\`${command//|/\\|}\`"
  layer_row="| $name | $layer | $folder_cell | $command_cell |"
  layer_line="- layer: $name | $layer | $folder | $command"
}

# layers_table <rows>: prints the layers table of harness.md, header included, or
# the sentence that says there are none.
layers_table() {
  if [[ -n $1 ]]; then
    printf '| Component | Layer | Folder | Command |\n| --- | --- | --- | --- |\n%s' "$1"
  else
    printf '%s' "No layer without a component."
  fi
}

# ---- Publication on GitHub, shared by audit.sh and cve.sh (decisions 198, 209) ----
# The caller sets `pub_nom` to its script name: the prefix of the messages. A failure
# exits the script with code 1.

# pub_gh <label> <gh argument>…: runs gh, prints its output. Exits with 1 and
# `<script>: gh failed: <label>` if gh fails; gh's own message stays on the error output.
pub_gh() {
  local etiquette=$1 sortie
  shift
  if ! sortie="$(gh "$@")"; then
    echo "$pub_nom: gh failed: $etiquette" >&2
    exit 1
  fi
  [[ -z $sortie ]] || printf '%s\n' "$sortie"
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

# json_flatten <file>: prints one line `<path>\t<value>` per string, number or
# boolean of a JSON file, in the file's order. The path joins object keys with `.`
# and array indexes as `[n]`: `permissions.allow[0]`, `mcpServers.godot.env.API_KEY`.
# A null, an empty object or an empty array prints nothing. In a value, `\"`, `\\`
# and `\/` are decoded, `\n`, `\r`, `\t`, `\b` and `\f` become a space, and `\uXXXX`
# stays as written. A UTF-8 byte order mark at the start is skipped. Returns 1,
# printing nothing, if the file is not valid JSON.
# Without jq: awk reads the file by recursive descent, one byte at a time (LC_ALL=C:
# the mark is three bytes, and a multibyte character is copied as it is).
json_flatten() {
  [[ -f $1 ]] || return 1
  tr -d '\r' <"$1" | LC_ALL=C awk '
    NR == 1 && substr($0, 1, 3) == "\357\273\277" { $0 = substr($0, 4) }
    { s = s $0 "\n" }
    function blancs() { while (pos <= n && index(" \t\n", substr(s, pos, 1))) pos++ }
    function chaine(   c, r) {
      if (substr(s, pos, 1) != "\"") { mal = 1; return "" }
      pos++; r = ""
      while (pos <= n) {
        c = substr(s, pos, 1)
        if (c == "\"") { pos++; return r }
        if (c == "\\") {
          pos++; c = substr(s, pos, 1)
          if (c == "\"" || c == "\\" || c == "/") r = r c
          else if (index("nrtbf", c) && c != "") r = r " "
          else if (c == "u") r = r "\\u"
          else { mal = 1; return "" }
        } else if (c == "\n") { mal = 1; return "" }
        else if (c == "\t") r = r " "
        else r = r c
        pos++
      }
      mal = 1; return ""
    }
    function valeur(chemin,   c, cle, i, mot) {
      blancs()
      if (pos > n) { mal = 1; return }
      c = substr(s, pos, 1)
      if (c == "{") {
        pos++; blancs()
        if (substr(s, pos, 1) == "}") { pos++; return }
        while (1) {
          blancs(); cle = chaine(); if (mal) return
          blancs(); if (substr(s, pos, 1) != ":") { mal = 1; return }
          pos++
          valeur(chemin == "" ? cle : chemin "." cle); if (mal) return
          blancs(); c = substr(s, pos, 1); pos++
          if (c == "}") return
          if (c != ",") { mal = 1; return }
        }
      }
      if (c == "[") {
        pos++; blancs()
        if (substr(s, pos, 1) == "]") { pos++; return }
        for (i = 0; ; i++) {
          valeur(chemin "[" i "]"); if (mal) return
          blancs(); c = substr(s, pos, 1); pos++
          if (c == "]") return
          if (c != ",") { mal = 1; return }
        }
      }
      if (c == "\"") {
        mot = chaine(); if (mal) return
        sortie = sortie chemin "\t" mot "\n"; return
      }
      # A literal: the match is limited to 64 characters, so a long file is not copied each time.
      if (!match(substr(s, pos, 64), /^(true|false|null|-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?)/)) { mal = 1; return }
      mot = substr(s, pos, RLENGTH); pos += RLENGTH
      if (mot != "null") sortie = sortie chemin "\t" mot "\n"
    }
    END {
      n = length(s); pos = 1; mal = 0; sortie = ""
      valeur("")
      if (!mal) { blancs(); if (pos <= n) mal = 1 }
      if (mal) exit 1
      printf "%s", sortie
    }'
}

# repo_visibility: prints `public` or `private`. An INTERNAL repository counts as private.
repo_visibility() {
  local v
  v="$(pub_gh "repo view" repo view --json visibility --jq .visibility)"
  case "$v" in
    PUBLIC) echo public ;;
    PRIVATE | INTERNAL) echo private ;;
    *)
      echo "$pub_nom: unknown visibility: $v" >&2
      exit 1
      ;;
  esac
}

# publish_advisory <summary> <description file> <severity> [<login>…]: creates a draft
# security advisory of the repository and prints its GHSA id. The logins become its
# collaborators. A 403 prints `<script>: advisory refused: admin role needed`, a 404
# `<script>: advisory refused: security advisories not available on this repository,
# or no admin role`.
publish_advisory() {
  local resume=$1 fichier=$2 severite=$3 nom reponse ghsa login liste="" pub_corps pub_erreur
  shift 3
  nom="$(pub_gh "repo view" repo view --json name --jq .name)"
  pub_corps="$(mktemp)"
  pub_erreur="$(mktemp)"
  printf '{"summary":"%s","description":"%s","severity":"%s","vulnerabilities":[{"package":{"ecosystem":"other","name":"%s"}}]}\n' \
    "$(json_text "$resume")" "$(json_text "$(cat "$fichier")")" \
    "$severite" "$(json_text "$nom")" >"$pub_corps"
  if ! reponse="$(gh api --method POST 'repos/{owner}/{repo}/security-advisories' \
    --input "$pub_corps" --jq .ghsa_id 2>"$pub_erreur")"; then
    cat "$pub_erreur" >&2
    if grep -qE 'HTTP 403' "$pub_erreur"; then
      echo "$pub_nom: advisory refused: admin role needed" >&2
    elif grep -qE 'HTTP 404' "$pub_erreur"; then
      # GitHub answers 404 both where the endpoint does not exist and to a role
      # that may not see it: the message names both causes (#100).
      echo "$pub_nom: advisory refused: security advisories not available on this repository, or no admin role" >&2
    else
      echo "$pub_nom: gh failed: api security-advisories" >&2
    fi
    rm -f "$pub_corps" "$pub_erreur"
    exit 1
  fi
  rm -f "$pub_erreur"
  ghsa=$reponse
  if [[ $# -gt 0 ]]; then
    for login in "$@"; do liste+="${liste:+,}\"$login\""; done
    printf '{"collaborating_users":[%s]}\n' "$liste" >"$pub_corps"
    if ! gh api --method PATCH "repos/{owner}/{repo}/security-advisories/$ghsa" \
      --input "$pub_corps" >/dev/null; then
      rm -f "$pub_corps"
      # The draft exists: its id must reach the caller, which tells the user.
      echo "$pub_nom: gh failed: api security-advisories collaborators; draft $ghsa created without them" >&2
      echo "$ghsa"
      exit 1
    fi
  fi
  rm -f "$pub_corps"
  echo "$ghsa"
}

# ensure_label <name>: creates the label when the repository lacks it. `security` takes
# the colour and description of templates/code/.github/workflows/security.yml.
ensure_label() {
  local noms couleur description
  noms="$(pub_gh "label list" label list --search "$1" --json name --jq '.[].name')"
  grep -qxF "$1" <<<"$noms" && return 0
  case "$1" in
    security) couleur=B60205 description="Failing security check" ;;
    blocking) couleur=D93F0B description="Blocks a milestone closing or a release" ;;
    *) couleur=EDEDED description="" ;;
  esac
  pub_gh "label create" label create "$1" --color "$couleur" --description "$description" >/dev/null
}

# publish_issue <title> <body file> <labels>: creates an issue with the labels (separated
# by commas), each created first when missing, and prints its number. It does not check
# the visibility of the repository: the caller does.
publish_issue() {
  local titre=$1 fichier=$2 etiquette url arguments=() etiquettes=()
  IFS=, read -r -a etiquettes <<<"$3"
  for etiquette in "${etiquettes[@]}"; do
    ensure_label "$etiquette"
    arguments+=(--label "$etiquette")
  done
  url="$(pub_gh "issue create" issue create "${arguments[@]}" --title "$titre" --body-file "$fichier")"
  echo "${url##*/}"
}
