#!/usr/bin/env bash
# Teste les scripts des commandes upgrade, status et doctor, et la passe de mutation :
# scripts/migrations/*.sh, scripts/status.sh, scripts/doctor.sh et scripts/mutation.sh.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
install="$racine/scripts/install.sh"
migration="$racine/scripts/migrations/0.4.0.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echoue() { echo "ÉCHEC : $*" >&2; exit 1; }

# shellcheck source=../scripts/lib.sh
. "$racine/scripts/lib.sh"

depot() { # depot <dossier> : en fait un dépôt git avec un premier commit.
  git -C "$1" init -q -b main
  git -C "$1" config user.email essai@example.invalid
  git -C "$1" config user.name Essai
  git -C "$1" add -A
  git -C "$1" commit -q -m cadre
}

# valeurs_de <projet> : le fichier de valeurs qu'upgrade passe à install.sh, fait
# des clés de config.env.
valeurs_de() {
  grep -vE '^(#|$)' "$1/.izanagi/config.env"
}

# controle_config_08 <cas> <écarts> : config.env d'un projet migré avant la 0.8
# diffère du gabarit par les seules lignes <écarts> (celles du diff, `-` et `+`
# comprises, séparées par des retours à la ligne) : `language` et
# `version_component` (la migration 0.4.0 l'écrit vide, la pose y met le premier
# composant ; une pose d'avant la 0.8 ne les a pas). Lit $sortie, la sortie
# d'install.sh.
controle_config_08() {
  local rap diff_c
  grep -qxF 'different  .izanagi/config.env' <<<"$sortie" || echoue "$1 : config.env : $sortie"
  rap="$(sed -n 's/^report: //p' <<<"$sortie")"
  diff_c="$(grep -E '^[+-]' "$rap/diff/.izanagi/config.env.diff" | grep -vE '^(\+\+\+|---) ' | tr -d '\r')"
  [[ $diff_c == "$2" ]] || echoue "$1 : config.env diffère autrement que prévu : $diff_c"
}

# Système courant, pour `systems` : `check.sh --host` ne lance alors que lui.
case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*) ici=windows ;;
  Darwin*) ici=macos ;;
  *) ici=linux ;;
esac

# poser_actuel <projet> <valeurs> : pose le gabarit actuel sur un projet migré
# jusqu'à la 0.8. La migration 0.10.0 renomme d'abord les clés du projet, puis
# celles du fichier de valeurs (sans y ajouter izanagi_version). Affiche la sortie
# d'install.sh et rend son code.
migration10="$racine/scripts/migrations/0.10.0.sh"
poser_actuel() {
  local conv="$tmp/conv-$RANDOM" garde="$tmp/garde-$RANDOM" code=0
  # Le projet garde ses anciennes clés après la pose : les migrations suivantes
  # de la chaîne les lisent encore.
  mkdir -p "$garde"
  cp -a "$1/.izanagi/." "$garde/"
  bash "$migration10" "$1" >/dev/null
  mkdir -p "$conv/.izanagi"
  cp "$2" "$conv/.izanagi/config.env"
  bash "$migration10" "$conv" >/dev/null
  if grep -q '^izanagi_version=' "$2"; then
    cp "$conv/.izanagi/config.env" "$2"
  else
    grep -v '^izanagi_version=' "$conv/.izanagi/config.env" >"$2"
  fi
  rm -rf "$conv"
  # Les couches et les clés du fichier de valeurs que la section 3 d'upgrade lit
  # dans harness.md, déjà migré en 0.10.
  sed -i -e '/^component=/{s/\bunitaire\b/unit/g;s/\bfonctionnelle\b/functional/g;s/|à préciser$/|to define/;s#tests/unitaires#tests/unit#g}' \
    -e 's/^fonctionnel_projet=/functional_project=/;s/^projet_dossier=/project_folder=/' \
    -e '/^functional_project=/s#tests/fonctionnels#tests/functional#g' "$2"
  "$install" "$1" "$2" || code=$?
  rm -f "$1/.izanagi/refusals.log"
  cp -a "$garde/." "$1/.izanagi/"
  rm -rf "$garde"
  return "$code"
}

# ============ Migration 0.4.0 ============
[[ -f $migration ]] || echoue "scripts/migrations/0.4.0.sh absent"

# --- Projet posé par la 0.3.0 ---
git -C "$racine" cat-file -e 'v0.3.0^{commit}' 2>/dev/null || echoue "tag v0.3.0 absent du dépôt : lance git fetch --tags"
mkdir -p "$tmp/v03" "$tmp/p03"
git -C "$racine" archive v0.3.0 scripts templates | tar -x -C "$tmp/v03"
cat >"$tmp/p03v" <<'FIN'
pile=rust
projet=Essai Rapide
spec=docs/spec.md
lieu_test=dans un terminal
decisions=le §14 de la spec
vault=C:/Vault/essai
FIN
bash "$tmp/v03/scripts/install.sh" "$tmp/p03" "$tmp/p03v" >/dev/null
[[ -f $tmp/p03/docs/agents/jalon.md ]] || echoue "la pose 0.3.0 n'a pas de jalon.md"
depot "$tmp/p03"

sortie="$(bash "$migration" "$tmp/p03")"
grep -qxF 'wrote      .izanagi/config.env' <<<"$sortie" || echoue "migration : config.env non annoncé : $sortie"
grep -qxF 'deleted    docs/agents/jalon.md' <<<"$sortie" || echoue "migration : jalon.md non annoncé : $sortie"
grep -q '^unrecognised' <<<"$sortie" && echoue "migration : ligne unrecognisede sur un gabarit intact : $sortie"
config="$tmp/p03/.izanagi/config.env"
[[ ! -e $tmp/p03/docs/agents/jalon.md ]] || echoue "migration : jalon.md gardé"
[[ $(kv_get "$config" izanagi_version) == 0.4.0 ]] || echoue "migration : izanagi_version"
[[ $(kv_get "$config" projet) == 'Essai Rapide' ]] || echoue "migration : projet : $(kv_get "$config" projet)"
[[ $(kv_get "$config" spec) == docs/spec.md ]] || echoue "migration : spec"
[[ $(kv_get "$config" decisions) == 'le §14 de la spec' ]] || echoue "migration : decisions"
[[ $(kv_get "$config" plans) == docs/plans/ ]] || echoue "migration : plans"
[[ $(kv_get "$config" branche) == main ]] || echoue "migration : branche"
[[ $(kv_get "$config" verification) == scripts/check.sh ]] || echoue "migration : verification"
[[ $(kv_get "$config" test_manuel) == 'cargo install --path . --locked' ]] || echoue "migration : test_manuel : $(kv_get "$config" test_manuel)"
[[ $(kv_get "$config" lieu_test) == 'dans un terminal' ]] || echoue "migration : lieu_test"
[[ $(kv_get "$config" taille_tranche) == '1 500' ]] || echoue "migration : taille_tranche"
[[ $(kv_get "$config" fichier_version) == *Cargo.toml* ]] || echoue "migration : fichier_version"
[[ $(kv_get "$config" vault) == C:/Vault/essai ]] || echoue "migration : vault"
[[ $(kv_get "$config" hook_push) == bloque && $(kv_get "$config" hook_verification) == bloque ]] || echoue "migration : hooks"
[[ $(cat "$tmp/p03/.izanagi/.gitignore") == "$(cat "$racine/templates/core/.izanagi/.gitignore")" ]] || echoue "migration : .izanagi/.gitignore"
[[ $(kv_get "$config" hook_destructif) == demande ]] || echoue "migration : hook_destructif"

# La pose relancée avec ces valeurs trouve le config.env identique au gabarit.
{ echo pile=rust; valeurs_de "$tmp/p03"; } >"$tmp/p03v2"
sortie="$(poser_actuel "$tmp/p03" "$tmp/p03v2")"
controle_config_08 "migration 0.4.0" $'-version_component=\n+version_component=rust'
grep -qxF 'identical  .izanagi/.gitignore' <<<"$sortie" || echoue ".gitignore migré différent du gabarit : $sortie"
# La pose a passé harness.md, check.sh et ci.yml au format 0.10. Les migrations 0.5 à
# 0.8, enchaînées plus bas sur ce projet, lisent le format d'avant : il revient.
git -C "$tmp/p03" checkout -q -- docs/agents/harness.md scripts .github

# Seconde migration : rien à faire, rien de changé.
git -C "$tmp/p03" add -A && git -C "$tmp/p03" commit -q -m migration
sortie="$(bash "$migration" "$tmp/p03")"
[[ $sortie == 'already migrated' ]] || echoue "seconde migration : $sortie"
[[ -z $(git -C "$tmp/p03" status --porcelain) ]] || echoue "seconde migration : fichiers changés"

# ============ Migration 0.5.0 ============
migration05="$racine/scripts/migrations/0.5.0.sh"
[[ -f $migration05 ]] || echoue "scripts/migrations/0.5.0.sh absent"

# Enchaînée après la 0.4.0 sur le projet posé en 0.3.0 : la clé est déjà là, la version monte.
grep -qxF 'chemins_sensibles=' "$config" || echoue "migration 0.4.0 : chemins_sensibles absent ou non vide"
sortie="$(bash "$migration05" "$tmp/p03")"
[[ $sortie == 'wrote      .izanagi/config.env' ]] || echoue "migration 0.5.0 après 0.4.0 : $sortie"
[[ $(kv_get "$config" izanagi_version) == 0.5.0 ]] || echoue "migration 0.5.0 : izanagi_version"
[[ $(kv_get "$config" projet) == 'Essai Rapide' ]] || echoue "migration 0.5.0 a perdu une valeur"
[[ $(bash "$migration05" "$tmp/p03") == 'already migrated' ]] || echoue "migration 0.5.0 relancée"
git -C "$tmp/p03" checkout -q -- .izanagi/config.env

# --- Projet posé par la 0.4.1 ---
git -C "$racine" cat-file -e 'v0.4.1^{commit}' 2>/dev/null || echoue "tag v0.4.1 absent du dépôt : lance git fetch --tags"
mkdir -p "$tmp/v04" "$tmp/p04"
git -C "$racine" archive v0.4.1 scripts templates .claude-plugin | tar -x -C "$tmp/v04"
bash "$tmp/v04/scripts/install.sh" "$tmp/p04" "$tmp/p03v" >/dev/null
grep -q '^chemins_sensibles=' "$tmp/p04/.izanagi/config.env" && echoue "la pose 0.4.1 a déjà chemins_sensibles"
depot "$tmp/p04"
sortie="$(bash "$migration05" "$tmp/p04")"
[[ $sortie == 'wrote      .izanagi/config.env' ]] || echoue "migration 0.5.0 : $sortie"
[[ $(kv_get "$tmp/p04/.izanagi/config.env" izanagi_version) == 0.5.0 ]] || echoue "migration 0.5.0 sur 0.4.1 : izanagi_version"
[[ $(grep -A1 '^taille_tranche=' "$tmp/p04/.izanagi/config.env" | tail -1) == 'chemins_sensibles=' ]] || echoue "migration 0.5.0 : chemins_sensibles mal placé"
# La pose de la 0.5.0, relancée avec ces valeurs, trouve le config.env identique à
# son gabarit. Le gabarit courant porte les clés des versions suivantes.
{ echo pile=rust; valeurs_de "$tmp/p04"; } >"$tmp/p04v"
mkdir -p "$tmp/v05"
git -C "$racine" archive v0.5.0 scripts templates .claude-plugin | tar -x -C "$tmp/v05"
sortie="$(bash "$tmp/v05/scripts/install.sh" "$tmp/p04" "$tmp/p04v")"
grep -qxF 'identique  .izanagi/config.env' <<<"$sortie" || echoue "config.env migré en 0.5 différent du gabarit : $sortie"
[[ $(bash "$migration05" "$tmp/p04") == 'already migrated' ]] || echoue "migration 0.5.0 relancée sur 0.4.1"
# Sans config.env, la migration refuse.
mkdir "$tmp/nu"
code=0; bash "$migration05" "$tmp/nu" >/dev/null 2>&1 || code=$?
[[ $code -eq 2 ]] || echoue "migration 0.5.0 sans config.env : code $code"

# ============ Migration 0.6.0 ============
migration06="$racine/scripts/migrations/0.6.0.sh"
[[ -f $migration06 ]] || echoue "scripts/migrations/0.6.0.sh absent"
# Sur le projet migré en 0.5 : clé, .gitignore et règles permissions.deny.
git -C "$tmp/p04" add -A && git -C "$tmp/p04" commit -q -m "cadre 0.5"
sortie="$(bash "$migration06" "$tmp/p04")"
[[ $sortie == $'wrote      .izanagi/config.env\nwrote      .izanagi/.gitignore\ncreated    .claude/settings.json' ]] || echoue "migration 0.6.0 : $sortie"
config04="$tmp/p04/.izanagi/config.env"
[[ $(kv_get "$config04" izanagi_version) == 0.6.0 ]] || echoue "migration 0.6.0 : izanagi_version"
[[ $(grep -A1 '^hook_verification=' "$config04" | tail -1) == 'hook_destructif=demande' ]] || echoue "migration 0.6.0 : hook_destructif mal placé"
[[ $(kv_get "$config04" projet) == 'Essai Rapide' ]] || echoue "migration 0.6.0 a perdu une valeur"
# La pose courante, relancée avec ces valeurs, trouve ces fichiers identiques au gabarit.
# config.env ne diffère que par les clés de la 0.7, que la migration 0.7.0 ajoutera.
{ echo pile=rust; valeurs_de "$tmp/p04"; } >"$tmp/p04v6"
sortie="$(poser_actuel "$tmp/p04" "$tmp/p04v6")"
for f in .izanagi/.gitignore .claude/settings.json; do
  grep -qxF "identical  $f" <<<"$sortie" || echoue "migration 0.6.0 : $f différent du gabarit : $sortie"
done
rapport06="$(sed -n 's/^report: //p' <<<"$sortie")"
ecarts06="$(grep -E '^[-+][^-+]' "$rapport06/diff/.izanagi/config.env.diff" 2>/dev/null || true)"
[[ $ecarts06 == $'+browser=no\n+mutation=yes\n+mutation_timeout=15\n+language=en\n+version_component=rust' ]] ||
  echoue "migration 0.6.0 : config.env diffère du gabarit hors des clés de la 0.7 : $ecarts06"
[[ $(bash "$migration06" "$tmp/p04") == 'already migrated' ]] || echoue "migration 0.6.0 relancée"

