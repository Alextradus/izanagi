#!/usr/bin/env bash
# Checks the machine of a git repository and, in an Izanagi project, its framework.
#
#   doctor.sh <project>
#
# One line per check: `ok      <check>`, `gap     <check>: <detail>`,
# `warn    <check>: <detail>` or `skip    <check>: <detail>`. Outside an Izanagi
# project (neither .izanagi/config.env nor docs/agents/jalon.md), it runs the
# machine checks, the command of each .mcp.json server and the agent configuration
# (.claude/settings.json, .claude/settings.local.json, .mcp.json; and, as warn lines,
# ~/.claude/settings.json and ~/.claude.json), skips the rest with one
# `skip    framework` line, and writes nothing in the working tree.
# Exits with 0 without a gap, with 1 with at least one gap (a warn line never
# changes the code), and with 2 for a wrong call: no argument, a folder that does
# not exist or that is not in a git repository.
# Runs neither install.sh nor scripts/check.sh, which are long.
set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: doctor.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" 2>/dev/null && pwd)" || {
  echo "doctor.sh: folder not found: $1" >&2
  exit 2
}
# Any git repository is checked (decision 248). Without git on the PATH, the
# `tool git` check reports it.
if command -v git >/dev/null 2>&1 && ! git -C "$cible" rev-parse --git-dir >/dev/null 2>&1; then
  echo "doctor.sh: not in a git repository: $cible" >&2
  exit 2
fi
config="$cible/.izanagi/config.env"
harness=""
izanagi=false
if [[ -f $config || -f $cible/docs/agents/jalon.md ]]; then
  izanagi=true
  harness="$cible/docs/agents/harness.md"
fi

ecarts=0
ok() { echo "ok      $1"; }
ecart() {
  echo "gap     $1: $2"
  ecarts=$((ecarts + 1))
}
# alerte <check> <detail>: a warn line, which never changes the exit code.
alerte() { echo "warn    $1: $2"; }
outil() { # outil <commande>
  if command -v "$1" >/dev/null 2>&1; then ok "tool $1"; else ecart "tool $1" "missing from the PATH"; fi
}

# --- Poste ---
outil git
outil bash
outil gh
if command -v gh >/dev/null 2>&1; then
  if gh auth status >/dev/null 2>&1; then ok "gh logged in"; else ecart "gh logged in" "run gh auth login"; fi
fi

systemes=""
piles=""
if [[ -f $harness ]]; then
  systemes="$(sed -n 's/^- \*\*Target systems\*\*: \(.*\)\.$/\1/p' "$harness" | tr -d '\r')"
  piles="$(sed -n 's/^- component: [^|]*|[^|]*| *\([a-z0-9-]*\) *|.*$/\1/p' "$harness" | sort -u)"
fi
wsl_actif=false
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*)
    if [[ ,$systemes, == *,linux,* ]]; then
      if wsl.exe --exec true >/dev/null 2>&1; then
        ok "wsl"
        wsl_actif=true
      else
        ecart "wsl" "linux is a target and WSL does not answer"
      fi
    fi
    ;;
esac
# The tools check.sh needs: gitleaks for the secret search as soon as there is a
# component, then those of each stack.
outils=()
[[ -n $piles ]] && outils+=(gitleaks)
for pile in $piles; do
  case "$pile" in
    rust) outils+=(cargo) ;;
    typescript) outils+=(node npm) ;;
    python | godot) outils+=(uv) ;;
  esac
