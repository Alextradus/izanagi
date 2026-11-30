# shellcheck shell=bash
# Fonctions communes aux scripts et aux hooks d'Izanagi. À charger, pas à lancer :
#
#   . "$(dirname "$0")/lib.sh"
#
# Les fichiers lus portent une valeur par ligne (`clé=valeur`). Ils ne se chargent
# jamais avec `source` : une valeur peut contenir des espaces et des accents graves.

izanagi_lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Affiche la racine git du dossier courant. Rend 1 hors d'un dépôt.
project_root() {
  git rev-parse --show-toplevel 2>/dev/null
}

# kv_get <fichier> <clé> : affiche la valeur de la dernière ligne `clé=…`, tout ce
# qui suit le premier `=`. Rend 1, sans rien afficher, si la clé ou le fichier manque.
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

# Affiche la version du plugin, lue dans son plugin.json.
plugin_version() {
  sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
    "$izanagi_lib_dir/../.claude-plugin/plugin.json" | head -1
}

# version_lt <a> <b> : rend 0 si la version a précède la version b.
version_lt() {
  local a1 a2 a3 b1 b2 b3
  IFS=. read -r a1 a2 a3 <<<"$1"
  IFS=. read -r b1 b2 b3 <<<"$2"
  # `10#` : un nombre qui commence par 0 se lit en base dix, pas en octal.
  ((10#${a1:-0} != 10#${b1:-0})) && { ((10#${a1:-0} < 10#${b1:-0})); return; }
  ((10#${a2:-0} != 10#${b2:-0})) && { ((10#${a2:-0} < 10#${b2:-0})); return; }
  ((10#${a3:-0} < 10#${b3:-0}))
}

# json_string <texte> <clé> [saut] : affiche la valeur de la première chaîne
# `"clé": "…"` d'un texte JSON, échappements défaits. Un saut de ligne devient une
# espace, ou le texte `saut` s'il est donné.
# Rend 1 si la clé manque. Suffit pour l'entrée d'un hook, sans décodeur JSON.
json_string() {
  local motif brut resultat="" i=0 c bo saut="${3- }"
  # bo : une barre oblique inverse. Le motif lit une chaîne JSON, où `bo` suivi
  # d'un caractère forme un échappement.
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

# hook_enter <entrée JSON> : se place dans le dossier `cwd` de l'entrée d'un hook,
# s'il existe. Sinon le hook reste dans le dossier où il a été lancé.
hook_enter() {
  local dossier
  if dossier="$(json_string "$1" cwd)" && [[ -d $dossier ]]; then
    cd "$dossier" || true
  fi
}

# izanagi_root : affiche la racine du projet si c'est un projet Izanagi, c'est-à-dire
# un dépôt git dont la racine contient .izanagi/config.env. Rend 1 sinon.
izanagi_root() {
  local racine
  racine="$(project_root)" || return 1
  [[ -f $racine/.izanagi/config.env ]] || return 1
  printf '%s\n' "$racine"
}

# commandes_simples <commande> <fonction> : découpe une commande Bash en commandes
# simples et appelle `<fonction> <mot>…` pour chacune, avec ses mots. Rend 0 si au
# moins un appel de la fonction a rendu 0, et 1 sinon : « une commande est visée ».
#
# Hors guillemets, une espace finit un mot, et `;`, `&`, `|`, `(`, `)`, l'accent grave
# et le saut de ligne finissent une commande simple. Entre guillemets, tout caractère
# appartient au mot : le `;` d'un message de commit ne coupe rien. Une barre oblique
# inverse en fin de ligne continue la ligne. Le découpage ne développe ni variable,
# ni alias, ni `eval` : une commande construite pour le tromper passe.
# Le temps croît avec le carré de la longueur : limite la commande avant l'appel.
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
        # Entre guillemets doubles, la barre n'échappe que $, `, ", elle-même et le
        # saut de ligne. Devant un autre caractère, elle reste dans le mot.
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

# refus_noter <racine> <hook> <motif> : ajoute à .izanagi/refusals.log la ligne
# `<date UTC>|<branche courante>|<hook>|<motif>`, que la rétrospective lit. Les `|` de
# la branche et du motif, et les sauts de ligne du motif, deviennent des espaces. N'échoue jamais : une écriture
# ratée ne change pas la décision du hook.
refus_noter() {
  local racine=$1 hook=$2 motif=$3 branche
  branche="$(git -C "$racine" rev-parse --abbrev-ref HEAD 2>/dev/null || echo inconnue)"
  # git permet `|` dans un nom de branche : il deviendrait un séparateur de champ.
  branche="${branche//|/ }"
  motif="${motif//|/ }"
  motif="${motif//$'\n'/ }"
  printf '%s|%s|%s|%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$branche" "$hook" "$motif" \
    >>"$racine/.izanagi/refusals.log" 2>/dev/null || true
}

# regles_deny : affiche une par ligne les règles `permissions.deny` du gabarit
# templates/core/.claude/settings.json (`Read(.env*)`…).
regles_deny() {
  sed -n 's/^ *"\(\(Read\|Edit\)([^"]*)\)",\{0,1\}$/\1/p' \
    "$izanagi_lib_dir/../templates/core/.claude/settings.json" | tr -d '\r'
}

# regles_deny_absentes <settings.json> : affiche les règles du gabarit que le fichier
# ne contient pas, cherchées comme texte entre guillemets, sans décodeur JSON.
# Fichier absent : toutes.
regles_deny_absentes() {
  local regle
  while IFS= read -r regle; do
    grep -qF "\"$regle\"" "$1" 2>/dev/null || printf '%s\n' "$regle"
  done < <(regles_deny)
}

# json_echappe <texte> : affiche le texte prêt à entrer entre guillemets dans du JSON.
json_echappe() {
  local t=$1 bo
  bo=$(printf '%b' '\0134')
  t="${t//"$bo"/"$bo$bo"}"
  t="${t//\"/"$bo"\"}"
  t="${t//$'\n'/ }"
  printf '%s' "$t"
}

# info_couche <pile> <couche> : affiche `<dossier>|<commande>` d'une couche pour
# harness.md (décision 94), le dossier relatif au composant. Les commandes sont
# celles des fragments `test-<couche>.sh`. Une pile sans gabarit donne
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

# rendre_couche <nom> <chemin> <pile> <couche> <déclarée> [commande [dossier]] :
# rend une couche d'un composant pour la section « Couches de test » de harness.md
# (décision 101). Remplit `couche_rang`, la ligne du tableau, et `couche_ligne`,
# la ligne `- couche : <nom> | <couche> | <dossier> | <commande>`, vide quand
# <déclarée> vaut 0. La commande et le dossier, relatif au composant, remplacent
# ceux du gabarit quand ils sont donnés.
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

# tableau_des_couches <rangs> : affiche le tableau des couches de harness.md, en-tête
# compris, ou la phrase qui dit qu'il n'y en a pas.
tableau_des_couches() {
  if [[ -n $1 ]]; then
    printf '| Composant | Couche | Dossier | Commande |\n| --- | --- | --- | --- |\n%s' "$1"
  else
    printf '%s' "Aucune couche sans composant."
  fi
}