# Un .claude/settings.json du projet, avec d'autres réglages, n'est jamais réécrit.
mkdir -p "$tmp/p06r/.izanagi" "$tmp/p06r/.claude"
printf 'izanagi_version=0.5.0\nhook_push=bloque\nhook_verification=bloque\n' >"$tmp/p06r/.izanagi/config.env"
printf '{\n  "model": "sonnet"\n}\n' >"$tmp/p06r/.claude/settings.json"
# Un .gitignore sans saut de ligne final : le motif ne se colle pas à la dernière ligne.
printf 'journal/*/' >"$tmp/p06r/.izanagi/.gitignore"
avant="$(cat "$tmp/p06r/.claude/settings.json")"
sortie="$(bash "$migration06" "$tmp/p06r")"
grep -qxF 'to merge   .claude/settings.json' <<<"$sortie" || echoue "migration 0.6.0 : settings.json existant : $sortie"
[[ $(cat "$tmp/p06r/.claude/settings.json") == "$avant" ]] || echoue "migration 0.6.0 a réécrit settings.json"
[[ $(cat "$tmp/p06r/.izanagi/.gitignore") == $'journal/*/\nrefus.log' ]] || echoue "migration 0.6.0 : .gitignore sans saut de ligne final : $(cat "$tmp/p06r/.izanagi/.gitignore")"
# Les règles déjà fusionnées : plus rien à signaler.
cp "$racine/templates/core/.claude/settings.json" "$tmp/p06r/.claude/settings.json"
[[ $(bash "$migration06" "$tmp/p06r") == 'already migrated' ]] || echoue "migration 0.6.0 après fusion"

# Enchaînée après la 0.4.0 et la 0.5.0 sur le projet posé en 0.3.0 : la clé est déjà là.
sortie="$(bash "$migration05" "$tmp/p03" >/dev/null; bash "$migration06" "$tmp/p03")"
[[ $(kv_get "$config" izanagi_version) == 0.6.0 ]] || echoue "migration 0.6.0 après 0.5.0 : izanagi_version : $sortie"
[[ $(grep -c '^hook_destructif=' "$config") -eq 1 ]] || echoue "migration 0.6.0 après 0.4.0 : hook_destructif en double"
git -C "$tmp/p03" checkout -q -- .izanagi
rm -rf "$tmp/p03/.claude"
code=0; bash "$migration06" "$tmp/nu" >/dev/null 2>&1 || code=$?
[[ $code -eq 2 ]] || echoue "migration 0.6.0 sans config.env : code $code"

# --- Vault absent ---
mkdir "$tmp/sv"
printf 'pile=rust\nprojet=Essai\nspec=s.md\nlieu_test=ici\n' >"$tmp/svv"
bash "$tmp/v03/scripts/install.sh" "$tmp/sv" "$tmp/svv" >/dev/null
depot "$tmp/sv"
bash "$migration" "$tmp/sv" >/dev/null
[[ $(kv_get "$tmp/sv/.izanagi/config.env" vault) == non ]] || echoue "migration : vault absent"

# --- jalon.md modifié à la main ---
mkdir "$tmp/mod"
bash "$tmp/v03/scripts/install.sh" "$tmp/mod" "$tmp/svv" >/dev/null
echo '- **Budget** : 3 jours.' >>"$tmp/mod/docs/agents/jalon.md"
sed -i 's/^- \*\*Branche principale\*\* : .*/- **Branche principale** : la branche trunk./' "$tmp/mod/docs/agents/jalon.md"
depot "$tmp/mod"
sortie="$(bash "$migration" "$tmp/mod")"
grep -qxF 'unrecognised: - **Budget** : 3 jours.' <<<"$sortie" || echoue "ligne ajoutée non signalée : $sortie"
grep -qxF 'unrecognised: - **Branche principale** : la branche trunk.' <<<"$sortie" || echoue "valeur illisible non signalée : $sortie"
grep -qxF 'to fill: branche' <<<"$sortie" || echoue "clé à compléter non signalée : $sortie"
[[ -f $tmp/mod/docs/agents/jalon.md ]] || echoue "jalon.md supprimé malgré une ligne unrecognisede"
[[ $(kv_get "$tmp/mod/.izanagi/config.env" spec) == s.md ]] || echoue "config.env non écrit malgré les lignes reconnues"

# --- Journaux ---
mkdir "$tmp/jr"
bash "$tmp/v03/scripts/install.sh" "$tmp/jr" "$tmp/svv" >/dev/null
mkdir -p "$tmp/jr/.izanagi/journal" "$tmp/jr/.superpowers/sdd/ancien" "$tmp/jr/.superpowers/sdd/double"
echo '*' >"$tmp/jr/.izanagi/journal/.gitignore"
echo 'journal 0.3' >"$tmp/jr/.izanagi/journal/plan.md"
echo 'Task 1: complete' >"$tmp/jr/.superpowers/sdd/ancien/progress.md"
echo 'ancien' >"$tmp/jr/.superpowers/sdd/double/progress.md"
echo 'nouveau' >"$tmp/jr/.izanagi/journal/double.md"
depot "$tmp/jr"
sortie="$(bash "$migration" "$tmp/jr")"
[[ ! -e $tmp/jr/.izanagi/journal/.gitignore ]] || echoue "journal/.gitignore gardé"
[[ $(cat "$tmp/jr/.izanagi/journal/plan.md") == 'journal 0.3' ]] || echoue "journal 0.3 touché"
[[ $(cat "$tmp/jr/.izanagi/journal/ancien.md") == 'Task 1: complete' ]] || echoue "journal d'avant la 0.3 non déplacé"
[[ ! -e $tmp/jr/.superpowers/sdd/ancien/progress.md ]] || echoue "journal d'avant la 0.3 gardé à son ancien chemin"
grep -qxF 'moved      .superpowers/sdd/ancien/progress.md to .izanagi/journal/ancien.md' <<<"$sortie" || echoue "déplacement non annoncé : $sortie"
[[ $(cat "$tmp/jr/.izanagi/journal/double.md") == nouveau && $(cat "$tmp/jr/.superpowers/sdd/double/progress.md") == ancien ]] || echoue "journal en double écrasé"
grep -qxF 'kept       .superpowers/sdd/double/progress.md: .izanagi/journal/double.md already exists' <<<"$sortie" || echoue "journal en double non signalé : $sortie"

# --- Projet posé par la 0.1.1, migré puis comparé au gabarit ---
if git -C "$racine" cat-file -e '5bb1144^{commit}' 2>/dev/null; then
  mkdir -p "$tmp/v01" "$tmp/p01"
  git -C "$racine" archive 5bb1144 scripts templates | tar -x -C "$tmp/v01"
  printf 'pile=rust\nprojet=Essai\nspec=docs/spec.md\nlieu_test=dans un terminal\n' >"$tmp/p01v0"
  bash "$tmp/v01/scripts/pose.sh" "$tmp/p01" "$tmp/p01v0" >/dev/null
  depot "$tmp/p01"
  attendu="$(cd "$tmp/p01" && git ls-files | sort)"
  sortie="$(bash "$migration" "$tmp/p01")"
  grep -q '^unrecognised' <<<"$sortie" && echoue "0.1.1 : ligne unrecognisede : $sortie"
  [[ ! -e $tmp/p01/docs/agents/jalon.md ]] || echoue "0.1.1 : jalon.md gardé"
  # projet_dossier : le nom avant `-target` dans le check.sh de la 0.1.
  dossier="$(sed -n 's|.*\.cache/\([a-z0-9._-]*\)-target.*|\1|p' "$tmp/p01/scripts/check.sh" | head -1)"
  [[ $dossier == essai ]] || echoue "0.1.1 : projet_dossier lu dans check.sh : $dossier"
  {
    printf 'composant=rust|.|rust|cargo run\nsystemes=linux,windows\ntype=cli\nprojet_dossier=%s\n' "$dossier"
    valeurs_de "$tmp/p01"
  } >"$tmp/p01v"
  sortie="$(poser_actuel "$tmp/p01" "$tmp/p01v")"
  for f in $attendu; do
    case "$f" in
      docs/agents/jalon.md) continue ;;
      # Sans prose ni commentaire : inchangés depuis la 0.1.
      .izanagi/.gitignore) etat=identical ;;
      # Les autres sont passés en anglais en 0.10, ou changés depuis la 0.1.
      *) etat=different ;;
    esac
    grep -qxF "$etat  $f" <<<"$sortie" || echoue "0.1.1 : $f n'est pas $etat : $sortie"
  done
  for f in docs/agents/harness.md AGENTS.md .claude/settings.json .gitleaks.toml .github/dependabot.yml .github/workflows/security.yml docs/standards/rust.md scripts/release-notes.sh .github/workflows/release.yml .github/pull_request_template.md; do
    grep -qxF "created    $f" <<<"$sortie" || echoue "0.1.1 : $f non créé : $sortie"
  done
  [[ $(grep -c '^created' <<<"$sortie") -eq 10 ]] || echoue "0.1.1 : créations en trop : $sortie"
  controle_config_08 "0.1.1" $'-version_component=\n+version_component=rust'
else
  echo "0.1.1 : commit 5bb1144 absent du dépôt, cas sauté"
fi

# ============ Migration 0.7.0 ============
migration07="$racine/scripts/migrations/0.7.0.sh"
[[ -f $migration07 ]] || echoue "scripts/migrations/0.7.0.sh absent"

# controle_harness_08 <cas> : après la 0.8, harness.md d'un projet posé avant elle
# diffère du gabarit par la seule ligne « Déploiement » ; install.sh n'y touche pas.
# Lit $sortie, la sortie d'install.sh.
controle_harness_08() {
  local rap diff_h
  grep -qxF 'different  docs/agents/harness.md' <<<"$sortie" || echoue "$1 : harness.md : $sortie"
  rap="$(sed -n 's/^report: //p' <<<"$sortie")"
  diff_h="$(grep -E '^[+-]' "$rap/diff/docs/agents/harness.md.diff" | grep -vE '^(\+\+\+|---) ' | tr -d '\r')"
  [[ $diff_h == '+- **Deployment**: to define.' ]] || echoue "$1 : harness.md diffère autrement que par la ligne Deployment : $diff_h"
}

# valeurs_upgrade <projet> : le fichier de valeurs que la section 3 d'upgrade écrit,
# fait des clés de config.env et des lignes de harness.md. Le cinquième champ de
# `composant=` vient des lignes `- couche :`, le sixième de la commande unitaire.
# `version_composant` n'est gardé que s'il nomme un composant de harness.md : sinon
# install.sh prend le premier. `deploiement` vient de la ligne « Déploiement ».
valeurs_upgrade() {
  local ligne nom chemin pile lancement couches ancienne vc noms=" "
  valeurs_de "$1" | grep -v '^version_composant='
  while IFS= read -r ligne; do
    ligne="${ligne#- composant : }"
    IFS='|' read -r nom chemin pile lancement <<<"${ligne#- component: }"
    nom="${nom// /}" chemin="${chemin// /}" pile="${pile// /}"
    lancement="${lancement# }"
    couches="$(sed -n -E "s/^- (couche :|layer:) $nom \| ([a-z]*) \|.*/\2/p" "$1/docs/agents/harness.md" | paste -sd, -)"
    # Python et TypeScript : la commande unitaire de harness.md en sixième champ.
    # Jamais pour Rust, dont la colonne commande est une phrase.
    ancienne=""
    if [[ $pile == python || $pile == typescript ]]; then
      ancienne="$(sed -n -E "s/^- (couche :|layer:) $nom \| (unitaire|unit) \| [^|]* \| (.*)$/\3/p" "$1/docs/agents/harness.md" | tr -d '\r')"
      [[ $ancienne == 'à préciser' || $ancienne == 'to define' ]] && ancienne=""
    fi
    printf 'composant=%s|%s|%s|%s|%s|%s\n' "$nom" "$chemin" "$pile" "$lancement" "$couches" "$ancienne"
    noms+="$nom "
  done < <(grep -E '^- (composant :|component:) ' "$1/docs/agents/harness.md" | tr -d '\r')
  vc="$(kv_get "$1/.izanagi/config.env" version_composant || true)"
  if [[ -n $vc && $noms == *" $vc "* ]]; then printf 'version_composant=%s\n' "$vc"; fi
  tr -d '\r' <"$1/docs/agents/harness.md" | sed -n -E 's/^- \*\*(Systèmes cibles\*\* :|Target systems\*\*:) (.*)\.$/systemes=\2/p; s/^- \*\*Type\*\* ?: (.*)\.$/type=\1/p
    s/^- \*\*(Déploiement\*\* :|Deployment\*\*:) `(.*)`\.$/deploiement=\2/p; s/^- \*\*(Déploiement\*\* :|Deployment\*\*:) (à préciser|to define)\.$/deploiement=\2/p'
}

git -C "$racine" cat-file -e 'v0.6.0^{commit}' 2>/dev/null || echoue "tag v0.6.0 absent du dépôt : lance git fetch --tags"
mkdir -p "$tmp/v06"
git -C "$racine" archive v0.6.0 scripts templates .claude-plugin | tar -x -C "$tmp/v06"

# --- Projet Rust posé par la 0.6.0 : unitaire et intégration détectées ---
mkdir -p "$tmp/r06/src" "$tmp/r06/tests/commun"
printf 'composant=outil|.|rust|cargo run\nprojet=Essai\nspec=s.md\nlieu_test=ici\ntype=cli\nsystemes=%s\n' "$ici" >"$tmp/r06v"
bash "$tmp/v06/scripts/install.sh" "$tmp/r06" "$tmp/r06v" >/dev/null
printf 'fn main() {}\n' >"$tmp/r06/src/main.rs"
printf '#[test]\nfn aide() {}\n' >"$tmp/r06/tests/cli.rs"
printf 'pub fn x() {}\n' >"$tmp/r06/tests/commun/mod.rs"
depot "$tmp/r06"
sortie="$(bash "$migration07" "$tmp/r06")"
[[ $sortie == $'wrote      .izanagi/config.env\nwrote      docs/agents/harness.md' ]] || echoue "migration 0.7.0 rust : $sortie"
config_r="$tmp/r06/.izanagi/config.env"
harness_r="$tmp/r06/docs/agents/harness.md"
[[ $(kv_get "$config_r" izanagi_version) == 0.7.0 ]] || echoue "migration 0.7.0 : izanagi_version"
[[ $(kv_get "$config_r" mutation) == oui ]] || echoue "migration 0.7.0 : mutation pour rust : $(kv_get "$config_r" mutation)"
[[ $(kv_get "$config_r" mutation_delai) == 15 ]] || echoue "migration 0.7.0 : mutation_delai"
[[ $(kv_get "$config_r" navigateur) == non ]] || echoue "migration 0.7.0 : navigateur sans Playwright"
[[ $(grep -A3 '^hook_destructif=' "$config_r" | tail -3 | tr '\n' ' ') == 'navigateur=non mutation=oui mutation_delai=15 ' ]] ||
  echoue "migration 0.7.0 : clés mal placées : $(cat "$config_r")"