done
for o in "${outils[@]}"; do outil "$o"; done
# On Windows with linux as a target, check.sh also runs in WSL (#118): each tool
# must be there too. A path under /mnt/ is a Windows tool, which check.sh removes
# from the WSL PATH: it counts as missing. The WSL copy of check.sh is not a git
# repository and skips the secret search, but check.sh run from WSL on the
# repository itself (/mnt/c/...) runs it: gitleaks is checked too.
if $wsl_actif && [[ ${#outils[@]} -gt 0 ]]; then
  # shellcheck disable=SC2016
  # nvm loads in .bashrc, which `bash -l` does not read: check.sh loads it too.
  chemins_wsl="$(wsl.exe --exec bash -lc '
    if [[ -s $HOME/.nvm/nvm.sh ]]; then . "$HOME/.nvm/nvm.sh" >/dev/null 2>&1; fi
    for t in "$@"; do printf "%s %s\n" "$t" "$(command -v "$t")"; done' _ "${outils[@]}" 2>/dev/null | tr -d '\r')"
  for o in "${outils[@]}"; do
    chemin="$(awk -v t="$o" '$1 == t { print $2; exit }' <<<"$chemins_wsl")"
    if [[ -n $chemin && $chemin != /mnt/* ]]; then
      ok "tool $o (WSL)"
    else
      case "$o" in
        gitleaks) aide="check.sh run from WSL on the repository needs it: download the Linux binary from https://github.com/gitleaks/gitleaks/releases and put it in ~/.local/bin" ;;
        uv) aide="run curl -LsSf https://astral.sh/uv/install.sh | sh in WSL" ;;
        *) aide="install it in WSL" ;;
      esac
      if [[ -n $chemin ]]; then
        ecart "tool $o (WSL)" "only the Windows $o ($chemin), which check.sh does not use in WSL: $aide"
      else
        ecart "tool $o (WSL)" "missing from the WSL PATH: $aide"
      fi
    fi
  done
fi

# --- A game (decision 232): Git LFS, the `tool:` lines of harness.md, and the
# Godot version of each godot component against its .godot-version.
racine_plugin="$(cd "$(dirname "$0")/.." && pwd)"
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*) systeme_ici=windows ;;
  Darwin*) systeme_ici=macos ;;
  *) systeme_ici=linux ;;
esac
# version_conforme <found> <wanted>: <found> starts with <wanted>, then a dot or nothing.
version_conforme() { [[ $1 == "$2" || $1 == "$2".* ]]; }
# godot_conforme <label> <found> <wanted>: the check of one Godot binary.
godot_conforme() {
  if [[ -z $2 ]]; then
    ecart "$1" "missing from the PATH"
  elif [[ $2 == "$3".stable* ]]; then
    ok "$1 $3"
  else
    ecart "$1" "$2 does not match .godot-version $3"
  fi
}
if [[ -f $harness ]] && tr -d '\r' <"$harness" | grep -qxF -- '- **Type**: game.'; then
  if git lfs version >/dev/null 2>&1; then ok "git lfs"; else ecart "git lfs" "missing, install it from https://git-lfs.com"; fi
  while IFS='|' read -r nom version _; do
    nom="$(echo "$nom" | tr -d ' ')"
    version="$(echo "$version" | tr -d ' ')"
    donnees="$racine_plugin/templates/game/tools/$nom.txt"
    if [[ ! $nom =~ ^[a-z0-9-]+$ || ! -f $donnees ]]; then
      ecart "tool $nom" "no sheet in references/tools/"
      continue
    fi
    commande="$(sed -n 's/^command //p' "$donnees" | tr -d '\r')"
    installation="$(sed -n "s/^$systeme_ici //p" "$donnees" | tr -d '\r')"
    if [[ -z $commande ]]; then
      ok "tool $nom (no single command, not checked)"
    elif ! command -v "$commande" >/dev/null 2>&1; then
      ecart "tool $nom" "missing from the PATH, install with $installation"
    else
      trouvee="$("$commande" --version 2>/dev/null | head -1 | grep -oE '[0-9]+(\.[0-9]+)+' | head -1)"
      if version_conforme "$trouvee" "$version"; then
        ok "tool $nom $trouvee"
      else
        ecart "tool $nom" "version ${trouvee:-unknown}, harness.md wants $version, install with $installation"
      fi
    fi
  done < <(tr -d '\r' <"$harness" | sed -n 's/^- tool: *//p')
  while IFS='|' read -r _ chemin pile _; do
    chemin="$(echo "$chemin" | sed 's/^ *//; s/ *$//')"
    [[ $(echo "$pile" | tr -d ' ') == godot ]] || continue
    fichier="$cible/$chemin/.godot-version"
    if [[ ! -f $fichier ]]; then
      ecart "godot" "$chemin/.godot-version missing"
      continue
    fi
    voulue="$(head -1 "$fichier" | tr -d '\r ')"
    trouvee=""
    command -v godot >/dev/null 2>&1 && trouvee="$(godot --version 2>/dev/null | head -1 | tr -d '\r')"
    godot_conforme godot "$trouvee" "$voulue"
    if [[ $systeme_ici == windows && ,$systemes, == *,linux,* ]]; then
      trouvee="$(wsl.exe --exec bash -lc 'godot --version 2>/dev/null | head -1' 2>/dev/null | tr -d '\r')"
      godot_conforme "godot (WSL)" "$trouvee" "$voulue"
    fi
  done < <(tr -d '\r' <"$harness" | sed -n 's/^- component: *//p')
fi

# --- MCP servers of the project's .mcp.json (decision 236): one line per
# server. A local server's "command" must be on the PATH; a remote one (no
# "command") is not checked. Read without jq: awk follows the nesting depth of
# objects and arrays, skips what is inside strings, and prints each server of
# "mcpServers" with its command, separated by a tab.
if [[ -f $cible/.mcp.json ]]; then
  while IFS=$'\t' read -r nom commande; do
    if [[ -z $commande ]]; then
      ok "mcp $nom (remote, not checked)"
    elif command -v "$commande" >/dev/null 2>&1; then
      ok "mcp $nom"
    else
      ecart "mcp $nom" "command $commande missing"
    fi
  done < <(tr -d '\r' <"$cible/.mcp.json" | awk '
    { s = s $0 "\n" }
    END {
      n = length(s); prof = 0; chaine = 0; valeur = 0
      for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (chaine) {
          if (c == "\\") { i++; mot = mot substr(s, i, 1) }
          else if (c == "\"") {
            chaine = 0
            if (valeur) { if (prof == 3 && serveur != "" && cle == "command") commande = mot; valeur = 0 }
            else attente = mot
          } else mot = mot c
        }
        else if (c == "\"") { chaine = 1; mot = "" }
        else if (c == ":") { cle = attente; valeur = 1 }
        else if (c == ",") valeur = 0
        else if (c == "{" || c == "[") {
          prof++
          if (c == "{" && prof == 2) dans = (cle == "mcpServers")
          if (c == "{" && prof == 3 && dans) { serveur = cle; commande = "" }
          valeur = 0
        }
        else if (c == "}" || c == "]") {
          if (c == "}" && prof == 3 && serveur != "") { print serveur "\t" commande; serveur = "" }
          if (c == "}" && prof == 2) dans = 0
          prof--
        }
      }
    }')
fi

# --- The agent configuration (decisions 249 to 251): the permissions, hooks, MCP
# servers and tokens of a Claude Code settings file or .mcp.json, read with
# json_flatten. A project file reports with `gap`, a user file with `warn`.
# Facts read on 2026-12-06:
# - "`Bash(*)` is equivalent to `Bash` and matches all Bash commands."
#   https://code.claude.com/docs/en/permissions
# - Read and Edit patterns: `//path` is absolute from the filesystem root, `~/path`
#   is from the home directory, `/path` is relative to the settings source (the
#   project for project settings), `path` or `./path` is relative to the current
#   directory. On Windows, `C:\Users\alice` is matched as `/c/Users/alice`.
#   https://code.claude.com/docs/en/permissions
# - `bypassPermissions` "Skips permission prompts". https://code.claude.com/docs/en/permissions
# - The `hooks` setting: event name, then an array of matcher groups, each with a
#   `hooks` array of handlers; a handler of `type` `command` has a `command`.
#   https://code.claude.com/docs/en/hooks
# The patterns that count as a gap are those of decision 250.
prefixes_jeton='sk-ant- ghp_ gho_ github_pat_ glpat- xoxb- xoxp- AKIA AIza'
# masque <value>: prints the value, or `a value starting with <prefix>` if it holds
# a token prefix. Every value doctor.sh puts in an agent line goes through it.
masque() {
  local p
  for p in $prefixes_jeton; do
    if [[ $1 == *"$p"* ]]; then
      printf "a value starting with %s" "$p"
      return 0
    fi
  done
  printf "%s" "$1"
}
# A download piped into a shell: `curl … | bash`, `| /bin/bash`, `| sudo -E bash`,
# `| /usr/bin/env bash`. Matched on the command in lower case.
motif_telecharge_sh='(curl|wget)[^|]*\|[[:space:]]*(sudo([[:space:]]+-[^[:space:]]+)*[[:space:]]+)?([^[:space:]]*/)?(env([[:space:]]+-[^[:space:]]+)*[[:space:]]+)?([^[:space:]]*/)?(ba|z|da|k)?sh([[:space:]]|$)'
# PowerShell: a download (iwr, irm, DownloadString…) with iex or Invoke-Expression.
motif_telecharge_ps='(iwr|irm|invoke-webrequest|invoke-restmethod|downloadstring)'
motif_iex='(\|[[:space:]]*iex([^a-z0-9_-]|$)|(^|[^a-z0-9_-])iex[[:space:]]*\(|invoke-expression)'

# version_epinglee <package>: the package names an exact version, `pkg@1.2.3` or
# `pkg==1.2.3`. A scoped npm package keeps its leading `@`.
version_epinglee() {
  [[ $1 =~ ^(@[^/@]+/)?[^@/=]+@[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.+-]+)?$ ]] ||
    [[ $1 =~ ^[A-Za-z0-9._-]+(\[[^]]*\])?==[0-9]+(\.[0-9]+)*([-+._]?[A-Za-z0-9]+)*$ ]]
}

# paquets_non_epingles <command>: prints, one per line, each package that npx,
# bunx, uvx, pnpm dlx or pipx run starts in the command without an exact version.
# The package is the first argument that does not start with `-`, or the value of
# `--from` (uvx), `--spec` (pipx), `--package` or `-p` (npx). The value of an option
# that takes one (`--registry`, `--index-url`…) is skipped. The word after an option the script
# does not know is a value when an exact version follows it, and otherwise is printed
# as `an argument`, never as itself (a token prefix is still hidden by `masque`).
# A local path is not a
# package. A word with `://` is never a package and is never printed: it can hold
# a token. The command is split on spaces and on `;`, `&`, `|`, `(` and `)`;
# quotes are dropped.
paquets_non_epingles() {
  local texte=$1 mot precedent="" lanceur=0 paquet="" ambigu="" flou=0 p
  local -a mots
  texte="${texte//[\"\']/}"
  read -ra mots <<<"${texte//[;&|()]/ ; }"
  for mot in ${mots[@]+"${mots[@]}"} ";"; do
    if [[ $mot == *://* ]]; then
      # A URL: the value of an option is consumed, a URL package is not checked.
      case $lanceur in
        3) lanceur=1 ;;
        1 | 2 | 5) lanceur=0 ;;
        4) lanceur=1 ;;
      esac
      if ((lanceur == 0)) && [[ -n $ambigu ]]; then
        paquet=$ambigu flou=1 ambigu=""
      fi
    elif [[ $mot == ";" ]]; then
      if ((lanceur == 5)); then
        paquet=$ambigu flou=1 ambigu=""
      fi
      lanceur=0
    elif ((lanceur == 4)); then
      # The word after an unknown option: its value, or the package. The next
      # word tells: an exact version after it makes this one a value, unless it holds
      # a token prefix, which is always reported (masked).
      if [[ $mot != -* ]]; then
        ambigu=$mot
        lanceur=5
      fi
    elif ((lanceur == 5)); then
      if [[ $mot != -* ]] && version_epinglee "$mot" && [[ $(masque "$ambigu") == "$ambigu" ]]; then
        lanceur=0
        ambigu=""
      else
        paquet=$ambigu flou=1 ambigu=""
        lanceur=0
      fi
    elif ((lanceur == 2)); then
      paquet=$mot
      lanceur=0
    elif ((lanceur == 3)); then
      lanceur=1
    elif ((lanceur == 1)); then
      case "$mot" in
        # -c and --call run a command string, not a package: the scan stops.
        -c | --call) lanceur=0 ;;
        --from | --spec | --package | -p) lanceur=2 ;;
        --registry | --cache | --userconfig | --prefix | --python | \
          --index | --index-url | --default-index | --extra-index-url | --find-links | -f | \
          --with | --with-requirements | --pip-args | --python-preference | --cache-dir | --config-file) lanceur=3 ;;
        -y | --yes | -q | --quiet | --silent | --no-install | --prefer-offline | --prefer-online | \
          --offline | --no-cache | --refresh | --upgrade | -U | --reinstall | --isolated | \
          --no-config | --no-progress | --native-tls | --locked | --frozen | --fresh | -v | --verbose) ;;
        -w) lanceur=3 ;;
        # --opt=value: the value is attached, the scan goes on.
        --*=*) ;;
        # An unknown option may or may not take a value: state 4 decides.
        -*) lanceur=4 ;;
        *)
          paquet=$mot
          lanceur=0
          ;;
      esac
    else
      case "${precedent##*/} ${mot##*/}" in
        *" npx" | *" npx.cmd" | *" bunx" | *" uvx" | "pnpm dlx" | "pnpm.cmd dlx" | "pipx run") lanceur=1 ;;
      esac
    fi
    if [[ -n $paquet ]]; then
      case "$paquet" in
        . | .. | ./* | ../* | /* | ~* | [A-Za-z]:*) ;;
        *)
          if ((flou)); then
            # Found after an unknown option, so possibly an option's value: it is
            # never printed, unless a token prefix makes masque replace it.
            for p in $prefixes_jeton; do
              [[ $paquet == *"$p"* ]] && { printf '%s\n' "$paquet"; paquet=""; break; }
            done
            # A word that is an exact version of a package is not a gap.
            [[ -n $paquet ]] && ! version_epinglee "$paquet" && printf 'an argument\n'
          else
            version_epinglee "$paquet" || printf '%s\n' "$paquet"
          fi
          ;;
      esac
      paquet="" flou=0
    fi
    precedent=$mot
  done
}

# agent_check <scope> <label> <file>: the checks of one file, nothing if it is
# missing. Scope `project` reports with ecart, scope `user` with alerte. In the
# user's ~/.claude.json, only the paths under `mcpServers.` are read. A token is
# reported only in a project file that git tracks, and never with its value.
agent_check() {
  local portee=$1 etiquette=$2 fichier=$3 signaler=ecart plat suivi=false trouve=0
  local chemin valeur motif prefixe paquet serveur="" commande="" url="" nom_lu champ bas parent serveurs_vus
  [[ -f $fichier ]] || return 0
  [[ $portee == user ]] && signaler=alerte
  if ! plat="$(json_flatten "$fichier")"; then
    "$signaler" "$etiquette" "cannot read it as JSON"
    return 0
  fi
  if [[ $portee == user && ${fichier##*/} == .claude.json ]]; then
    plat="$(grep '^mcpServers\.' <<<"$plat" || true)"
  fi
  # The names of the MCP servers: those with a command, url or type of their own.
  serveurs_vus="$(sed -nE 's/^mcpServers\.(.+)\.(command|url|type)'$'\t''.*/\1/p' <<<"$plat")"
  if [[ $portee == project && -n $(git -C "$cible" ls-files -- "${fichier#"$cible"/}" 2>/dev/null) ]]; then
    suivi=true
  fi
  # signale <detail>: one finding.
  signale() {
    "$signaler" "$etiquette" "$1"
    trouve=1
  }
  # serveur_fin: the checks of the MCP server read so far.
  serveur_fin() {
    [[ -n $serveur ]] || return 0
    while IFS= read -r paquet; do
      [[ -n $paquet ]] && signale "mcpServers.$(masque "$serveur") runs $(masque "$paquet") without a pinned version: pin an exact version"
    done < <(paquets_non_epingles " $commande")
    # Only the scheme and the host are printed: the user part, the path and the
    # query of a URL can hold a token.
    if [[ $url =~ ^[Hh][Tt][Tt][Pp]://([^/?#]*@)?(\[[^]]*\]|[^]/:?#[]+) ]]; then
      local hote=${BASH_REMATCH[2]}
      case "$hote" in
        localhost | 127.0.0.1 | "[::1]") ;;
        *) signale "mcpServers.$(masque "$serveur") url $(masque "http://$hote") is not encrypted: use https://" ;;
      esac
    fi
    serveur=""
    commande=""
    url=""
  }
  while IFS=$'\t' read -r chemin valeur; do
    [[ -n $chemin ]] || continue
    # The paths of one server follow each other in json_flatten's output. A server
    # name can hold dots (`io.github.x/server`, the MCP registry's style): the
    # path is anchored on its fixed end. `N.env.url` or `N.headers.type` is a key
    # of server N when N is a server, and a server named `N.env` otherwise.
    if [[ $chemin =~ ^mcpServers\.(.+)\.(command|args\[[0-9]+\]|url|type)$ ]]; then
      nom_lu=${BASH_REMATCH[1]}
      champ=${BASH_REMATCH[2]}
      parent=""
      [[ $nom_lu =~ ^(.+)\.(env|headers)$ ]] && parent=${BASH_REMATCH[1]}
      if [[ -z $parent || $'\n'$serveurs_vus$'\n' != *$'\n'"$parent"$'\n'* ]]; then
        if [[ $nom_lu != "$serveur" ]]; then
          serveur_fin
          serveur=$nom_lu
        fi
        case "$champ" in
          url) url=$valeur ;;
          type) ;;
          *) commande="$commande $valeur" ;;
        esac
      fi
    fi
    case "$chemin" in
      permissions.allow\[*\])
        case "$valeur" in
          Bash | "Bash(*)" | "Bash(:*)")
            signale "$(masque "$chemin") $(masque "$valeur") allows every command: remove the rule or allow commands one by one"
            ;;
          Edit | Write | "Edit("* | "Write("*)
            motif=""
            [[ $valeur == *"("*")" ]] && motif="${valeur#*\(}" && motif="${motif%\)}"
            if [[ -z $motif || $motif == //* || $motif == "~" || $motif == "~/"* || $motif =~ ^[A-Za-z]: ]]; then
              signale "$(masque "$chemin") $(masque "$valeur") reaches files outside the project: remove the rule or limit it to the project's files"
            fi
            ;;
        esac
        ;;
      permissions.defaultMode)
        [[ $valeur == bypassPermissions ]] &&
          signale "$(masque "$chemin") $valeur skips every permission prompt: set defaultMode to default"
        ;;
      hooks.*.command)
        # PowerShell's iex runs a download only with a download on the line: `iex -S
        # mix` is Elixir.
        bas="$(printf '%s' "$valeur" | tr 'A-Z' 'a-z')"
        if [[ $bas =~ $motif_telecharge_sh ]] ||
          [[ $bas =~ $motif_telecharge_ps && $bas =~ $motif_iex ]]; then
          signale "$(masque "$chemin") downloads and runs a script: download it once, read it and run the local copy"
        fi
        while IFS= read -r paquet; do
          [[ -n $paquet ]] && signale "$(masque "$chemin") runs $(masque "$paquet") without a pinned version: pin an exact version"
        done < <(paquets_non_epingles " $valeur")
        ;;
    esac
    if $suivi && [[ $chemin =~ (^|\.)env\.[^.]+$ ]]; then
      for prefixe in $prefixes_jeton; do
        if [[ $valeur == "$prefixe"* ]]; then
          signale "$(masque "$chemin") holds a token ($prefixe) in a file git tracks: move it out of the tracked file and revoke it"
          break
        fi
      done
    fi
  done <<<"$plat"
  serveur_fin
  [[ $trouve -eq 0 ]] && ok "$etiquette"
  return 0
}

