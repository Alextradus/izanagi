#!/usr/bin/env bash
# Migrates a project set up before 0.4 to 0.4.
#
#   0.4.0.sh <project>
#
# - Takes the values of docs/agents/jalon.md into .izanagi/config.env, then deletes
#   jalon.md if each of its setting lines was recognised.
# - Sets up .izanagi/.gitignore.
# - Deletes .izanagi/journal/.gitignore, which 0.3 created: the journal is versioned.
# - Moves a journal from before 0.3 from .superpowers/sdd/<plan>/progress.md to
#   .izanagi/journal/<plan>.md.
#
# Prints one line per action. Run again on a migrated project, prints
# `already migrated`. Commits nothing.
set -euo pipefail

# shellcheck source=../lib.sh
. "$(dirname "$0")/../lib.sh"

if [[ $# -ne 1 ]]; then
  echo "usage: 0.4.0.sh <project>" >&2
  exit 2
fi
cible="$(cd "$1" && pwd)"
gabarits="$izanagi_lib_dir/../templates/core/.izanagi"
jalon="$cible/docs/agents/jalon.md"

# Template of config.env with the keys from before 0.10. The next migrations read
# and write these keys, and the 0.10.0 migration renames them: the current
# template, with English keys, is not used here.
gabarit_config_09() {
  cat <<'FIN'
# Réglages de ce projet, lus par les flux et les hooks d'Izanagi.
# Une valeur par ligne, clé=valeur. Change une valeur ici, jamais dans un skill.
izanagi_version={{izanagi_version}}
projet={{projet}}
spec={{spec}}
decisions={{decisions}}
plans={{plans}}
branche={{branche}}
verification={{verification}}
test_manuel={{test_manuel}}
lieu_test={{lieu_test}}
taille_tranche={{taille_tranche}}
chemins_sensibles={{chemins_sensibles}}
fichier_version={{fichier_version}}
vault={{vault}}
hook_push={{hook_push}}
hook_verification={{hook_verification}}
hook_destructif={{hook_destructif}}
navigateur={{navigateur}}
mutation={{mutation}}
mutation_delai={{mutation_delai}}
langue_publique={{langue_publique}}
version_composant={{version_composant}}
FIN
}
config="$cible/.izanagi/config.env"

actions=0
dire() {
  echo "$*"
  actions=$((actions + 1))
}

# Deletes a file, through git if it is tracked.
supprimer() {
  if git -C "$cible" ls-files --error-unmatch -- "$1" >/dev/null 2>&1; then
    git -C "$cible" rm -q -f -- "$1"
  else
    rm -f "$cible/$1"
  fi
}

# Shapes of the jalon.md lines, as the 0.1 to 0.3 templates write them.
re_ligne='^- \*\*([^*]+)\*\* : (.*)$'
re_spec='^`([^`]*)`\. Elle fait foi\.$'
re_decisions='^(.*)\. Chaque [^ ]+ y est dat'
re_plans='^`([^`]*)`, un fichier par jalon\.$'
re_chemin='^`([^`]*)`\.$'
re_verification='^`([^`]*)`\. Sa sortie'
re_test='avec `([^`]*)`, (.*)\.$'
re_taille='^un diff sous (.*) lignes, hors tests'
re_phrase='^(.*)\.$'

if [[ ! -f $config && -f $jalon ]]; then
  declare -A v=()
  non_reconnus=0
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    [[ $ligne =~ $re_ligne ]] || continue
    libelle="${BASH_REMATCH[1]}"
    reste="${BASH_REMATCH[2]}"
    reconnu=1
    case "$libelle" in
      Spec) if [[ $reste =~ $re_spec ]]; then v[spec]="${BASH_REMATCH[1]}"; else reconnu=0; fi ;;
      Décisions) if [[ $reste =~ $re_decisions ]]; then v[decisions]="${BASH_REMATCH[1]}"; else reconnu=0; fi ;;
      Plans) if [[ $reste =~ $re_plans ]]; then v[plans]="${BASH_REMATCH[1]}"; else reconnu=0; fi ;;
      "Branche principale") if [[ $reste =~ $re_chemin ]]; then v[branche]="${BASH_REMATCH[1]}"; else reconnu=0; fi ;;
      Vérification) if [[ $reste =~ $re_verification ]]; then v[verification]="${BASH_REMATCH[1]}"; else reconnu=0; fi ;;
      "Test manuel")
        if [[ $reste =~ $re_test ]]; then
          v[test_manuel]="${BASH_REMATCH[1]}"
          v[lieu_test]="${BASH_REMATCH[2]}"
        else
          reconnu=0
        fi
        ;;
      "Taille d'une tranche") if [[ $reste =~ $re_taille ]]; then v[taille_tranche]="${BASH_REMATCH[1]}"; else reconnu=0; fi ;;
      Version) if [[ $reste =~ $re_phrase ]]; then v[fichier_version]="${BASH_REMATCH[1]}"; else reconnu=0; fi ;;
      Vault)
        if [[ $reste == "non." ]]; then
          v[vault]=non
        elif [[ $reste =~ $re_chemin ]]; then
          v[vault]="${BASH_REMATCH[1]}"
        else
          reconnu=0
        fi
        ;;
      *) reconnu=0 ;;
    esac
    if [[ $reconnu -eq 0 ]]; then
      echo "unrecognised: $ligne"
      non_reconnus=$((non_reconnus + 1))
    fi
  done <"$jalon"

  projet=""
  [[ -f $cible/CLAUDE.md ]] && projet="$(sed -n '1s/^# //p' "$cible/CLAUDE.md" | tr -d '\r')"
  v[projet]="${projet:-$(basename "$cible")}"
  v[izanagi_version]=0.4.0
  v[hook_push]=bloque
  v[hook_verification]=bloque
  # 0.5 key, which the template carries: empty, and not "à compléter".
  v[chemins_sensibles]=""
  # 0.6 key, which the template carries: its default value.
  v[hook_destructif]=demande
  # 0.7 keys, which the template carries: without browser or mutation, like a
  # project set up before 0.7.
  v[navigateur]=non
  v[mutation]=non
  # 0.8 keys, which the template carries: French language, and the version is read
  # in the first component (empty key).
  v[langue_publique]=fr
  v[version_composant]=""

  # The file follows the template line by line, so that the setup finds it identical.
  mkdir -p "$cible/.izanagi"
  a_completer=()
  re_gabarit='^([a-z_]+)=\{\{[a-z_]+\}\}$'
  while IFS= read -r ligne || [[ -n $ligne ]]; do
    ligne="${ligne%$'\r'}"
    if [[ $ligne =~ $re_gabarit ]]; then
      cle="${BASH_REMATCH[1]}"
      [[ -n ${v[$cle]+x} ]] || a_completer+=("$cle")
      printf '%s=%s\n' "$cle" "${v[$cle]:-}"
    else
      printf '%s\n' "$ligne"
    fi
  done < <(gabarit_config_09) >"$config"
  dire "wrote      .izanagi/config.env"
  # Form that passes under `set -u` with an empty array, before bash 4.4.
  for cle in ${a_completer[@]+"${a_completer[@]}"}; do
    echo "to fill: $cle"
  done

  if [[ $non_reconnus -eq 0 ]]; then
    supprimer docs/agents/jalon.md
    dire "deleted    docs/agents/jalon.md"
  fi
fi

if [[ -f $config && ! -f $cible/.izanagi/.gitignore ]]; then
  cp "$gabarits/.gitignore" "$cible/.izanagi/.gitignore"
  dire "wrote      .izanagi/.gitignore"
fi

if [[ -f $cible/.izanagi/journal/.gitignore ]]; then
  supprimer .izanagi/journal/.gitignore
  dire "deleted    .izanagi/journal/.gitignore"
fi

for ancien in "$cible"/.superpowers/sdd/*/progress.md; do
  [[ -f $ancien ]] || continue
  plan="$(basename "$(dirname "$ancien")")"
  if [[ -e $cible/.izanagi/journal/$plan.md ]]; then
    echo "kept       .superpowers/sdd/$plan/progress.md: .izanagi/journal/$plan.md already exists"
    continue
  fi
  mkdir -p "$cible/.izanagi/journal"
  mv "$ancien" "$cible/.izanagi/journal/$plan.md"
  dire "moved      .superpowers/sdd/$plan/progress.md to .izanagi/journal/$plan.md"
done

[[ $actions -gt 0 ]] || echo "already migrated"