grep -q 'Couches de test\*\*' "$harness_r" && echoue "migration 0.7.0 : ligne « Couches de test » gardée"
grep -qxF '## Couches de test' "$harness_r" || echoue "migration 0.7.0 : section des couches absente"
grep -qxF -- '- couche : outil | unitaire | src | cargo test --workspace --locked' "$harness_r" || echoue "migration 0.7.0 : couche unitaire : $(cat "$harness_r")"
grep -qxF -- '- couche : outil | integration | tests | cargo test --workspace --locked --test <nom>, pour chaque test hors fonctionnel_*' "$harness_r" ||
  echoue "migration 0.7.0 : couche intégration : $(cat "$harness_r")"
grep -q '^- couche : outil | fonctionnelle' "$harness_r" && echoue "migration 0.7.0 : couche fonctionnelle sans test"
grep -qxF '| outil | fonctionnelle | sans objet | sans objet |' "$harness_r" || echoue "migration 0.7.0 : tableau : $(cat "$harness_r")"
grep -qxF '| outil | unitaire | `src` | `cargo test --workspace --locked` |' "$harness_r" || echoue "migration 0.7.0 : tableau unitaire : $(cat "$harness_r")"
# check.sh et ci.yml ne sont pas écrits par la migration.
[[ -z $(git -C "$tmp/r06" status --porcelain -- scripts .github) ]] || echoue "migration 0.7.0 : check.sh ou ci.yml écrit"
git -C "$tmp/r06" add -A && git -C "$tmp/r06" commit -q -m migration

# La pose d'upgrade : config.env identique, harness.md ne diffère que par la commande
# unitaire, check.sh et ci.yml diffèrent. Repris, ils passent le contrat.
valeurs_upgrade "$tmp/r06" >"$tmp/r06v7"
grep -qxF 'composant=outil|.|rust|cargo run|unitaire,integration|' "$tmp/r06v7" || echoue "upgrade 0.7 : composant : $(cat "$tmp/r06v7")"
sortie="$(poser_actuel "$tmp/r06" "$tmp/r06v7")"
controle_config_08 "migration 0.7.0" $'+language=en\n+version_component=outil'
for f in scripts/check.sh .github/workflows/ci.yml docs/agents/harness.md; do
  grep -qxF "different  $f" <<<"$sortie" || echoue "upgrade 0.7 : $f pas différent : $sortie"
done
rapport07="$(sed -n 's/^report: //p' <<<"$sortie")"
ecarts07="$(grep -E '^[-+][^-+]' "$rapport07/diff/docs/agents/harness.md.diff")"
grep -v ' unit ' <<<"$ecarts07" && echoue "migration 0.7.0 : harness.md diffère hors de la commande unitaire : $ecarts07"
grep -qF -- '--full' "$rapport07/diff/.github/workflows/ci.yml.diff" || echoue "upgrade 0.7 : l'écart de ci.yml ne montre pas --full"
for f in scripts/check.sh .github/workflows/ci.yml docs/agents/harness.md; do
  cp "$rapport07/rendered/$f" "$tmp/r06/$f"
done
sortie="$(bash "$racine/scripts/check-contract.sh" "$tmp/r06" 2>&1)" || echoue "upgrade 0.7 : contrat après la pose : $sortie"

# Relancée : rien à faire, rien de changé.
git -C "$tmp/r06" checkout -q -- scripts .github docs
[[ $(bash "$migration07" "$tmp/r06") == 'already migrated' ]] || echoue "migration 0.7.0 relancée"
[[ -z $(git -C "$tmp/r06" status --porcelain --untracked-files=no) ]] || echoue "migration 0.7.0 relancée : fichiers changés"

# --- Espace de travail Cargo posé par la 0.6.0 : tests dans les membres (#44) ---
# Les tests de crates/*/tests/ comptent comme ceux de tests/. Un test fonctionnel
# d'un membre qui déclare la feature `fonctionnel` est rangé, celui d'un membre
# sans la feature va dans « à ranger ». target/ n'est pas lu.
mkdir -p "$tmp/cw06/crates/coeur/src" "$tmp/cw06/crates/coeur/tests" "$tmp/cw06/crates/cli/src" "$tmp/cw06/crates/cli/tests" \
  "$tmp/cw06/target/debug/build/x/tests"
printf 'composant=outil|.|rust|cargo run\nprojet=Essai\nspec=s.md\nlieu_test=ici\ntype=cli\nsystemes=%s\n' "$ici" >"$tmp/cw06v"
bash "$tmp/v06/scripts/install.sh" "$tmp/cw06" "$tmp/cw06v" >/dev/null
printf '[workspace]\nmembers = ["crates/*"]\nresolver = "2"\n' >"$tmp/cw06/Cargo.toml"
printf '[package]\nname = "coeur"\n\n[features]\nfonctionnel = []\n' >"$tmp/cw06/crates/coeur/Cargo.toml"
printf '[package]\nname = "cli"\n' >"$tmp/cw06/crates/cli/Cargo.toml"
printf 'pub fn x() {}\n' >"$tmp/cw06/crates/coeur/src/lib.rs"
printf 'fn main() {}\n' >"$tmp/cw06/crates/cli/src/main.rs"
printf '#[test]\nfn calcul() {}\n' >"$tmp/cw06/crates/coeur/tests/calcul.rs"
printf '#[test]\nfn parcours() {}\n' >"$tmp/cw06/crates/coeur/tests/fonctionnel_parcours.rs"
printf '#[test]\nfn aide() {}\n' >"$tmp/cw06/crates/cli/tests/fonctionnel_aide.rs"
printf 'fn genere() {}\n' >"$tmp/cw06/target/debug/build/x/tests/genere.rs"
depot "$tmp/cw06"
sortie="$(bash "$migration07" "$tmp/cw06")"
[[ $sortie == $'wrote      .izanagi/config.env\nwrote      docs/agents/harness.md\nto file    crates/cli/tests/fonctionnel_aide.rs' ]] ||
  echoue "migration 0.7.0 espace de travail : $sortie"
harness_cw="$tmp/cw06/docs/agents/harness.md"
grep -qxF -- '- couche : outil | integration | tests | cargo test --workspace --locked --test <nom>, pour chaque test hors fonctionnel_*' "$harness_cw" ||
  echoue "migration 0.7.0 espace de travail : couche intégration : $(cat "$harness_cw")"
grep -q '^- couche : outil | fonctionnelle | ' "$harness_cw" ||
  echoue "migration 0.7.0 espace de travail : couche fonctionnelle : $(cat "$harness_cw")"

# --- Projet Python posé par la 0.6.0, tests à plat ---
mkdir -p "$tmp/y06/src/app" "$tmp/y06/tests/outils"
printf 'composant=app|.|python|\nprojet=Essai\nspec=s.md\nlieu_test=ici\ntest_manuel=uv run app\ntype=library\nsystemes=%s\n' "$ici" >"$tmp/y06v"
bash "$tmp/v06/scripts/install.sh" "$tmp/y06" "$tmp/y06v" >/dev/null
printf 'def somme(a, b):\n    return a + b\n' >"$tmp/y06/src/app/calc.py"
printf 'def test_somme():\n    pass\n' >"$tmp/y06/tests/test_calc.py"
printf 'def test_aide():\n    pass\n' >"$tmp/y06/tests/outils/test_aide.py"
printf 'import pytest\n' >"$tmp/y06/tests/conftest.py"
depot "$tmp/y06"
sortie="$(bash "$migration07" "$tmp/y06")"
[[ $sortie == $'wrote      .izanagi/config.env\nwrote      docs/agents/harness.md\nto file    tests/outils/test_aide.py\nto file    tests/test_calc.py' ]] ||
  echoue "migration 0.7.0 python : $sortie"
harness_y="$tmp/y06/docs/agents/harness.md"
[[ $(grep -c '^- couche : ' "$harness_y") -eq 1 ]] || echoue "migration 0.7.0 python : une seule couche attendue : $(cat "$harness_y")"
grep -qxF -- '- couche : app | unitaire | tests/unitaires | uv run pytest' "$harness_y" || echoue "migration 0.7.0 python : couche unitaire : $(cat "$harness_y")"
[[ $(kv_get "$tmp/y06/.izanagi/config.env" mutation) == oui ]] || echoue "migration 0.7.0 python : mutation"
# Rien n'est déplacé.
[[ -f $tmp/y06/tests/test_calc.py && ! -e $tmp/y06/tests/unitaires ]] || echoue "migration 0.7.0 : un test a été déplacé"
# La pose d'upgrade reprend check.sh et ci.yml. Tant que tests/unitaires/ n'a pas de
# test, l'étape unitaire garde l'ancienne commande du projet (`uv run pytest`), et
# harness.md reste tel que la migration l'a écrit. Des faux uv et gitleaks rendent 0.
valeurs_upgrade "$tmp/y06" >"$tmp/y06v7"
grep -qxF 'composant=app|.|python||unitaire|uv run pytest' "$tmp/y06v7" || echoue "upgrade 0.7 python : composant : $(cat "$tmp/y06v7")"
sortie="$(poser_actuel "$tmp/y06" "$tmp/y06v7")"
controle_harness_08 "upgrade 0.7 python"
rapport07="$(sed -n 's/^report: //p' <<<"$sortie")"
for f in scripts/check.sh .github/workflows/ci.yml; do
  cp "$rapport07/rendered/$f" "$tmp/y06/$f"
done
grep -A1 -F 'echo "-- app: unit"' "$tmp/y06/scripts/check.sh" | grep -qxF '    uv run pytest' ||
  echoue "upgrade 0.7 python : l'étape unitaire ne lance pas l'ancienne commande : $(cat "$tmp/y06/scripts/check.sh")"
grep -qF 'pytest tests/unit' "$tmp/y06/scripts/check.sh" && echoue "upgrade 0.7 python : check.sh lance tests/unit, vide"
sortie="$(bash "$racine/scripts/check-contract.sh" "$tmp/y06" 2>&1)" || echoue "upgrade 0.7 python : contrat après la pose : $sortie"
mkdir -p "$tmp/y06f"
printf '#!/bin/sh\necho "$*" >>"%s/uv.args"\nexit 0\n' "$tmp/y06f" >"$tmp/y06f/uv"
printf '#!/bin/sh\nexit 0\n' >"$tmp/y06f/gitleaks"
chmod +x "$tmp/y06f/uv" "$tmp/y06f/gitleaks"
code=0
sortie="$(cd "$tmp/y06" && PATH="$tmp/y06f:$PATH" bash scripts/check.sh --host --complet 2>&1)" || code=$?
[[ $code -eq 0 ]] || echoue "upgrade 0.7 python : vérification en échec : $sortie"
grep -qxF -- '-- app: unit' <<<"$sortie" || echoue "upgrade 0.7 python : pas d'étape unitaire : $sortie"
grep -qF -- '-- app: integration' <<<"$sortie" && echoue "upgrade 0.7 python : étape d'intégration sans test : $sortie"
grep -qxF 'run pytest' "$tmp/y06f/uv.args" || echoue "upgrade 0.7 python : commande unitaire : $(cat "$tmp/y06f/uv.args")"
git -C "$tmp/y06" checkout -q -- scripts .github
# Une fois un test rangé dans tests/unit/, la pose reprend la commande du gabarit.
mkdir -p "$tmp/y06/tests/unit"
printf 'def test_somme():\n    pass\n' >"$tmp/y06/tests/unit/test_calc.py"
sortie="$(poser_actuel "$tmp/y06" "$tmp/y06v7")"
rapport07="$(sed -n 's/^report: //p' <<<"$sortie")"
grep -A10 -F 'echo "-- app: unit"' "$rapport07/rendered/scripts/check.sh" | grep -qF 'uv run pytest tests/unit' ||
  echoue "upgrade 0.7 python : tests rangés, commande du gabarit absente : $(cat "$rapport07/rendered/scripts/check.sh")"
grep -qxF -- '- layer: app | unit | tests/unit | uv run pytest tests/unit' "$rapport07/rendered/docs/agents/harness.md" ||
  echoue "upgrade 0.7 python : tests rangés, harness.md : $(cat "$rapport07/rendered/docs/agents/harness.md")"
rm -rf "$tmp/y06/tests/unit"

# --- Projet TypeScript posé par la 0.6.0, sans les scripts npm des couches ---
mkdir -p "$tmp/w06/src" "$tmp/w06/tests/integration"
printf 'composant=web|.|typescript|npm run dev\nprojet=Essai\nspec=s.md\nlieu_test=ici\ntest_manuel=npm run dev\ntype=web-frontend\nsystemes=%s\n' "$ici" >"$tmp/w06v"
bash "$tmp/v06/scripts/install.sh" "$tmp/w06" "$tmp/w06v" >/dev/null
printf '{\n  "scripts": {\n    "test": "vitest run"\n  }\n}\n' >"$tmp/w06/package.json"
echo 'x' >"$tmp/w06/src/a.test.ts"
echo 'x' >"$tmp/w06/tests/integration/b.test.ts"
depot "$tmp/w06"
sortie="$(bash "$migration07" "$tmp/w06")"
# Sans script test:integration, le dossier d'intégration ne fait pas une couche : ses tests sont à ranger.
[[ $sortie == $'wrote      .izanagi/config.env\nwrote      docs/agents/harness.md\nto file    tests/integration/b.test.ts' ]] ||
  echoue "migration 0.7.0 typescript 0.6 : $sortie"
grep -qxF -- '- couche : web | unitaire | src | npm test' "$tmp/w06/docs/agents/harness.md" || echoue "migration 0.7.0 typescript 0.6 : $(cat "$tmp/w06/docs/agents/harness.md")"
grep -q '^- couche : web | integration' "$tmp/w06/docs/agents/harness.md" && echoue "migration 0.7.0 typescript 0.6 : intégration sans script npm"
valeurs_upgrade "$tmp/w06" >"$tmp/w06v7"
sortie="$(poser_actuel "$tmp/w06" "$tmp/w06v7")"
rapport07="$(sed -n 's/^report: //p' <<<"$sortie")"
controle_harness_08 "upgrade 0.7 typescript"
grep -A1 -F 'echo "-- web: unit"' "$rapport07/rendered/scripts/check.sh" | grep -qxF '    npm test' ||
  echoue "upgrade 0.7 typescript : l'étape unitaire ne lance pas npm test : $(cat "$rapport07/rendered/scripts/check.sh")"