agent_check project "agent project .claude/settings.json" "$cible/.claude/settings.json"
agent_check project "agent project .claude/settings.local.json" "$cible/.claude/settings.local.json"
agent_check project "agent project .mcp.json" "$cible/.mcp.json"
# The user's own files (decision 251): reported with `warn`, never changed. HOME is
# unset in some environments: nothing is read then. The label prints `~/`, not the
# expanded path.
if [[ -n ${HOME:-} ]]; then
  agent_check user "agent user ~/.claude/settings.json" "$HOME/.claude/settings.json"
  agent_check user "agent user ~/.claude.json" "$HOME/.claude.json"
fi

# Playwright browsers and mutation tools. `browser` and `mutation` are read in
# config.env; a missing key means `no`, without a check or a gap.
# Facts read on 2026-11-19:
# - Playwright downloads its browsers into `%USERPROFILE%\AppData\Local\ms-playwright`
#   on Windows, `~/Library/Caches/ms-playwright` on macOS and `~/.cache/ms-playwright`
#   on Linux. https://playwright.dev/docs/browsers
# - `PLAYWRIGHT_BROWSERS_PATH` replaces this folder. https://playwright.dev/docs/browsers
# - The established fact is the cache folder: doctor does not rely on
#   `npx playwright install --dry-run`, which the documentation does not describe.
trim() { # trim <texte> : sans espaces de bord
  local t=$1
  t="${t#"${t%%[![:space:]]*}"}"
  printf '%s' "${t%"${t##*[![:space:]]}"}"
}
cache_present() { # cache_present <folder>: a chromium-* is there (prefix between quotes, so literal: a Windows backslash is not interpreted)
  local d
  for d in "$1"/chromium-*; do [[ -d $d ]] && return 0; done
  return 1
}
couche_fonctionnelle=0
[[ -f $harness ]] && grep -qE '^- layer: [^|]*\| *functional *\|' "$harness" && couche_fonctionnelle=1
if [[ $couche_fonctionnelle -eq 1 && $(kv_get "$config" browser 2>/dev/null || true) == yes ]]; then
  cache_poste="${PLAYWRIGHT_BROWSERS_PATH:-}"
  if [[ -z $cache_poste ]]; then
    case "$(uname -s)" in
      MINGW* | MSYS* | CYGWIN*) cache_poste="${LOCALAPPDATA:-$HOME/AppData/Local}/ms-playwright" ;;
      Darwin) cache_poste="$HOME/Library/Caches/ms-playwright" ;;
      *) cache_poste="$HOME/.cache/ms-playwright" ;;
    esac
  fi
  commande_pw="npx playwright install chromium"
  if cache_present "$cache_poste"; then
    ok "Playwright browsers"
  else
    ecart "Playwright browsers" "missing: $commande_pw"
  fi
  case "$(uname -s)" in
    MINGW* | MSYS* | CYGWIN*)
      if [[ ,$systemes, == *,linux,* ]] && wsl.exe --exec true >/dev/null 2>&1; then
        if wsl.exe --exec sh -c 'ls -d "${PLAYWRIGHT_BROWSERS_PATH:-$HOME/.cache/ms-playwright}"/chromium-* >/dev/null 2>&1'; then
          ok "Playwright browsers (WSL)"
        else
          ecart "Playwright browsers (WSL)" "missing: wsl $commande_pw"
        fi
      fi
      ;;
  esac
