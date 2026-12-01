#!/usr/bin/env bash
# Migre un projet posé en 0.9 vers la 0.10 (décisions 152 à 155 et 159).
#
#   0.10.0.sh <projet>
#
# - Refuse de tourner tant qu'un flux est ouvert : une branche locale ou distante
#   du projet, ou l'arbre de travail, porte .izanagi/state.env. L'état d'un flux
#   ouvert garde ses anciennes clés, que la 0.10 ne lit plus.
# - .izanagi/config.env : renomme les clés en anglais (table de la spec 0.10),
#   traduit les valeurs qui sont des mots du plugin (`bloque` devient `block`,
#   `oui` devient `yes`…) et met `izanagi_version` à 0.10.0. Les valeurs écrites
#   par l'utilisateur ne changent pas.
# - .izanagi/refus.log devient .izanagi/refusals.log, et .izanagi/.gitignore suit.
# - docs/agents/harness.md : `check.sh --complet` devient `check.sh --full`.
# - docs/standards/*.md : `references/langages/` devient `references/languages/`.
#
# Les journaux, les specs et les plans du projet ne changent pas. scripts/check.sh
# accepte `--full` après la pose d'upgrade ; il garde `--complet` comme synonyme.
#
# Affiche une ligne par fichier écrit. Relancé sur un projet migré, affiche
# `déjà migré`. Ne commite rien.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage : 0.10.0.sh <projet>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
config="$cible/.izanagi/config.env"
if [[ ! -f $config ]]; then
  echo "0.10.0.sh : .izanagi/config.env absent : lance d'abord la migration 0.4.0" >&2
  exit 2
fi

# --- flux ouverts ---
ouverts=()
[[ -f $cible/.izanagi/state.env ]] && ouverts+=("arbre de travail")
# Le nom `<référence>:<chemin>` passe par l'entrée standard : en argument, Git Bash
# le prend pour un chemin et le convertit (même raison que dans status.sh).
while IFS= read -r ref; do
  if [[ $(printf '%s:.izanagi/state.env\n' "$ref" | git -C "$cible" cat-file --batch-check 2>/dev/null) == *" blob "* ]]; then
    ouverts+=("${ref#refs/*/}")
  fi
done < <(git -C "$cible" for-each-ref --format='%(refname)' refs/heads refs/remotes 2>/dev/null | grep -v '/HEAD$' || true)
if [[ ${#ouverts[@]} -gt 0 ]]; then
  {
    echo "0.10.0.sh : un flux est ouvert, termine-le ou abandonne-le avant la migration :"
    printf '  %s\n' "${ouverts[@]}"
  } >&2
  exit 2
fi

# --- config.env ---
declare -A cles=(
  [branche]=branch [chemins_sensibles]=sensitive_paths [composant]=component
  [deploiement]=deployment [fichier_version]=version_file
  [hook_destructif]=hook_destructive [hors_revue]=review_excluded
  [langue_publique]=language [lieu_test]=test_location
  [mutation_delai]=mutation_timeout [navigateur]=browser [projet]=project
  [systemes]=systems [taille_tranche]=slice_size [test_manuel]=manual_test
  [version_composant]=version_component
)
declare -A mots=([bloque]=block [avertit]=warn [demande]=ask [oui]=yes [non]=no)

version="$(kv_get "$config" izanagi_version || true)"
tmp="$(mktemp "$cible/.izanagi/config.XXXXXX")"
vu_version=0
while IFS= read -r ligne || [[ -n $ligne ]]; do
  ligne="${ligne%$'\r'}"
  if [[ -n $ligne && $ligne != \#* && $ligne == *=* ]]; then
    cle="${ligne%%=*}"
    valeur="${ligne#*=}"
    [[ -n ${cles[$cle]:-} ]] && cle="${cles[$cle]}"
    case "$cle" in
      hook_push | hook_verification | hook_destructive | browser | mutation | vault)
        [[ -n ${mots[$valeur]:-} ]] && valeur="${mots[$valeur]}"
        ;;
      izanagi_version)
        vu_version=1
        if [[ -z $valeur ]] || version_lt "$valeur" 0.10.0; then valeur=0.10.0; fi
        ;;
    esac
    ligne="$cle=$valeur"
  fi
  printf '%s\n' "$ligne"
done <"$config" >"$tmp"
[[ $vu_version -eq 1 ]] || printf 'izanagi_version=0.10.0\n' >>"$tmp"

ecrit=0
if cmp -s "$tmp" <(tr -d '\r' <"$config"); then
  rm -f "$tmp"
else
  mv "$tmp" "$config"
  echo "écrit      .izanagi/config.env"
  ecrit=1
fi

# --- refus.log ---
ancien="$cible/.izanagi/refus.log"
nouveau="$cible/.izanagi/refusals.log"
if [[ -f $ancien ]]; then
  cat "$ancien" >>"$nouveau"
  rm -f "$ancien"
  echo "renommé    .izanagi/refus.log en .izanagi/refusals.log"
  ecrit=1
fi
ignore="$cible/.izanagi/.gitignore"
if [[ -f $ignore ]] && grep -qx 'refus\.log' <(tr -d '\r' <"$ignore"); then
  tmp="$(mktemp "$cible/.izanagi/gitignore.XXXXXX")"
  # La migration 0.4.0 copie le gabarit actuel, qui a déjà refusals.log : la
  # ligne refus.log disparaît alors au lieu d'être renommée.
  if grep -qx 'refusals\.log' <(tr -d '\r' <"$ignore"); then
    tr -d '\r' <"$ignore" | grep -vx 'refus\.log' >"$tmp" || true
  else
    tr -d '\r' <"$ignore" | sed 's/^refus\.log$/refusals.log/' >"$tmp"
  fi
  mv "$tmp" "$ignore"
  echo "écrit      .izanagi/.gitignore"
  ecrit=1
fi

# --- harness.md : check.sh --complet devient --full ---
harness="$cible/docs/agents/harness.md"
if [[ -f $harness ]] && grep -q 'check\.sh --complet' "$harness"; then
  tmp="$(mktemp "$cible/.izanagi/harness.XXXXXX")"
  sed 's/check\.sh --complet/check.sh --full/g' "$harness" >"$tmp"
  mv "$tmp" "$harness"
  echo "écrit      docs/agents/harness.md"
  ecrit=1
fi

# --- docs/standards/*.md : le dossier des règles du plugin change de nom ---
for regles in "$cible"/docs/standards/*.md; do
  [[ -f $regles ]] && grep -q 'references/langages/' "$regles" || continue
  tmp="$(mktemp "$cible/.izanagi/standards.XXXXXX")"
  sed 's#references/langages/#references/languages/#g' "$regles" >"$tmp"
  mv "$tmp" "$regles"
  echo "écrit      docs/standards/$(basename "$regles")"
  ecrit=1
done

[[ $ecrit -eq 1 ]] || echo "déjà migré"