grep -qF 'test:unit' "$rapport07/rendered/scripts/check.sh" && echoue "upgrade 0.7 typescript : check.sh lance test:unit, absent de package.json"
cp "$rapport07/rendered/scripts/check.sh" "$tmp/w06/scripts/check.sh"
cp "$rapport07/rendered/.github/workflows/ci.yml" "$tmp/w06/.github/workflows/ci.yml"
sortie="$(bash "$racine/scripts/check-contract.sh" "$tmp/w06" 2>&1)" || echoue "upgrade 0.7 typescript : contrat après la pose : $sortie"

# --- Projet à la main : TypeScript avec Playwright, et une pile sans gabarit ---
pt="$tmp/t06"
mkdir -p "$pt/.izanagi" "$pt/docs/agents" "$pt/scripts" "$pt/web/src" "$pt/web/tests/integration" "$pt/web/e2e" \
  "$pt/web/node_modules/x" "$pt/outil/tests/integration"
printf 'izanagi_version=0.6.0\nhook_destructif=demande\nmutation_delai=30\n' >"$pt/.izanagi/config.env"
printf -- '# Harnais\n\n- **Couches de test** : à préciser.\n\n## Composants\n\n- composant : web | web | typescript | npm run dev\n- composant : outil | outil | zig |\n' \
  >"$pt/docs/agents/harness.md"
printf '# --- composant web (typescript) ---\nverifier_web() {\n  (\n    cd "web"\n    echo "-- web : tests"\n    npx vitest run\n  )\n}\n' \
  >"$pt/scripts/check.sh"
printf '{\n  "scripts": {\n    "test:integration": "vitest run --project integration"\n  }\n}\n' >"$pt/web/package.json"
for f in src/a.test.ts tests/integration/b.test.ts e2e/c.spec.ts node_modules/x/d.test.js playwright.config.ts; do
  echo 'x' >"$pt/web/$f"
done
echo 'x' >"$pt/outil/tests/integration/essai.zig"
sortie="$(bash "$migration07" "$pt")"
[[ $sortie == $'wrote      .izanagi/config.env\nwrote      docs/agents/harness.md\nto file    web/e2e/c.spec.ts' ]] || echoue "migration 0.7.0 typescript : $sortie"
[[ $(kv_get "$pt/.izanagi/config.env" navigateur) == oui ]] || echoue "migration 0.7.0 : navigateur avec playwright.config.ts"
[[ $(kv_get "$pt/.izanagi/config.env" mutation) == non ]] || echoue "migration 0.7.0 : mutation avec une pile sans gabarit"
[[ $(kv_get "$pt/.izanagi/config.env" mutation_delai) == 30 ]] || echoue "migration 0.7.0 : mutation_delai du projet écrasé"
[[ $(grep -c '^mutation_delai=' "$pt/.izanagi/config.env") -eq 1 ]] || echoue "migration 0.7.0 : mutation_delai en double"
for l in '- couche : web | unitaire | web/src | npx vitest run' '- couche : web | integration | web/tests/integration | npm run test:integration' \
  '- couche : outil | unitaire | à préciser | à préciser' '- couche : outil | integration | outil/tests/integration | à préciser'; do
  grep -qxF -- "$l" "$pt/docs/agents/harness.md" || echoue "migration 0.7.0 : ligne « $l » absente : $(cat "$pt/docs/agents/harness.md")"
done
[[ $(bash "$migration07" "$pt") == 'already migrated' ]] || echoue "migration 0.7.0 relancée sur le projet à la main"

# --- Enchaînée de la 0.4.0 à la 0.7.0 sur le projet posé en 0.3.0 ---
[[ $(kv_get "$config" mutation) == non ]] || echoue "migration 0.4.0 : mutation devrait valoir non"
sortie="$(bash "$migration05" "$tmp/p03" >/dev/null; bash "$migration06" "$tmp/p03" >/dev/null; bash "$migration07" "$tmp/p03")"
grep -qxF 'wrote      .izanagi/config.env' <<<"$sortie" || echoue "migration 0.7.0 après 0.6.0 : $sortie"
[[ $(kv_get "$config" izanagi_version) == 0.7.0 ]] || echoue "migration 0.7.0 après 0.6.0 : izanagi_version"
[[ $(kv_get "$config" mutation) == oui ]] || echoue "migration 0.7.0 après 0.4.0 : mutation non recalculée"
[[ $(grep -c '^mutation=' "$config") -eq 1 && $(grep -c '^navigateur=' "$config") -eq 1 ]] || echoue "migration 0.7.0 après 0.4.0 : clé en double : $(cat "$config")"
[[ $(kv_get "$config" projet) == 'Essai Rapide' ]] || echoue "migration 0.7.0 a perdu une valeur"
grep -q '^- couche : rust | unitaire | ' "$tmp/p03/docs/agents/harness.md" || echoue "migration 0.7.0 sur 0.3.0 : harness.md : $(cat "$tmp/p03/docs/agents/harness.md")"
git -C "$tmp/p03" checkout -q -- .izanagi docs
rm -rf "$tmp/p03/.claude"

code=0; bash "$migration07" "$tmp/nu" >/dev/null 2>&1 || code=$?
[[ $code -eq 2 ]] || echoue "migration 0.7.0 sans config.env : code $code"

# ============ Migration 0.8.0 ============
migration08="$racine/scripts/migrations/0.8.0.sh"
[[ -f $migration08 ]] || echoue "scripts/migrations/0.8.0.sh absent"
a_preciser08='to define  deployment: write the command in docs/agents/harness.md, then run /izanagi:upgrade again'

git -C "$racine" cat-file -e 'v0.7.0^{commit}' 2>/dev/null || echoue "tag v0.7.0 absent du dépôt : lance git fetch --tags"
mkdir -p "$tmp/v07"
git -C "$racine" archive v0.7.0 scripts templates .claude-plugin | tar -x -C "$tmp/v07"

# pose_upgrade_08 <cas> <projet> : la pose d'upgrade après la migration. config.env et
# harness.md sortent identiques, ci.yml, security.yml et dependabot.yml différents,
# release.yml, release-notes.sh et le template de PR créés, sans CHANGELOG.md.
# Chaque fichier différent est repris du rendu, puis le contrat est respecté.
# Avec un troisième argument, `ancien`, pour un projet posé avant la 0.7 et jamais
# reposé : seul config.env doit sortir identique.
pose_upgrade_08() {
  local rap f
  valeurs_upgrade "$2" >"$tmp/valeurs08"
  sortie="$(poser_actuel "$2" "$tmp/valeurs08")" || echoue "$1 : pose : $sortie"
  grep -qxF "identical  .izanagi/config.env" <<<"$sortie" || echoue "$1 : config.env pas identique : $sortie"
  if [[ ${3:-} != ancien ]]; then
    grep -qxF "identical  docs/agents/harness.md" <<<"$sortie" || echoue "$1 : harness.md pas identique : $(cat "$(sed -n 's/^report: //p' <<<"$sortie")/diff/docs/agents/harness.md.diff" 2>/dev/null)"
    for f in .github/workflows/ci.yml .github/workflows/security.yml .github/dependabot.yml; do
      grep -qxF "different  $f" <<<"$sortie" || echoue "$1 : $f pas différent : $sortie"
    done
    for f in .github/workflows/release.yml scripts/release-notes.sh .github/pull_request_template.md; do
      grep -qxF "created    $f" <<<"$sortie" || echoue "$1 : $f non créé : $sortie"
    done
  fi
  [[ ! -e $2/CHANGELOG.md ]] || echoue "$1 : CHANGELOG.md créé par la pose"
  rap="$(sed -n 's/^report: //p' <<<"$sortie")"
  while IFS= read -r f; do
    cp "$rap/rendered/$f" "$2/$f"
  done < <(sed -n 's/^different  //p' <<<"$sortie")
  sortie="$(bash "$racine/scripts/check-contract.sh" "$2" 2>&1)" || echoue "$1 : contrat après la pose : $sortie"
  [[ $sortie == 'contract: met' ]] || echoue "$1 : contract: $sortie"
}

# --- Projet api posé par la 0.7.0 ---
mkdir -p "$tmp/a07/src"
printf 'composant=serveur|.|rust|cargo run\nprojet=Essai\nspec=s.md\nlieu_test=ici\ntype=api\nsystemes=%s\n' "$ici" >"$tmp/a07v"
bash "$tmp/v07/scripts/install.sh" "$tmp/a07" "$tmp/a07v" >/dev/null
printf 'fn main() {}\n' >"$tmp/a07/src/main.rs"
depot "$tmp/a07"
sortie="$(bash "$migration08" "$tmp/a07")"
[[ $sortie == "wrote      .izanagi/config.env"$'\n'"wrote      docs/agents/harness.md"$'\n'"$a_preciser08" ]] || echoue "migration 0.8.0 api : $sortie"
config_a="$tmp/a07/.izanagi/config.env"
[[ $(kv_get "$config_a" izanagi_version) == 0.8.0 ]] || echoue "migration 0.8.0 : izanagi_version"
[[ $(kv_get "$config_a" langue_publique) == fr ]] || echoue "migration 0.8.0 : langue_publique : $(cat "$config_a")"
[[ $(kv_get "$config_a" version_composant) == serveur ]] || echoue "migration 0.8.0 : version_composant : $(cat "$config_a")"
[[ $(grep -A2 '^mutation_delai=' "$config_a" | tail -2 | tr '\n' ' ') == 'langue_publique=fr version_composant=serveur ' ]] ||
  echoue "migration 0.8.0 : clés mal placées : $(cat "$config_a")"
[[ $(grep -A1 '^- \*\*Test manuel\*\* : ' "$tmp/a07/docs/agents/harness.md" | tail -1) == '- **Déploiement** : à préciser.' ]] ||
  echoue "migration 0.8.0 : ligne Déploiement : $(cat "$tmp/a07/docs/agents/harness.md")"
[[ -z $(git -C "$tmp/a07" status --porcelain -- .github scripts) ]] || echoue "migration 0.8.0 : un workflow ou un script écrit"
git -C "$tmp/a07" add -A && git -C "$tmp/a07" commit -q -m migration

# Relancée : rien à faire, rien de changé.
[[ $(bash "$migration08" "$tmp/a07") == 'already migrated' ]] || echoue "migration 0.8.0 relancée"
[[ -z $(git -C "$tmp/a07" status --porcelain) ]] || echoue "migration 0.8.0 relancée : fichiers changés"

# La pose d'upgrade, puis le contrat.
grep -qxF 'deploiement=à préciser' <(valeurs_upgrade "$tmp/a07") || echoue "upgrade 0.8 : deploiement : $(valeurs_upgrade "$tmp/a07")"
grep -qxF 'langue_publique=fr' <(valeurs_upgrade "$tmp/a07") || echoue "upgrade 0.8 : langue_publique"
grep -qxF 'version_composant=serveur' <(valeurs_upgrade "$tmp/a07") || echoue "upgrade 0.8 : version_composant"
pose_upgrade_08 "upgrade 0.8 api" "$tmp/a07"
[[ ! -e $tmp/a07/.github/workflows/deploy.yml ]] || echoue "upgrade 0.8 : deploy.yml sans commande"

# Une commande de déploiement dans harness.md : la pose crée deploiement.yml. Un
# version_composant qui ne nomme plus de composant est retiré des valeurs.
sed -i 's/^- \*\*Deployment\*\*: to define\.$/- **Deployment**: `.\/deployer.sh "prod"`./' "$tmp/a07/docs/agents/harness.md"
sed -i 's/^version_composant=.*/version_composant=ancien/' "$config_a"
valeurs_upgrade "$tmp/a07" >"$tmp/a07v8"
grep -qxF 'deploiement=./deployer.sh "prod"' "$tmp/a07v8" || echoue "upgrade 0.8 : commande de déploiement : $(cat "$tmp/a07v8")"
grep -q '^version_composant=' "$tmp/a07v8" && echoue "upgrade 0.8 : version_composant inconnu gardé"
sortie="$(poser_actuel "$tmp/a07" "$tmp/a07v8")" || echoue "upgrade 0.8 : pose avec un version_composant inconnu : $sortie"
grep -qxF 'created    .github/workflows/deploy.yml' <<<"$sortie" || echoue "upgrade 0.8 : deploy.yml non créé : $sortie"
grep -qxF 'identical  docs/agents/harness.md' <<<"$sortie" || echoue "upgrade 0.8 : harness.md avec commande : $sortie"
sortie="$(bash "$racine/scripts/check-contract.sh" "$tmp/a07" 2>&1)" || echoue "upgrade 0.8 : contrat avec deploiement.yml : $sortie"

# --- Projet cli posé par la 0.7.0 : pas de déploiement à préciser ---
mkdir -p "$tmp/c07/src"
printf 'composant=outil|.|rust|cargo run\nprojet=Essai\nspec=s.md\nlieu_test=ici\ntype=cli\nsystemes=%s\n' "$ici" >"$tmp/c07v"
bash "$tmp/v07/scripts/install.sh" "$tmp/c07" "$tmp/c07v" >/dev/null
printf 'fn main() {}\n' >"$tmp/c07/src/main.rs"
depot "$tmp/c07"
sortie="$(bash "$migration08" "$tmp/c07")"
[[ $sortie == $'wrote      .izanagi/config.env\nwrote      docs/agents/harness.md' ]] || echoue "migration 0.8.0 cli : $sortie"
grep -qxF -- '- **Déploiement** : à préciser.' "$tmp/c07/docs/agents/harness.md" || echoue "migration 0.8.0 cli : ligne Déploiement absente"
[[ $(bash "$migration08" "$tmp/c07") == 'already migrated' ]] || echoue "migration 0.8.0 cli relancée"

# --- Projet à la main sans composant, langue_publique déjà là ---
mkdir -p "$tmp/m07/.izanagi" "$tmp/m07/docs/agents"
printf 'izanagi_version=0.7.0\nmutation_delai=15\nlangue_publique=en\n' >"$tmp/m07/.izanagi/config.env"
printf -- '# Harnais\n\n- **Type** : web-frontend.\n- **Test manuel** : `npm run dev`.\n\n## Composants\n' >"$tmp/m07/docs/agents/harness.md"
sortie="$(bash "$migration08" "$tmp/m07")"
[[ $sortie == "wrote      .izanagi/config.env"$'\n'"wrote      docs/agents/harness.md"$'\n'"$a_preciser08" ]] || echoue "migration 0.8.0 à la main : $sortie"
[[ $(cat "$tmp/m07/.izanagi/config.env") == $'izanagi_version=0.8.0\nmutation_delai=15\nlangue_publique=en\nversion_composant=' ]] ||
  echoue "migration 0.8.0 à la main : config.env : $(cat "$tmp/m07/.izanagi/config.env")"