fi

if [[ -f $harness && $(kv_get "$config" mutation 2>/dev/null || true) == yes ]]; then
  while IFS='|' read -r nom chemin pile _; do
    nom="$(trim "${nom#- component:}")"
    chemin="$(trim "$chemin")"
    pile="$(trim "$pile")"
    dossier="$cible/$chemin"
    [[ -d $dossier ]] || dossier="$cible"
    case "$pile" in
      rust)
        outil_mut="cargo-mutants"
        install_mut="cargo install cargo-mutants"
        sonde=(cargo mutants --version)
        ;;
      typescript)
        outil_mut="stryker"
        install_mut="npm install --save-dev @stryker-mutator/core @stryker-mutator/vitest-runner"
        sonde=(npx --no-install stryker --version)
        ;;
      python)
        outil_mut="mutmut"
        install_mut="uv add --dev mutmut"
        sonde=(uv run mutmut --version)
        ;;
      *) continue ;;
    esac
    # mutation.sh runs Stryker with `--testRunner vitest`: without the runner's
    # package, in the component or at the root, Stryker fails.
    lanceur=1
    if [[ $pile == typescript && ! -d $dossier/node_modules/@stryker-mutator/vitest-runner && ! -d $cible/node_modules/@stryker-mutator/vitest-runner ]]; then
      lanceur=0
    fi
    if [[ $lanceur -eq 1 ]] && (cd "$dossier" && "${sonde[@]}" >/dev/null 2>&1); then
      ok "$outil_mut ($nom)"
    else
      ecart "$outil_mut" "missing for $nom: $install_mut"
    fi
  done < <(grep -E '^- component: ' "$harness" | tr -d '\r')
