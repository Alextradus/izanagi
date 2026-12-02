#!/usr/bin/env bash
# Tests scripts/risk.sh: level kept for a diff, sensitive paths, refusals.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
risk="$racine/scripts/risk.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echoue() { echo "FAILED: $*" >&2; exit 1; }

[[ -f $risk ]] || echoue "scripts/risk.sh missing"

# lancer <arguments…>: fills $sortie, $erreur and $code.
lancer() {
  code=0
  sortie="$(bash "$risk" "$@" 2>"$tmp/err")" || code=$?
  erreur="$(cat "$tmp/err")"
}

# attend <level> <arguments…>: risk.sh exits with 0 and prints this level.
attend() {
  local niveau=$1
  shift
  lancer "$@"
  [[ $code -eq 0 && $sortie == "$niveau" ]] || echoue "risk.sh $*: code $code, output \"$sortie\", expected \"$niveau\" ($erreur)"
}

regler() { # regler <value of sensitive_paths>, or nothing to remove the key
  sed -i '/^sensitive_paths=/d' .izanagi/config.env
  if [[ $# -eq 1 ]]; then printf 'sensitive_paths=%s\n' "$1" >>.izanagi/config.env; fi
}

projet="$tmp/p"
mkdir -p "$projet/.izanagi" "$projet/db/migrations" "$projet/src/auth/jetons" "$projet/mes docs"
cd "$projet"
git init -q -b main
git config user.email essai@example.invalid
git config user.name Essai
echo 'branch=main' >.izanagi/config.env
echo a >README.md
git add -A && git commit -q -m cadre
git switch -q -c task/x
echo b >>README.md
echo c >db/migrations/001.sql
echo d >src/auth/jetons/lire.txt
echo e >"mes docs/guide.md"
git add -A && git commit -q -m changement

# Without a sensitive_paths key: the declared level, normal by default.
attend normal main
attend low main low
attend high main high
[[ -z $erreur ]] || echoue "without a sensitive path, the error output is not empty: $erreur"

# Empty key.
regler ''
attend low main low

# A sensitive path raises the level and is named.
regler 'db/migrations/*'
attend high main low
[[ $erreur == 'risk.sh: sensitive path: db/migrations/001.sql' ]] || echoue "sensitive path badly named: $erreur"
attend high main

# The star also covers the subfolders.
regler 'src/auth/*'
attend high main low
grep -qxF 'risk.sh: sensitive path: src/auth/jetons/lire.txt' <<<"$erreur" || echoue "star and subfolder: $erreur"

# Two patterns, spaces around the comma, a pattern with a space.
regler 'secrets/* , mes docs/*,db/migrations/*'
attend high main normal
[[ $(grep -c '^risk.sh: sensitive path: ' <<<"$erreur") -eq 2 ]] || echoue "two sensitive paths expected: $erreur"
grep -qxF 'risk.sh: sensitive path: mes docs/guide.md' <<<"$erreur" || echoue "pattern with a space: $erreur"

# A pattern that touches no file of the diff.
regler 'secrets/*'
attend low main low

# A sensitive file outside the diff does not count.
regler 'README.md'
attend high main low
git switch -q main
attend low main low
git switch -q task/x

# A file moved out of a sensitive folder counts by its old path.
git switch -q -c task/deplace main
mkdir -p db/migrations docs
echo "create table t (id integer primary key, nom text not null, cree timestamp);" >db/migrations/000.sql
git add db && git commit -q -m "migration"
git tag avant-deplacement
git mv db/migrations/000.sql docs/000.sql
git commit -q -m "déplacement"
regler 'db/migrations/*'
attend high avant-deplacement low
grep -qxF 'risk.sh: sensitive path: db/migrations/000.sql' <<<"$erreur" || echoue "file moved out of a sensitive folder: $erreur"

# Without a common ancestor, the script refuses instead of returning the declared level.
orphelin="$(git commit-tree "$(git hash-object -t tree /dev/null)" -m racine)"
lancer "$orphelin" low
[[ $code -eq 2 && -z $sortie && $erreur == "risk.sh: no common ancestor between $orphelin and HEAD" ]] || echoue "without a common ancestor: code $code, output \"$sortie\", $erreur"
git switch -q task/x

# Refus.
lancer main moyen
[[ $code -eq 2 && $erreur == 'risk.sh: level refused: moyen' ]] || echoue "unknown level: code $code, $erreur"
lancer nulle-part
[[ $code -eq 2 && $erreur == 'risk.sh: base not found: nulle-part' ]] || echoue "wrong fixed point: code $code, $erreur"
lancer
[[ $code -eq 2 && $erreur == 'usage: risk.sh <base> [low|normal|high]' ]] || echoue "without an argument: code $code, $erreur"
cd "$tmp" && lancer main
[[ $code -eq 2 && $erreur == 'risk.sh: not an Izanagi project' ]] || echoue "outside a project: code $code, $erreur"

echo "risk.sh: all cases pass"