[[ $(bash "$migration08" "$tmp/m07") == 'already migrated' ]] || echoue "migration 0.8.0 à la main relancée"

# --- Enchaînée de la 0.4.0 à la 0.8.0 sur le projet posé en 0.3.0 ---
sortie="$(for m in "$migration05" "$migration06" "$migration07"; do bash "$m" "$tmp/p03" >/dev/null; done; bash "$migration08" "$tmp/p03")"
grep -qxF 'wrote      .izanagi/config.env' <<<"$sortie" || echoue "migration 0.8.0 après 0.7.0 : $sortie"
[[ $(kv_get "$config" izanagi_version) == 0.8.0 ]] || echoue "migration 0.8.0 après 0.7.0 : izanagi_version"
[[ $(grep -c '^langue_publique=' "$config") -eq 1 && $(grep -c '^version_composant=' "$config") -eq 1 ]] ||
  echoue "migration 0.8.0 après 0.4.0 : clé en double : $(cat "$config")"
[[ $(kv_get "$config" version_composant) == rust ]] || echoue "migration 0.8.0 après 0.4.0 : version_composant : $(cat "$config")"
[[ $(kv_get "$config" projet) == 'Essai Rapide' ]] || echoue "migration 0.8.0 a perdu une valeur"
grep -qxF -- '- **Déploiement** : à préciser.' "$tmp/p03/docs/agents/harness.md" || echoue "migration 0.8.0 sur 0.3.0 : ligne Déploiement"
pose_upgrade_08 "upgrade 0.8 depuis 0.3" "$tmp/p03" ancien
git -C "$tmp/p03" checkout -q -- .
git -C "$tmp/p03" clean -qfd
rm -rf "$tmp/p03/.claude"

code=0; bash "$migration08" "$tmp/nu" >/dev/null 2>&1 || code=$?
[[ $code -eq 2 ]] || echoue "migration 0.8.0 sans config.env : code $code"

# ============ Migration 0.10.0 ============
migration10="$racine/scripts/migrations/0.10.0.sh"
[[ -f $migration10 ]] || echoue "scripts/migrations/0.10.0.sh absent"

# --- Projet en 0.9 : anciennes clés, valeurs de l'utilisateur, refus.log ---
mkdir -p "$tmp/p09/.izanagi"
cat >"$tmp/p09/.izanagi/config.env" <<'FIN'
# Réglages de ce projet.
izanagi_version=0.9.0
projet=Essai
branche=trunk
test_manuel=cargo run -- --oui
lieu_test=dans un terminal
taille_tranche=1 500
chemins_sensibles=src/auth/*, db/*
fichier_version=`version` du Cargo.toml
vault=non
hook_push=bloque
hook_verification=avertit
hook_destructif=demande
navigateur=oui
mutation=non
mutation_delai=15
langue_publique=fr
version_composant=cli
deploiement=./deploy.sh non
hors_revue=`docs/plans/`
systemes=linux,windows
FIN
printf 'journal/*/\nrefus.log\n' >"$tmp/p09/.izanagi/.gitignore"
printf '2026-11-28T16:18:57Z|main|destructive|rm -rf x\n' >"$tmp/p09/.izanagi/refus.log"
mkdir -p "$tmp/p09/docs/agents"
cat >"$tmp/p09/docs/agents/harness.md" <<'FIN'
# Harnais de test

- **Type** : cli.
- **Systèmes cibles** : linux,windows.
- **Test manuel** : `cargo run`.
- **Déploiement** : à préciser.

## Composants

| Nom | Chemin | Pile | Lancement |
| --- | --- | --- | --- |
| cli | `.` | rust | `cargo run` |
| api | `api` | python |  |

- composant : cli | . | rust | cargo run
- composant : api | api | python |

## Couches de test

`scripts/check.sh --complet` lance en plus les couches fonctionnelles.

| Composant | Couche | Dossier | Commande |
| --- | --- | --- | --- |
| cli | unitaire | `src` | `cargo test --workspace --locked --lib --bins, puis --doc` |
| cli | intégration | sans objet | sans objet |
| cli | fonctionnelle | `tests/fonctionnel_*.rs` | `cargo test --workspace --locked --features fonctionnel --test 'fonctionnel_*'` |
| api | unitaire | `api/tests/unitaires` | `uv run pytest tests/unitaires` |
| api | intégration | sans objet | sans objet |
| api | fonctionnelle | `api/tests/fonctionnels` | à préciser |

- couche : cli | unitaire | src | cargo test --workspace --locked --lib --bins, puis --doc
- couche : cli | fonctionnelle | tests/fonctionnel_*.rs | cargo test --workspace --locked --features fonctionnel --test 'fonctionnel_*'
- couche : api | unitaire | api/tests/unitaires | uv run pytest tests/unitaires
- couche : api | fonctionnelle | api/tests/fonctionnels | à préciser
FIN
mkdir -p "$tmp/p09/docs/standards"
printf '%s\n' 'Règles du plugin : `references/langages/rust.md` d'"'"'Izanagi.' '' '`Écarte : R<n>, parce que <raison>`' '' '## Règles du projet' '' 'Écarte : R2, parce que le binaire est petit' '' '## À proposer au plugin' >"$tmp/p09/docs/standards/rust.md"
mkdir -p "$tmp/p09/tests" "$tmp/p09/api/tests/unitaires" "$tmp/p09/api/tests/fonctionnels" "$tmp/p09/api/tests/unit" "$tmp/p09/scripts" "$tmp/p09/.github/workflows" "$tmp/p09/web"
printf '[features]\nfonctionnel = []\n\n[[test]]\nname = "fonctionnel_aide"\npath = "tests/fonctionnel_aide.rs"\nrequired-features = ["fonctionnel"]\n' >"$tmp/p09/Cargo.toml"
printf '#![cfg(feature = "fonctionnel")]\n' >"$tmp/p09/tests/fonctionnel_aide.rs"
printf 'def test_a():\n    pass\n' >"$tmp/p09/api/tests/unitaires/test_a.py"
printf 'def test_b():\n    pass\n' >"$tmp/p09/api/tests/fonctionnels/test_b.py"
printf '{"scripts": {"test:unitaire": "vitest run --project unitaire", "test:fonctionnel": "vitest run --project fonctionnel"}}\n' >"$tmp/p09/web/package.json"
printf "export default { test: { projects: [{ test: { name: 'unitaire' } }, { test: { name: \"fonctionnel\", include: ['tests/fonctionnels/**'] } }] } }\n" >"$tmp/p09/web/vitest.config.ts"
printf '%s\n' '#!/usr/bin/env bash' '# --- composant cli (rust) ---' '    --complet) complet=true ;;' '    echo "-- cli : unitaire"' '    echo "-- cli : fonctionnelle"' '    cargo test --features fonctionnel --test '"'"'fonctionnel_*'"'"'' \
  '    if [[ ${IZANAGI_NAVIGATEUR:-} == non ]]; then' '    if [[ ${IZANAGI_COUVERTURE:-} == 1 ]]; then' '    echo "-- projet : fonctionnelle"' >"$tmp/p09/scripts/check.sh"
chmod +x "$tmp/p09/scripts/check.sh"
printf '%s\n' 'jobs:' '  check:' '        env:' "          IZANAGI_NAVIGATEUR: \${{ matrix.os == 'ubuntu-latest' && 'oui' || 'non' }}" '        run: IZANAGI_COUVERTURE=1 bash scripts/check.sh --host --full' '  analyse:' '    name: analyse statique' >"$tmp/p09/.github/workflows/ci.yml"
printf '%s\n' 'jobs:' '  analyse:' '  issue:' '    needs: [secrets, audit, analyse]' '          ANALYSE: ${{ needs.analyse.result }}' >"$tmp/p09/.github/workflows/securite.yml"
printf '%s\n' 'jobs:' '      - run: bash scripts/notes-de-version.sh "$VERSION" >notes.md' >"$tmp/p09/.github/workflows/release.yml"
printf '#!/usr/bin/env bash\n' >"$tmp/p09/scripts/notes-de-version.sh"
depot "$tmp/p09"