fi

# --- Projet ---
if ! $izanagi; then
  echo "skip    framework: not an Izanagi project, /izanagi:init sets it up"
  [[ $ecarts -eq 0 ]]
  exit
fi

if [[ -f $cible/scripts/check.sh ]]; then
  chemin_hooks="$(git -C "$cible" config core.hooksPath 2>/dev/null || true)"
  if [[ $chemin_hooks == .githooks ]]; then
    ok "hook pre-push"
  else
    ecart "hook pre-push" "core.hooksPath is not .githooks: run git config core.hooksPath .githooks"
  fi
fi

if [[ -f $config ]]; then
  manquantes=""
  re_gabarit='^([a-z_]+)=\{\{[a-z_]+\}\}$'
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    [[ $ligne =~ $re_gabarit ]] || continue
    cle="${BASH_REMATCH[1]}"
    # `sensitive_paths` can stay empty: the line only has to exist.
    if [[ $cle == sensitive_paths ]]; then
      kv_get "$config" "$cle" >/dev/null || manquantes+="${manquantes:+, }$cle"
      continue
    fi
    valeur="$(kv_get "$config" "$cle" || true)"
    [[ -n $valeur ]] || manquantes+="${manquantes:+, }$cle"
  done <"$izanagi_lib_dir/../templates/core/.izanagi/config.env"
  if [[ -z $manquantes ]]; then ok "config.env"; else ecart "config.env" "keys missing or empty: $manquantes"; fi

  cadre="$(kv_get "$config" izanagi_version || true)"
  plugin="$(plugin_version)"
  if [[ $cadre == "$plugin" ]]; then
    ok "framework version"
  else
    ecart "framework version" "framework at ${cadre:-unknown}, plugin at $plugin: run /izanagi:upgrade"
  fi

  for cle in hook_push hook_verification; do
    valeur="$(kv_get "$config" "$cle" || true)"
    if [[ $valeur == block ]]; then ok "$cle"; else ecart "$cle" "warning only (${valeur:-missing})"; fi
  done
  valeur="$(kv_get "$config" hook_destructive || true)"
  if [[ $valeur == ask || $valeur == block ]]; then
    ok hook_destructive
  else
    ecart hook_destructive "warning only (${valeur:-missing})"
  fi