sortie="$(bash "$migration10" "$tmp/p09")"
attendu_sortie10='wrote      .izanagi/config.env
renamed    .izanagi/refus.log to .izanagi/refusals.log
wrote      .izanagi/.gitignore
moved      api/tests/fonctionnels to api/tests/functional
to merge   api/tests/unitaires into api/tests/unit
moved      tests/fonctionnel_aide.rs to tests/functional_aide.rs
wrote      tests/functional_aide.rs
wrote      Cargo.toml
wrote      web/package.json
wrote      web/vitest.config.ts
moved      .github/workflows/securite.yml to .github/workflows/security.yml
moved      scripts/notes-de-version.sh to scripts/release-notes.sh
wrote      scripts/check.sh
wrote      .github/workflows/ci.yml
wrote      .github/workflows/release.yml
wrote      .github/workflows/security.yml
wrote      docs/agents/harness.md
wrote      docs/standards/rust.md'
[[ $sortie == "$attendu_sortie10" ]] || echoue "migration 0.10.0 : sortie : $sortie"
attendu10='# Réglages de ce projet.
izanagi_version=0.10.0
project=Essai
branch=trunk
manual_test=cargo run -- --oui
test_location=dans un terminal
slice_size=1 500
sensitive_paths=src/auth/*, db/*
version_file=`version` du Cargo.toml
vault=no
hook_push=block
hook_verification=warn
hook_destructive=ask
browser=yes
mutation=no
mutation_timeout=15
language=fr
version_component=cli
deployment=./deploy.sh non
review_excluded=`docs/plans/`
systems=linux,windows'
[[ $(cat "$tmp/p09/.izanagi/config.env") == "$attendu10" ]] || echoue "migration 0.10.0 : config.env : $(cat "$tmp/p09/.izanagi/config.env")"
grep -qF '`scripts/check.sh --full` lance' "$tmp/p09/docs/agents/harness.md" || echoue "migration 0.10.0 : harness.md garde --complet"
attendu_harness10='# Test harness

- **Type**: cli.
- **Target systems**: linux,windows.
- **Manual test**: `cargo run`.
- **Deployment**: to define.

## Components

| Name | Path | Stack | Launch |
| --- | --- | --- | --- |
| cli | `.` | rust | `cargo run` |
| api | `api` | python |  |

- component: cli | . | rust | cargo run
- component: api | api | python |

## Test layers

`scripts/check.sh --full` lance en plus les couches fonctionnelles.

| Component | Layer | Folder | Command |
| --- | --- | --- | --- |
| cli | unit | `src` | `cargo test --workspace --locked --lib --bins, then --doc` |
| cli | integration | not applicable | not applicable |
| cli | functional | `tests/functional_*.rs` | `cargo test --workspace --locked --features functional --test '"'"'functional_*'"'"'` |
| api | unit | `api/tests/unit` | `uv run pytest tests/unit` |
| api | integration | not applicable | not applicable |
| api | functional | `api/tests/functional` | to define |

- layer: cli | unit | src | cargo test --workspace --locked --lib --bins, then --doc
- layer: cli | functional | tests/functional_*.rs | cargo test --workspace --locked --features functional --test '"'"'functional_*'"'"'
- layer: api | unit | api/tests/unit | uv run pytest tests/unit
- layer: api | functional | api/tests/functional | to define'
[[ $(cat "$tmp/p09/docs/agents/harness.md") == "$attendu_harness10" ]] || echoue "migration 0.10.0 : harness.md : $(cat "$tmp/p09/docs/agents/harness.md")"
[[ $(cat "$tmp/p09/docs/standards/rust.md") == 'Règles du plugin : `references/languages/rust.md` d'"'"'Izanagi.

`Exclude: R<n>, because <raison>`

## Project rules

Exclude: R2, because le binaire est petit

## For the plugin' ]] || echoue "migration 0.10.0 : docs/standards : $(cat "$tmp/p09/docs/standards/rust.md")"
[[ $(cat "$tmp/p09/Cargo.toml") == $'[features]\nfunctional = []\n\n[[test]]\nname = "functional_aide"\npath = "tests/functional_aide.rs"\nrequired-features = ["functional"]' ]] ||
  echoue "migration 0.10.0 : Cargo.toml : $(cat "$tmp/p09/Cargo.toml")"
[[ $(cat "$tmp/p09/tests/functional_aide.rs") == '#![cfg(feature = "functional")]' ]] || echoue "migration 0.10.0 : test fonctionnel Rust : $(cat "$tmp/p09/tests/functional_aide.rs")"
[[ -f $tmp/p09/api/tests/functional/test_b.py && -f $tmp/p09/api/tests/unitaires/test_a.py ]] || echoue "migration 0.10.0 : dossiers de test Python"
[[ $(cat "$tmp/p09/web/package.json") == '{"scripts": {"test:unit": "vitest run --project unit", "test:functional": "vitest run --project functional"}}' ]] ||
  echoue "migration 0.10.0 : package.json : $(cat "$tmp/p09/web/package.json")"
[[ $(cat "$tmp/p09/web/vitest.config.ts") == "export default { test: { projects: [{ test: { name: 'unit' } }, { test: { name: \"functional\", include: ['tests/functional/**'] } }] } }" ]] ||
  echoue "migration 0.10.0 : vitest.config.ts : $(cat "$tmp/p09/web/vitest.config.ts")"
attendu_check10='#!/usr/bin/env bash
# --- component cli (rust) ---
    --complet | --full) complet=true ;;
    echo "-- cli: unit"
    echo "-- cli: functional"
    cargo test --features functional --test '"'"'functional_*'"'"'
    if [[ ${IZANAGI_BROWSER:-} == no ]]; then
    if [[ ${IZANAGI_COVERAGE:-} == 1 ]]; then
    echo "-- project: functional"'
[[ $(cat "$tmp/p09/scripts/check.sh") == "$attendu_check10" ]] || echoue "migration 0.10.0 : check.sh : $(cat "$tmp/p09/scripts/check.sh")"
[[ -x $tmp/p09/scripts/check.sh ]] || echoue "migration 0.10.0 : check.sh n'est plus exécutable"
grep -qxF "          IZANAGI_BROWSER: \${{ matrix.os == 'ubuntu-latest' && 'yes' || 'no' }}" "$tmp/p09/.github/workflows/ci.yml" || echoue "migration 0.10.0 : ci.yml : IZANAGI_BROWSER"
grep -qxF '        run: IZANAGI_COVERAGE=1 bash scripts/check.sh --host --full' "$tmp/p09/.github/workflows/ci.yml" || echoue "migration 0.10.0 : ci.yml : IZANAGI_COVERAGE"
grep -qxF '  analysis:' "$tmp/p09/.github/workflows/ci.yml" || echoue "migration 0.10.0 : ci.yml : job analysis"
[[ $(cat "$tmp/p09/.github/workflows/security.yml") == $'jobs:\n  analysis:\n  issue:\n    needs: [secrets, audit, analysis]\n          ANALYSE: ${{ needs.analysis.result }}' ]] ||
  echoue "migration 0.10.0 : security.yml : $(cat "$tmp/p09/.github/workflows/security.yml")"
grep -qF 'bash scripts/release-notes.sh "$VERSION"' "$tmp/p09/.github/workflows/release.yml" || echoue "migration 0.10.0 : release.yml"
[[ -f $tmp/p09/scripts/release-notes.sh && ! -e $tmp/p09/scripts/notes-de-version.sh ]] || echoue "migration 0.10.0 : release-notes.sh"
[[ ! -e $tmp/p09/.izanagi/refus.log ]] || echoue "migration 0.10.0 : refus.log gardé"
grep -qxF '2026-11-28T16:18:57Z|main|destructive|rm -rf x' "$tmp/p09/.izanagi/refusals.log" || echoue "migration 0.10.0 : refusals.log sans l'ancien refus"
[[ $(cat "$tmp/p09/.izanagi/.gitignore") == $'journal/*/\nrefusals.log' ]] || echoue "migration 0.10.0 : .gitignore : $(cat "$tmp/p09/.izanagi/.gitignore")"
# Le dossier à fusionner reste signalé tant que l'utilisateur ne l'a pas fusionné.
[[ $(bash "$migration10" "$tmp/p09") == $'to merge   api/tests/unitaires into api/tests/unit
already migrated' ]] || echoue "migration 0.10.0 relancée"

# Un vault donné par son chemin garde sa valeur.
mkdir -p "$tmp/v09/.izanagi"
printf 'izanagi_version=0.9.0\nvault=C:/Vault/essai\n' >"$tmp/v09/.izanagi/config.env"
bash "$migration10" "$tmp/v09" >/dev/null
[[ $(kv_get "$tmp/v09/.izanagi/config.env" vault) == C:/Vault/essai ]] || echoue "migration 0.10.0 : chemin du vault changé"

# --- Flux ouvert : refus, rien d'écrit ---
mkdir -p "$tmp/f09/.izanagi"
printf 'izanagi_version=0.9.0\nbranche=main\n' >"$tmp/f09/.izanagi/config.env"
depot "$tmp/f09"
git -C "$tmp/f09" switch -q -c jalon/essai
printf 'flux=jalon\nnom=essai\nphase=tranches\n' >"$tmp/f09/.izanagi/state.env"
git -C "$tmp/f09" add -A && git -C "$tmp/f09" commit -q -m état
git -C "$tmp/f09" switch -q main
code=0
erreur="$(bash "$migration10" "$tmp/f09" 2>&1 >/dev/null)" || code=$?
[[ $code -eq 2 ]] || echoue "migration 0.10.0 avec un flux ouvert : code $code"
grep -qxF '  jalon/essai' <<<"$erreur" || echoue "migration 0.10.0 : branche du flux non citée : $erreur"
[[ $(kv_get "$tmp/f09/.izanagi/config.env" branche) == main ]] || echoue "migration 0.10.0 refusée : config.env écrit"
git -C "$tmp/f09" branch -q -D jalon/essai
[[ $(bash "$migration10" "$tmp/f09") == 'wrote      .izanagi/config.env' ]] || echoue "migration 0.10.0 après la fin du flux"

# ============ check.sh : recherche de secrets ============
# Un faux gitleaks note ses arguments et rend le code de $GITLEAKS_CODE. Le projet n'a
# qu'un composant sans gabarit, dont la section ne lance rien, et pour seul système
# cible le système courant : `check.sh --host` ne lance que la recherche de secrets.
mkdir -p "$tmp/faux" "$tmp/sec"
cat >"$tmp/faux/gitleaks" <<'FAUX'
#!/usr/bin/env bash
printf '%s\n' "$*" >"$GITLEAKS_ARGS"
exit "${GITLEAKS_CODE:-0}"
FAUX
chmod +x "$tmp/faux/gitleaks"
export GITLEAKS_ARGS="$tmp/gitleaks.args"
printf 'project=sec\nspec=s.md\ntest_location=ici\nmanual_test=x\nversion_file=y\ncomponent=api|.|zig|\nsystems=%s\n' "$ici" >"$tmp/secv"
"$install" "$tmp/sec" "$tmp/secv" >/dev/null
grep -qF 'verify_secrets' "$tmp/sec/scripts/check.sh" || echoue "check.sh : pas de verify_secrets"
depot "$tmp/sec"
git -C "$tmp/sec" switch -q -c task/x
echo x >"$tmp/sec/x.txt" && git -C "$tmp/sec" add x.txt && git -C "$tmp/sec" commit -q -m x
# secrets <dossier> : lance check.sh --host avec le faux gitleaks ; remplit $sortie et $code.
secrets() {
  code=0
  rm -f "$GITLEAKS_ARGS"
  sortie="$(cd "$1" && PATH="$tmp/faux:$PATH" bash scripts/check.sh --host 2>&1)" || code=$?
}
secrets "$tmp/sec"
[[ $code -eq 0 ]] || echoue "secrets : code $code : $sortie"
[[ $(cat "$GITLEAKS_ARGS") == 'git --redact --no-banner --log-opts=main..HEAD .' ]] || echoue "secrets : arguments « $(cat "$GITLEAKS_ARGS") »"
grep -qF -- '-- secrets' <<<"$sortie" || echoue "secrets : étape non annoncée : $sortie"
GITLEAKS_CODE=1 secrets "$tmp/sec"
[[ $code -ne 0 ]] || echoue "secrets : une fuite ne fait pas échouer check.sh"

# Clone sans branche principale locale, comme le checkout d'une CI.
git clone -q "$tmp/sec" "$tmp/sec-clone"
git -C "$tmp/sec-clone" rev-parse -q --verify refs/heads/main >/dev/null && echoue "secrets : le clone a une branche main locale"
secrets "$tmp/sec-clone"
[[ $(cat "$GITLEAKS_ARGS") == 'git --redact --no-banner --log-opts=origin/main..HEAD .' ]] || echoue "secrets : clone : « $(cat "$GITLEAKS_ARGS") »"

# Aucune des deux références : tout l'historique, et une ligne qui le dit.
git -C "$tmp/sec" branch -q -D main
secrets "$tmp/sec"
[[ $(cat "$GITLEAKS_ARGS") == 'git --redact --no-banner .' ]] || echoue "secrets : sans branche principale : « $(cat "$GITLEAKS_ARGS") »"
grep -qF -- '-- secrets: main branch not found, scanning the whole history' <<<"$sortie" || echoue "secrets : sans branche principale : $sortie"

# Hors d'un dépôt git, comme la copie WSL : étape sautée.
mkdir "$tmp/sec-copie"
git -C "$tmp/sec" archive HEAD | tar -x -C "$tmp/sec-copie"
secrets "$tmp/sec-copie"
[[ $code -eq 0 && ! -e $GITLEAKS_ARGS ]] || echoue "secrets : hors dépôt git : code $code : $sortie"
grep -qF -- '-- secrets: no git repository, skipped' <<<"$sortie" || echoue "secrets : hors dépôt git : $sortie"

if command -v gitleaks >/dev/null; then
  # Une fausse clé AWS commitée fait échouer check.sh, et la sortie la masque.
  git -C "$tmp/sec" switch -q -c main 2>/dev/null || true
  git -C "$tmp/sec" switch -q -c task/fuite
  cle='AKIA'"ZQ3DRSJ7XKW4PLMB"
  printf 'aws_access_key_id = %s\n' "$cle" >"$tmp/sec/conf.ini"
  git -C "$tmp/sec" add conf.ini && git -C "$tmp/sec" commit -q -m fuite
  code=0
  sortie="$(cd "$tmp/sec" && bash scripts/check.sh --host 2>&1)" || code=$?
  [[ $code -ne 0 ]] || echoue "gitleaks : fuite non trouvée : $sortie"
  grep -qF "$cle" <<<"$sortie" && echoue "gitleaks : la clé apparaît dans la sortie"
else
  echo "tools.sh : gitleaks absent, cas réel sauté"
  # Sans gitleaks, check.sh échoue et renvoie à doctor.
  code=0
  sortie="$(cd "$tmp/sec" && bash scripts/check.sh --host 2>&1)" || code=$?
  [[ $code -ne 0 ]] || echoue "secrets : gitleaks absent accepté"
  grep -qF -- '-- secrets: gitleaks missing, see /izanagi:doctor' <<<"$sortie" || echoue "secrets : gitleaks absent : $sortie"
fi

# ============ refusals.sh ============
refus="$racine/scripts/refusals.sh"
[[ -f $refus ]] || echoue "scripts/refusals.sh absent"
mkdir -p "$tmp/rf/.izanagi"
printf 'branch=main\n' >"$tmp/rf/.izanagi/config.env"
depot "$tmp/rf"
# Fichier absent : aucune sortie, code 0.
[[ -z $(cd "$tmp/rf" && bash "$refus" task/a) ]] || echoue "refusals.sh : sortie sans refusals.log"
printf '%s\n' '2026-11-18T10:00:00Z|task/a|push|direct push to main' \
  '2026-11-18T10:01:00Z|task/b|destructive|git reset --hard' \
  '2026-11-18T10:02:00Z|task/a|verification|red verification' >"$tmp/rf/.izanagi/refusals.log"
sortie="$(cd "$tmp/rf" && bash "$refus" task/a)"
[[ $sortie == $'2026-11-18T10:00:00Z|task/a|push|direct push to main\n2026-11-18T10:02:00Z|task/a|verification|red verification' ]] || echoue "refusals.sh : filtre : $sortie"
[[ -z $(cd "$tmp/rf" && bash "$refus" task/c) ]] || echoue "refusals.sh : branche sans refus"
# Une branche dont le nom est le préfixe d'une autre ne prend pas ses lignes.
[[ -z $(cd "$tmp/rf" && bash "$refus" task) ]] || echoue "refusals.sh : préfixe de branche"
# Un « | » dans un nom de branche est noté comme une espace : refusals.sh le retrouve.
printf '%s\n' '2026-11-18T10:03:00Z|task/a b|push|direct push to main' >>"$tmp/rf/.izanagi/refusals.log"
[[ $(cd "$tmp/rf" && bash "$refus" 'task/a|b') == '2026-11-18T10:03:00Z|task/a b|push|direct push to main' ]] || echoue "refusals.sh : branche avec |"
(cd "$tmp/rf" && bash "$refus" 'task/a|b' --clear)
(cd "$tmp/rf" && bash "$refus" task/a --clear)
[[ $(cat "$tmp/rf/.izanagi/refusals.log") == '2026-11-18T10:01:00Z|task/b|destructive|git reset --hard' ]] || echoue "refusals.sh : vidage : $(cat "$tmp/rf/.izanagi/refusals.log")"
if (cd "$tmp/rf" && bash "$refus" task/a --tout >/dev/null 2>&1); then echoue "refusals.sh : option inconnue acceptée"; fi
if (cd "$tmp/rf" && bash "$refus" >/dev/null 2>&1); then echoue "refusals.sh : sans argument accepté"; fi
mkdir "$tmp/rf-hors" && git -C "$tmp/rf-hors" init -q
code=0; (cd "$tmp/rf-hors" && bash "$refus" task/a >/dev/null 2>&1) || code=$?
[[ $code -eq 2 ]] || echoue "refusals.sh : hors projet Izanagi : code $code"

# ============ status.sh ============
status="$racine/scripts/status.sh"
[[ -f $status ]] || echoue "scripts/status.sh absent"

mkdir "$tmp/st"
printf 'pile=rust\nproject=Essai\nspec=s.md\ntest_location=ici\n' >"$tmp/stv"
"$install" "$tmp/st" "$tmp/stv" >/dev/null
depot "$tmp/st"
cd "$tmp/st"
[[ $(bash "$status") == 'no open flow' ]] || echoue "status sans flux : $(bash "$status")"

git switch -q -c milestone/essai
bash "$racine/scripts/state.sh" start milestone essai
bash "$racine/scripts/state.sh" set phase=slices --commit
git switch -q -c milestone/essai-t1
bash "$racine/scripts/state.sh" set slice=1 round=2 risk=high --commit
git switch -q main
git switch -q -c task/x
git switch -q main
git switch -q -c autre/branche
git switch -q milestone/essai-t1
sortie="$(bash "$status")"
jour="$(date -u +%Y-%m-%d)"
attendu="  milestone/essai  milestone \"essai\", phase slices  ($jour)
*   milestone/essai-t1  milestone \"essai\", phase slices, slice 1, round 2, risk high  ($jour)
  task/x  no state"
[[ $sortie == "$attendu" ]] || echoue "status : sortie inattendue :
$sortie"

# Un correctif né du jalon s'affiche sous son jalon, avant les tranches.
git switch -q milestone/essai
git switch -q -c fix/bouton
bash "$racine/scripts/state.sh" set fix=bouton --commit
git switch -q milestone/essai-t1
sortie="$(bash "$status")"
attendu="  milestone/essai  milestone \"essai\", phase slices  ($jour)
    fix/bouton  fix \"bouton\"  ($jour)
*   milestone/essai-t1  milestone \"essai\", phase slices, slice 1, round 2, risk high  ($jour)
  task/x  no state"
[[ $sortie == "$attendu" ]] || echoue "status : correctif de jalon mal rangé :
$sortie"
# Un flux fix hors jalon garde sa propre ligne.
git switch -q main
git switch -q -c fix/seul
bash "$racine/scripts/state.sh" start fix seul --commit
sortie="$(bash "$status")"
grep -qF "* fix/seul  fix \"seul\", phase diagnosis" <<<"$sortie" || echoue "status : flux fix hors jalon : $sortie"
git switch -q milestone/essai-t1
git branch -q -D fix/seul

# Une branche qui n'existe que sur le dépôt distant apparaît une fois.
git init -q --bare "$tmp/st-distant.git"
git remote add origin "$tmp/st-distant.git"
git push -q origin milestone/essai task/x
git branch -q -D task/x
git fetch -q origin
sortie="$(bash "$status")"
[[ $(grep -c 'task/x' <<<"$sortie") -eq 1 ]] || echoue "status : branche distante absente ou en double : $sortie"
[[ $(grep -c 'milestone/essai  ' <<<"$sortie") -eq 1 ]] || echoue "status : branche locale et distante en double : $sortie"

mkdir "$tmp/hors" && git -C "$tmp/hors" init -q -b main
if (cd "$tmp/hors" && bash "$status" >/dev/null 2>&1); then echoue "status hors projet Izanagi accepté"; fi

# ============ doctor.sh ============
doctor="$racine/scripts/doctor.sh"
[[ -f $doctor ]] || echoue "scripts/doctor.sh absent"

mkdir "$tmp/dr"
"$install" "$tmp/dr" "$tmp/stv" >/dev/null
depot "$tmp/dr"
git -C "$tmp/dr" config core.hooksPath .githooks
cd "$tmp/dr"
controles_projet='hook pre-push|config.env|framework version|hook_push|hook_verification|hook_destructive|permissions|pinned actions|contract|state|jalon.md'

# diagnostic : remplit $sortie et $code.
diagnostic() {
  code=0
  sortie="$(bash "$doctor" "$tmp/dr" 2>&1)" || code=$?
}
# ecart <contrôle> <détail> : la ligne d'écart existe et le code vaut 1.
ecart() {
  diagnostic
  grep -qE "^gap     $1: .*$2" <<<"$sortie" || echoue "doctor : écart « $1 : $2 » absent : $sortie"
  [[ $code -eq 1 ]] || echoue "doctor : code $code avec un écart sur $1"
}

diagnostic
for c in 'tool git' 'tool bash' 'tool gh' 'tool gitleaks' 'tool cargo'; do
  grep -qE "^(ok|gap) +$c" <<<"$sortie" || echoue "doctor : contrôle « $c » absent : $sortie"
done
grep -E "^gap     ($controles_projet)" <<<"$sortie" && echoue "doctor : écart sur un projet sain : $sortie"
for c in 'hook pre-push' 'config.env' 'framework version' 'hook_push' 'hook_verification' 'hook_destructive' 'permissions' 'pinned actions' 'contract' 'state' 'jalon.md'; do
  grep -qxF "ok      $c" <<<"$sortie" || echoue "doctor : « ok      $c » absent : $sortie"
done

config="$tmp/dr/.izanagi/config.env"
cp "$config" "$tmp/dr-config"
retablir() { cp "$tmp/dr-config" "$config"; }

sed -i 's/^hook_push=.*/hook_push=warn/' "$config"
ecart hook_push 'warning only'
retablir
sed -i 's/^hook_destructive=.*/hook_destructive=warn/' "$config"
ecart hook_destructive 'warning only \(warn\)'
retablir
sed -i 's/^hook_destructive=.*/hook_destructive=block/' "$config"
diagnostic
grep -qxF 'ok      hook_destructive' <<<"$sortie" || echoue "doctor : hook_destructive=block signalé : $sortie"
retablir
reglages="$tmp/dr/.claude/settings.json"
cp "$reglages" "$tmp/dr-settings"
sed -i '/"Read(\*.pem)"/d' "$reglages"
ecart permissions 'rules missing from .claude/settings.json: Read\(\*\.pem\)'
rm "$reglages"
ecart permissions 'Read\(\.env\*\)'
cp "$tmp/dr-settings" "$reglages"
ci_dr="$tmp/dr/.github/workflows/ci.yml"
cp "$ci_dr" "$tmp/dr-ci"
sed -i '0,/uses: actions\/checkout@[0-9a-f]*/s//uses: actions\/checkout@v4/' "$ci_dr"
ecart 'pinned actions' 'ci.yml:[0-9]+ actions/checkout@v4'
cp "$tmp/dr-ci" "$ci_dr"
# `sensitive_paths` peut être vide, pas absent.
grep -qxF 'sensitive_paths=' "$config" || echoue "doctor : le projet sain n'a pas sensitive_paths vide"
sed -i '/^sensitive_paths=/d' "$config"
ecart config.env 'sensitive_paths'
retablir
sed -i 's/^izanagi_version=.*/izanagi_version=0.0.1/' "$config"
ecart 'framework version' '0.0.1'
retablir
sed -i '/^verification=/d' "$config"
ecart config.env 'verification'
retablir


# Navigateurs Playwright et outils de mutation : `browser` et `mutation` viennent de
# config.env, une clé absente vaut `non`. Des faux outils rendent 0 (présents) ou 1 (absents).
harness_dr="$tmp/dr/docs/agents/harness.md"
cp "$harness_dr" "$tmp/dr-harness"
printf -- '- component: web | web | typescript |\n- component: api | api | python |\n- layer: web | functional | web/e2e | npx playwright test\n' >>"$harness_dr"
mkdir -p "$tmp/dr/web" "$tmp/dr/api" "$tmp/fm"
for f in cargo npx uv; do
  printf '#!/bin/sh\npwd >>"%s/$(basename "$0").cwd"\nexit "${FAUX_CODE:-0}"\n' "$tmp/fm" >"$tmp/fm/$f"
  chmod +x "$tmp/fm/$f"
done
path_initial="$PATH"
export PATH="$tmp/fm:$PATH" PLAYWRIGHT_BROWSERS_PATH="$tmp/pw"
mkdir -p "$tmp/pw"
# La pose écrit `mutation=yes` pour Rust : le cas de départ remet les deux clés à
# `non`, et les lignes ajoutées plus bas l'emportent (kv_get lit la dernière).
sed -i -e 's/^browser=.*/browser=no/' -e 's/^mutation=.*/mutation=no/' "$config" "$tmp/dr-config"

# Clés à `non` : aucun contrôle, aucun écart.
diagnostic
grep -qE 'Playwright|mutants|stryker|mutmut' <<<"$sortie" && echoue "doctor : contrôle sans navigateur ni mutation : $sortie"

printf 'browser=yes\n' >>"$config"
ecart 'Playwright browsers' 'missing: npx playwright install chromium'
mkdir "$tmp/pw/chromium-1234"
diagnostic
grep -qxF 'ok      Playwright browsers' <<<"$sortie" || echoue "doctor : navigateurs présents refusés : $sortie"
rmdir "$tmp/pw/chromium-1234"
# Chemin de style Windows (antislash) : le cache est trouvé quand même.
if command -v cygpath >/dev/null 2>&1; then
  mkdir "$tmp/pw/chromium-1234"
  PLAYWRIGHT_BROWSERS_PATH="$(cygpath -w "$tmp/pw")" diagnostic
  grep -qxF 'ok      Playwright browsers' <<<"$sortie" || echoue "doctor : chemin Windows du cache refusé : $sortie"
  rmdir "$tmp/pw/chromium-1234"
fi
# Sans couche fonctionnelle, browser=yes ne contrôle rien.
cp "$tmp/dr-harness" "$harness_dr"
diagnostic
grep -q 'Playwright' <<<"$sortie" && echoue "doctor : Playwright contrôlé sans couche fonctionnelle : $sortie"
printf -- '- component: web | web | typescript |\n- component: api | api | python |\n- layer: web | functional | web/e2e | npx playwright test\n' >>"$harness_dr"
retablir

printf 'mutation=yes\n' >>"$config"
# Stryker sans le lanceur Vitest prendrait son lanceur par défaut : écart.
FAUX_CODE=0 ecart stryker 'missing for web: npm install --save-dev @stryker-mutator/core @stryker-mutator/vitest-runner'
mkdir -p "$tmp/dr/web/node_modules/@stryker-mutator/vitest-runner"
FAUX_CODE=0 diagnostic
for c in 'cargo-mutants' 'stryker' 'mutmut'; do
  grep -qE "^ok      $c" <<<"$sortie" || echoue "doctor : $c présent refusé : $sortie"
done
grep -qF "$tmp/dr/web" "$tmp/fm/npx.cwd" || echoue "doctor : stryker pas lancé dans le dossier du composant"
export FAUX_CODE=1
ecart cargo-mutants 'missing for .*: cargo install cargo-mutants'
ecart stryker 'missing for web: npm install --save-dev @stryker-mutator/core @stryker-mutator/vitest-runner'
ecart mutmut 'missing for api: uv add --dev mutmut'
unset FAUX_CODE
export PATH="$path_initial"
unset PLAYWRIGHT_BROWSERS_PATH
retablir
cp "$tmp/dr-harness" "$harness_dr"

git config --unset core.hooksPath
ecart 'hook pre-push' 'core.hooksPath'
git config core.hooksPath .githooks

printf 'flow=milestone\nname=essai\nphase=slices\n' >.izanagi/state.env
ecart state 'main branch'
git switch -q -c task/x
ecart state 'task/x'
git switch -q -c milestone/essai
diagnostic
grep -qxF 'ok      state' <<<"$sortie" || echoue "doctor : état cohérent refusé : $sortie"
printf 'flow=milestone\nname=essai\nphase=slices\nplan=docs/plans/absent.md\n' >.izanagi/state.env
ecart state 'docs/plans/absent.md'
# Un correctif né du jalon : cohérent sur sa branche fix/<nom>, en écart ailleurs.
printf 'flow=milestone\nname=essai\nphase=test\nfix=bouton\n' >.izanagi/state.env
ecart state 'fix "bouton" left'
git switch -q -c fix/bouton
diagnostic
grep -qxF 'ok      state' <<<"$sortie" || echoue "doctor : correctif de jalon refusé sur sa branche : $sortie"
rm .izanagi/state.env
git switch -q main

mkdir -p docs/agents && echo x >docs/agents/jalon.md
ecart jalon.md 'upgrade'
rm docs/agents/jalon.md

if (cd "$tmp/hors" && bash "$doctor" "$tmp/hors" >/dev/null 2>&1); then echoue "doctor hors projet Izanagi accepté"; fi


# ============ mutation.sh ============
mutation="$racine/scripts/mutation.sh"
[[ -f $mutation ]] || echoue "scripts/mutation.sh absent"

# Projet à quatre components: une pile par outil, et une stack without a tool.
mu="$tmp/mu"
mkdir -p "$mu/.izanagi" "$mu/docs/agents" "$mu/rs/src" "$mu/web/src" "$mu/api/src/app" "$mu/api/tests/unit" "$mu/outils"
printf 'mutation=yes\nmutation_timeout=15\n' >"$mu/.izanagi/config.env"
printf -- '# Test harness\n\n- component: rs | rs | rust |\n- component: web | web | typescript |\n- component: api | api | python |\n- component: outils | outils | go |\n' >"$mu/docs/agents/harness.md"
printf 'pub fn somme(a: i32, b: i32) -> i32 {\n    a + b\n}\n' >"$mu/rs/src/lib.rs"
printf 'export function max(a: number, b: number) {\n  return a > b ? a : b;\n}\n' >"$mu/web/src/calc.ts"
printf '"""Calcul."""\n\ndef somme(a, b):\n    return a + b\n' >"$mu/api/src/app/calc.py"
printf 'package outils\n' >"$mu/outils/main.go"
echo '# Lisez-moi' >"$mu/README.md"
depot "$mu"
git -C "$mu" switch -q -c milestone/mu
base_mu="$(git -C "$mu" rev-parse HEAD)"

# Faux outils. Chacun note ses arguments et son dossier, et écrit le résultat que
# l'outil réel produit : missed.txt pour cargo-mutants, le rapport clear-text de
# Stryker, et `mutmut results` puis `mutmut show` pour mutmut.
# FAUX_ABSENT=<outil> : sa sonde `--version` échoue. FAUX_DORT=<s> : il dort avant d'agir.
fx="$tmp/fx"
mkdir -p "$fx"
cat >"$fx/cargo" <<'FAUX'
#!/bin/sh
[ "$1 $2" = "mutants --version" ] && { [ "$FAUX_ABSENT" = cargo ] && exit 1; exit 0; }
[ -n "$FAUX_DORT" ] && exec sleep "$FAUX_DORT"
pwd >"$FAUX_JOURNAL/cargo.cwd"
echo "$*" >"$FAUX_JOURNAL/cargo.args"
while [ $# -gt 0 ]; do
  case "$1" in
    --in-diff) cp "$2" "$FAUX_JOURNAL/cargo.diff"; shift ;;
    --output) sortie="$2"; shift ;;
  esac
  shift
done
mkdir -p "$sortie/mutants.out"
# FAUX_ECHEC=1 : tests de base en échec, listes vides et code 4.
[ -n "$FAUX_ECHEC" ] && { : >"$sortie/mutants.out/missed.txt"; exit 4; }
printf 'src/lib.rs:2:5: replace + with - in somme\n' >"$sortie/mutants.out/missed.txt"
printf 'src/lib.rs:2:5: replace somme -> i32 with 0\n' >"$sortie/mutants.out/caught.txt"
exit 2
FAUX
cat >"$fx/npx" <<'FAUX'
#!/bin/sh
[ "$*" = "--no-install stryker --version" ] && { [ "$FAUX_ABSENT" = npx ] && exit 1; exit 0; }
[ -n "$FAUX_DORT" ] && exec sleep "$FAUX_DORT"
pwd >"$FAUX_JOURNAL/npx.cwd"
echo "$*" >"$FAUX_JOURNAL/npx.args"
e=$(printf '\033')
printf '%s[Survived]%s ConditionalExpression\n' "$e[31m" "$e[39m"
printf '%ssrc/calc.ts%s:%s2%s:%s10%s\n' "$e[36m" "$e[39m" "$e[33m" "$e[39m" "$e[33m" "$e[39m"
printf '%s-     return a > b ? a : b;%s\n' "$e[31m" "$e[39m"
printf '%s+     return true ? a : b;%s\n' "$e[32m" "$e[39m"
printf 'Tests ran:\n    calc > max\n\n'
printf '[NoCoverage] StringLiteral\nsrc/calc.ts:9:1\n-   "a"\n+   ""\n'
exit 0
FAUX
cat >"$fx/uv" <<'FAUX'
#!/bin/sh
[ "$*" = "run mutmut --version" ] && { [ "$FAUX_ABSENT" = uv ] && exit 1; exit 0; }
case "$3" in
  run)
    [ -n "$FAUX_DORT" ] && exec sleep "$FAUX_DORT"
    pwd >"$FAUX_JOURNAL/uv.cwd"
    echo "$*" >"$FAUX_JOURNAL/uv.args"
    echo "$PYTEST_ADDOPTS" >"$FAUX_JOURNAL/uv.addopts"
    ;;
  results)
    printf '    app.calc.x_somme__mutmut_1: survived\n    autre.x_f__mutmut_1: survived\n    app.calc.x_somme__mutmut_2: no tests\n'
    ;;
  show)
    printf '# %s: survived\n--- src/app/calc.py\n+++ src/app/calc.py\n@@ -1,2 +1,2 @@\n def somme(a, b):\n-    return b + a\n+    return b - a\n' "$4"
    ;;