else
  ecart "config.env" "missing: run /izanagi:upgrade"
fi

# `permissions.deny` rules of .claude/settings.json, those of the template.
manquantes=""
while IFS= read -r regle; do
  manquantes+="${manquantes:+, }$regle"
done < <(regles_deny_absentes "$cible/.claude/settings.json")
if [[ -z $manquantes ]]; then
  ok permissions
else
  ecart permissions "rules missing from .claude/settings.json: $manquantes"
fi

# `team` is solo or group; a missing key reads as solo.
equipe="$(kv_get "$config" team 2>/dev/null || true)"
equipe="${equipe:-solo}"
if [[ $equipe == solo || $equipe == group ]]; then
  ok team
else
  ecart team "must be solo or group"
fi

# The project declares the plugin in .claude/settings.json (decision 163).
case "$(plugin_declared "$cible/.claude/settings.json")" in
  yes) ok "plugin declared" ;;
  disabled) ecart "plugin declared" ".claude/settings.json sets izanagi@izanagi to false" ;;
  *) ecart "plugin declared" ".claude/settings.json does not declare izanagi@izanagi" ;;
esac

# In group, the user must be able to push to the repository (decision 175).
if [[ $equipe == group ]]; then
  if ! command -v gh >/dev/null 2>&1; then
    ecart "gh write access" "gh is missing from the PATH"
  elif ! gh auth status >/dev/null 2>&1; then
    ecart "gh write access" "gh is not logged in: run gh auth login"
  else
    connecte="$(gh api user --jq .login 2>/dev/null || true)"
    depot_gh="$(cd "$cible" && gh repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null || true)"
    ecriture=""
    [[ -n $depot_gh ]] && ecriture="$(cd "$cible" && gh api "repos/$depot_gh" --jq .permissions.push 2>/dev/null || true)"
    if [[ $ecriture == true ]]; then
      ok "gh write access"
    elif [[ $ecriture == false ]]; then
      ecart "gh write access" "${connecte:-the logged-in user} cannot push to $depot_gh"
    else
      ecart "gh write access" "cannot read the permissions of ${depot_gh:-the repository}"
    fi
  fi
fi

# CI actions pinned by a commit's SHA. A local action (`./…`) or an image
# (`docker://…`) has nothing to pin.
non_epinglees=""
for wf in "$cible"/.github/workflows/*.yml "$cible"/.github/workflows/*.yaml; do
  [[ -f $wf ]] || continue
  while IFS=: read -r num ligne; do
    action="$(sed -E 's/^[[:space:]]*-?[[:space:]]*uses:[[:space:]]*([^[:space:]#]+).*/\1/' <<<"$ligne")"
    [[ $action =~ @[0-9a-f]{40}$ || $action == ./* || $action == docker://* ]] && continue
    non_epinglees+="${non_epinglees:+, }${wf##*/}:$num $action"
  done < <(grep -nE '^[[:space:]]*-?[[:space:]]*uses:' "$wf" | tr -d '\r')
done
if [[ -z $non_epinglees ]]; then
  ok "pinned actions"
else
  ecart "pinned actions" "$non_epinglees"
fi

if [[ -f $harness ]]; then
  contrat="$(bash "$izanagi_lib_dir/check-contract.sh" "$cible" 2>&1 || true)"
  if grep -qE '^contract: (met|no component)' <<<"$contrat"; then
    ok "contract"
  else
    ecart "contract" "$(grep -c '^contract: ' <<<"$contrat") broken rule(s): run check-contract.sh for the detail"
  fi
else
  ecart "contract" "docs/agents/harness.md missing: run /izanagi:upgrade"
fi

# The audit runs stay out of git (decision 202).
if grep -qxF 'audit/' <(tr -d '\r' <"$cible/.izanagi/.gitignore" 2>/dev/null); then
  ok "audit ignored"
else
  ecart "audit ignored" ".izanagi/.gitignore lacks audit/"
fi

# The security domains of harness.md exist (decision 202).
if [[ -f $harness ]]; then
  domaines="$(security_domains_line "$harness")"
  inconnus=""
  reste="$domaines"
  while [[ -n $reste ]]; do
    nom="${reste%%,*}"
    if [[ $reste == *,* ]]; then reste="${reste#*,}"; else reste=""; fi
    nom="${nom// /}"
    [[ -z $nom ]] || security_domain_known "$nom" || inconnus+="${inconnus:+, }$nom"
  done
  if [[ -z $domaines ]]; then
    ecart "security domains" "line missing in docs/agents/harness.md"
  elif [[ -n $inconnus ]]; then
    ecart "security domains" "unknown domain $inconnus"
  else
    ok "security domains"
  fi
fi

# The thresholds of cve.sh (decision 210): cve_score between 0 and 10, cve_epss between
# 0 and 1.
seuils=""
for cle_cve in cve_score:10 cve_epss:1; do
  valeur="$(kv_get "$cible/.izanagi/config.env" "${cle_cve%%:*}" || true)"
  if [[ ! $valeur =~ ^[0-9]+(\.[0-9]+)?$ ]] ||
    ! LC_ALL=C awk -v v="$valeur" -v m="${cle_cve#*:}" 'BEGIN { exit !(v + 0 <= m + 0) }'; then
    seuils+="${seuils:+; }${cle_cve%%:*} must be between 0 and ${cle_cve#*:} (${valeur:-missing})"
  fi
done
if [[ -z $seuils ]]; then ok "cve thresholds"; else ecart "cve thresholds" "$seuils"; fi

# Dependabot alerts enabled (decision 210). The alerts endpoint says when they are
# disabled; `GET repos/{owner}/{repo}/vulnerability-alerts` answers 404 both when they
# are disabled and when the token lacks the admin:repo_hook scope (read on github.com,
# 2026-12-04), so doctor does not rely on it.
if ! command -v gh >/dev/null 2>&1; then
  ecart "dependabot alerts" "gh is missing from the PATH"
elif ! gh auth status >/dev/null 2>&1; then
  ecart "dependabot alerts" "gh is not logged in: run gh auth login"
elif erreur_dep="$(cd "$cible" && gh api 'repos/{owner}/{repo}/dependabot/alerts?per_page=1' 2>&1 >/dev/null)"; then
  ok "dependabot alerts"
elif grep -qi 'disabled' <<<"$erreur_dep"; then
  ecart "dependabot alerts" "disabled, enable them in the repository settings or run gh api -X PUT repos/{owner}/{repo}/vulnerability-alerts"
elif grep -qiE 'no git remotes found|none of the git remotes' <<<"$erreur_dep"; then
  # A project set up without a GitHub repository (#125).
  ecart "dependabot alerts" "no GitHub remote: create the repository (gh repo create), then the alerts can be read"
else
  ecart "dependabot alerts" "cannot read them: $(tr -d '\r' <<<"$erreur_dep" | grep -v '^[[:space:]]*$' | tail -1)"
fi

# Consistency of the state with git: git wins, this check reports the gap.
etat="$cible/.izanagi/state.env"
branche="$(git -C "$cible" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
principale="$(kv_get "$config" branch || true)"
if [[ -f $etat ]]; then
  flux="$(kv_get "$etat" flow || true)"
  nom="$(kv_get "$etat" name || true)"
  plan="$(kv_get "$etat" plan || true)"
  correctif="$(kv_get "$etat" fix || true)"
  re_tranche="^$flux/$nom(-t[0-9]+)?\$"
  if [[ $branche == "$principale" ]]; then
    ecart "state" "state.env on the main branch, which never carries one"
  elif [[ -n $correctif && $branche != "fix/$correctif" ]]; then
    ecart "state" "fix \"$correctif\" left in the state, the current branch is $branche"
  elif [[ -n $correctif ]]; then
    # A fix born from a milestone keeps the milestone's state on its fix/<name> branch.
    ok "state"
  elif [[ ! $branche =~ $re_tranche ]]; then
    ecart "state" "state.env describes the flow $flux \"$nom\", the current branch is $branche"
  elif [[ -n $plan && ! -f $cible/$plan ]]; then
    ecart "state" "the plan $plan does not exist"
  else
    ok "state"
  fi
else
  ok "state"
fi

if [[ -f $cible/docs/agents/jalon.md ]]; then
  ecart "jalon.md" "docs/agents/jalon.md dates from before 0.4: run /izanagi:upgrade"
else
  ok "jalon.md"
fi

[[ $ecarts -eq 0 ]]