esac
exit 0
FAUX
chmod +x "$fx/cargo" "$fx/npx" "$fx/uv"
path_initial="$PATH"
export PATH="$fx:$PATH" FAUX_JOURNAL="$tmp/fxj"
mkdir -p "$FAUX_JOURNAL"

# passe [arguments] : remplit $sortie et $code.
passe() {
  code=0
  sortie="$(bash "$mutation" "$@" 2>&1)" || code=$?
}

# Usage faux : code 2.
passe
[[ $code -eq 2 ]] || echoue "mutation : sans argument : code $code : $sortie"
passe "$mu"
[[ $code -eq 2 ]] || echoue "mutation : un seul argument : code $code : $sortie"
passe "$tmp/introuvable" "$base_mu"
[[ $code -eq 2 ]] || echoue "mutation : dossier introuvable : code $code : $sortie"
passe "$mu" inconnu-xyz
[[ $code -eq 2 ]] || echoue "mutation : point fixe inconnu : code $code : $sortie"

# mutation=no, puis clé absente : désactivée, aucun outil lancé.
sed -i 's/^mutation=yes/mutation=no/' "$mu/.izanagi/config.env"
passe "$mu" "$base_mu"
[[ $code -eq 0 && $sortie == 'mutation: disabled' ]] || echoue "mutation=no : $code : $sortie"
sed -i '/^mutation=/d' "$mu/.izanagi/config.env"
passe "$mu" "$base_mu"
[[ $code -eq 0 && $sortie == 'mutation: disabled' ]] || echoue "mutation absente : $code : $sortie"
printf 'mutation=yes\n' >>"$mu/.izanagi/config.env"

# Diff de documentation et de test seuls : rien à muter.
echo 'Suite.' >>"$mu/README.md"
printf 'def test_x():\n    pass\n' >"$mu/api/tests/unit/test_calc.py"
git -C "$mu" add -A && git -C "$mu" commit -q -m doc
passe "$mu" "$base_mu"
[[ $code -eq 0 && $sortie == 'mutation: nothing to mutate' ]] || echoue "mutation : diff de documentation : $code : $sortie"
[[ -z $(ls "$FAUX_JOURNAL") ]] || echoue "mutation : outil lancé sur un diff de documentation"

# Un fichier de code par composant : un survivant par pile.
sed -i 's/a + b/b + a/' "$mu/rs/src/lib.rs" "$mu/api/src/app/calc.py"
sed -i 's/a > b ?/b < a ?/' "$mu/web/src/calc.ts"
# Un nom accentué : git le citerait en octal sans core.quotePath=false.
git -C "$mu" config core.quotePath true
printf 'export const e = 1;\n' >"$mu/web/src/éclat.ts"
printf 'import { max } from "./calc";\n' >"$mu/web/src/calc.test.ts"
echo '// x' >>"$mu/outils/main.go"
git -C "$mu" add -A && git -C "$mu" commit -q -m code
passe "$mu" "$base_mu"
[[ $code -eq 0 ]] || echoue "mutation : code $code : $sortie"
attendu='survivor | rs | rs/src/lib.rs:2 | replace + with - in somme
survivor | web | web/src/calc.ts:2 | ConditionalExpression : return true ? a : b;
survivor | api | api/src/app/calc.py:4 | app.calc.x_somme__mutmut_1
not mutated | outils | stack without a tool
mutation: 3 survivors'
[[ $sortie == "$attendu" ]] || echoue "mutation : rapport faux : $sortie"
grep -qF "$mu/rs" "$FAUX_JOURNAL/cargo.cwd" || echoue "mutation : cargo pas lancé dans rs"
grep -qE '^mutants --in-diff .* --output ' "$FAUX_JOURNAL/cargo.args" || echoue "mutation : arguments cargo : $(cat "$FAUX_JOURNAL/cargo.args")"
grep -qF -- '+++ b/src/lib.rs' "$FAUX_JOURNAL/cargo.diff" || echoue "mutation : diff de cargo pas relatif au composant : $(cat "$FAUX_JOURNAL/cargo.diff")"
grep -qF 'main.go' "$FAUX_JOURNAL/cargo.diff" && echoue "mutation : diff de cargo hors du composant"
grep -qF "$mu/web" "$FAUX_JOURNAL/npx.cwd" || echoue "mutation : stryker pas lancé dans web"
[[ $(cat "$FAUX_JOURNAL/npx.args") == '--no-install stryker run --testRunner vitest --mutate src/calc.ts,src/éclat.ts --reporters clear-text' ]] ||
  echoue "mutation : arguments stryker : $(cat "$FAUX_JOURNAL/npx.args")"
grep -qF "$mu/api" "$FAUX_JOURNAL/uv.cwd" || echoue "mutation : mutmut pas lancé dans api"
[[ $(cat "$FAUX_JOURNAL/uv.args") == 'run mutmut run app.calc.x*' ]] || echoue "mutation : arguments mutmut : $(cat "$FAUX_JOURNAL/uv.args")"
grep -qF -- '--ignore=tests/functional' "$FAUX_JOURNAL/uv.addopts" || echoue "mutation : mutmut lance la couche fonctionnelle"

# cargo-mutants en échec (code 4) avec un missed.txt vide : échec signalé, pas
# « 0 survivant » en silence.
FAUX_ECHEC=1 passe "$mu" "$base_mu"
[[ $code -eq 0 ]] || echoue "mutation : échec de cargo : code $code"
grep -qxF "not mutated | rs | tool failure (code 4)" <<<"$sortie" || echoue "mutation : échec de cargo non signalé : $sortie"
grep -q '^survivor | rs ' <<<"$sortie" && echoue "mutation : survivant rs malgré l'échec : $sortie"

# Un missing tool : le composant n'est pas muté, les autres le sont.
rm -f "$FAUX_JOURNAL"/*
FAUX_ABSENT=npx passe "$mu" "$base_mu"
[[ $code -eq 0 ]] || echoue "mutation : missing tool : code $code"
grep -qxF 'not mutated | web | missing tool' <<<"$sortie" || echoue "mutation : missing tool non signalé : $sortie"
[[ -f $FAUX_JOURNAL/npx.args ]] && echoue "mutation : stryker lancé alors qu'absent"
grep -qxF 'mutation: 2 survivors' <<<"$sortie" || echoue "mutation : missing tool : décompte faux : $sortie"

# Délai nul : aucun outil ne tourne.
rm -f "$FAUX_JOURNAL"/*
sed -i 's/^mutation_timeout=.*/mutation_timeout=0/' "$mu/.izanagi/config.env"
FAUX_DORT=30 passe "$mu" "$base_mu"
[[ $code -eq 0 ]] || echoue "mutation : délai nul : code $code"
for c in rs web api; do
  grep -qxF "not mutated | $c | timeout" <<<"$sortie" || echoue "mutation : délai nul : $c : $sortie"
done
grep -qxF 'mutation: 0 survivors' <<<"$sortie" || echoue "mutation : délai nul : décompte faux : $sortie"
[[ -z $(ls "$FAUX_JOURNAL") ]] || echoue "mutation : outil lancé avec un délai nul"
sed -i 's/^mutation_timeout=.*/mutation_timeout=15/' "$mu/.izanagi/config.env"

# Délai dépassé en cours de passe : timeout arrête l'outil qui dort, et le délai
# usé ne revient pas aux composants suivants.
if command -v timeout >/dev/null; then
  debut=$SECONDS
  IZANAGI_MUTATION_DELAI=2 FAUX_DORT=30 passe "$mu" "$base_mu"
  [[ $code -eq 0 ]] || echoue "mutation : timeout : code $code"
  ((SECONDS - debut < 20)) || echoue "mutation : outil pas arrêté au délai"
  for c in rs web api; do
    grep -qxF "not mutated | $c | timeout" <<<"$sortie" || echoue "mutation : timeout : $c : $sortie"
  done
fi
export PATH="$path_initial"
unset FAUX_JOURNAL

# ============ history.sh ============
# Compte les commits de la branche absents de la base, par type, chore(izanagi) à part.
hi="$tmp/hi"
mkdir -p "$hi/.izanagi"
echo 'branch=main' >"$hi/.izanagi/config.env"
depot "$hi"
git -C "$hi" checkout -q -b milestone/essai
git -C "$hi" commit -q --allow-empty -m 'feat: a'
git -C "$hi" branch essai-base
for m in 'chore(izanagi): journal, tâche 1' 'chore(izanagi): état' 'fix(core): b' 'feat!: c' 'wip'; do
  git -C "$hi" commit -q --allow-empty -m "$m"
done
# Une tranche fusionnée par un commit de fusion : ses commits comptent, la fusion non.
git -C "$hi" checkout -q -b milestone/essai-t1
git -C "$hi" commit -q --allow-empty -m 'chore(izanagi): journal, tâche 2'
git -C "$hi" checkout -q milestone/essai
git -C "$hi" merge -q --no-ff --no-edit milestone/essai-t1
sortie="$(cd "$hi" && bash "$racine/scripts/history.sh" milestone/essai)" || echoue "historique : code $?"
attendu='commits: 7
chore(izanagi): 3 (43%)
feat: 2 (29%)
fix: 1 (14%)
other: 1 (14%)'
[[ $sortie == "$attendu" ]] || echoue "historique : sortie fausse : $sortie"
sortie="$(cd "$hi" && bash "$racine/scripts/history.sh" milestone/essai essai-base)"
grep -qxF 'commits: 6' <<<"$sortie" || echoue "historique : base passée en argument : $sortie"
code=0
(cd "$hi" && bash "$racine/scripts/history.sh" absente 2>/dev/null) || code=$?
[[ $code -eq 2 ]] || echoue "historique : branche absente : code $code"
code=0
(cd "$tmp" && bash "$racine/scripts/history.sh" main 2>/dev/null) || code=$?
[[ $code -eq 2 ]] || echoue "historique : hors projet : code $code"

# ============ wait-ci.sh ============
# Un faux gh rend, à son k-ième appel, le fichier $FAUX_GH/<k> (le dernier s'il n'y en
# a pas d'autre) : la première ligne est son code, la suite sa sortie.
fg="$tmp/fg"
mkdir -p "$fg/bin"
cat >"$fg/bin/gh" <<'FAUX'
#!/usr/bin/env bash
n=$(($(cat "$FAUX_GH/n" 2>/dev/null || echo 0) + 1))
echo "$n" >"$FAUX_GH/n"
f="$FAUX_GH/$n"
[[ -f $f ]] || f="$FAUX_GH/$(ls "$FAUX_GH" | grep -E '^[0-9]+$' | sort -n | tail -1)"
tail -n +2 "$f"
exit "$(head -1 "$f")"
FAUX
chmod +x "$fg/bin/gh"
path_initial="$PATH"
export PATH="$fg/bin:$PATH" IZANAGI_CI_PAUSE=0 IZANAGI_CI_APPARITION=2

# reponses <code> <sortie> [<code> <sortie>]… : les réponses successives du faux gh.
reponses() {
  rm -rf "$fg/r"
  mkdir -p "$fg/r"
  export FAUX_GH="$fg/r"
  local k=1
  while (($#)); do
    printf '%s\n%s\n' "$1" "$2" >"$fg/r/$k"
    shift 2
    k=$((k + 1))
  done
}
ci() {
  code=0
  sortie="$(bash "$racine/scripts/wait-ci.sh" "$@" 2>&1)" || code=$?
}

# Pas de check juste après le push, puis un check en cours, puis tout vert.
reponses 1 "no checks reported on the 'milestone/x' branch" \
  8 $'pending\tcheck (ubuntu-latest)\npass\taudit' \
  0 $'pass\tcheck (ubuntu-latest)\npass\taudit'
ci 7
[[ $code -eq 0 ]] || echoue "attendre-ci : vert : code $code : $sortie"
grep -qxF 'ci: green' <<<"$sortie" || echoue "attendre-ci : vert : $sortie"
# Le vert se confirme par une relecture : 4 appels au moins.
(($(cat "$fg/r/n") >= 4)) || echoue "attendre-ci : vert sans relecture"

# Un check apparu à la relecture est attendu lui aussi.
reponses 0 $'pass\tcheck (ubuntu-latest)' \
  8 $'pass\tcheck (ubuntu-latest)\npending\tcheck (windows-latest)' \
  1 $'pass\tcheck (ubuntu-latest)\nfail\tcheck (windows-latest)'
ci 7
[[ $code -eq 1 ]] || echoue "attendre-ci : check tardif : code $code : $sortie"
grep -qE '^fail +check \(windows-latest\)$' <<<"$sortie" || echoue "attendre-ci: red : check non cité : $sortie"

# Aucun check : code 3, sans attendre au-delà du délai d'apparition.
reponses 1 "no checks reported on the 'task/x' branch"
debut=$SECONDS
ci 7
[[ $code -eq 3 ]] || echoue "attendre-ci: no check : code $code : $sortie"
((SECONDS - debut < 10)) || echoue "attendre-ci: no check : attente trop longue"

# Délai dépassé : code 4.
reponses 8 $'pending\tcheck (ubuntu-latest)'
IZANAGI_CI_PAUSE=1 ci 7 --delai 0
[[ $code -eq 4 ]] || echoue "attendre-ci : délai : code $code : $sortie"

# Erreur de gh : code 2.
reponses 4 'HTTP 401: Bad credentials'
ci 7
[[ $code -eq 2 ]] || echoue "attendre-ci : erreur gh : code $code : $sortie"

# Appel refusé.
ci
[[ $code -eq 2 ]] || echoue "attendre-ci : sans argument : code $code"
ci 7 --delai x
[[ $code -eq 2 ]] || echoue "attendre-ci : délai invalide : code $code"
export PATH="$path_initial"
unset FAUX_GH IZANAGI_CI_PAUSE IZANAGI_CI_APPARITION

echo "tools.sh : tous les cas passent"
