#!/usr/bin/env bash
# Tests scripts/lib.sh and scripts/state.sh: reading a key, comparing
# versions, life cycle of .izanagi/state.env, commit of the state file alone.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
state="$racine/scripts/state.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echoue() { echo "FAILED: $*" >&2; exit 1; }

# Runs a command that must exit with the expected code.
code() {
  local attendu=$1 obtenu=0
  shift
  "$@" >/dev/null 2>&1 || obtenu=$?
  [[ $obtenu -eq $attendu ]] || echoue "code $obtenu instead of $attendu: $*"
}

[[ -f $racine/scripts/lib.sh && -f $state ]] || echoue "scripts/lib.sh or scripts/state.sh missing"
# shellcheck source=../scripts/lib.sh
. "$racine/scripts/lib.sh"

# --- kv_get ---
cat >"$tmp/kv" <<'FIN'
# commentaire
decisions=la section « Décisions » de la spec

review_excluded=`a=b`, `c`
branch=main
branch=trunk
FIN
[[ $(kv_get "$tmp/kv" decisions) == 'la section « Décisions » de la spec' ]] || echoue "kv_get: spaces and quotes"
[[ $(kv_get "$tmp/kv" review_excluded) == '`a=b`, `c`' ]] || echoue "kv_get: value with = and backticks"
[[ $(kv_get "$tmp/kv" branch) == trunk ]] || echoue "kv_get: the last line wins"
sortie="$(kv_get "$tmp/kv" absente || echo "code $?")"
[[ $sortie == "code 1" ]] || echoue "kv_get: missing key: $sortie"
sortie="$(kv_get "$tmp/nulle-part" branch || echo "code $?")"
[[ $sortie == "code 1" ]] || echoue "kv_get: missing file: $sortie"
printf 'spec=docs/spec.md\r\n' >"$tmp/crlf"
[[ $(kv_get "$tmp/crlf" spec) == docs/spec.md ]] || echoue "kv_get: carriage return kept"

# --- version_lt ---
version_lt 0.3.0 0.4.0 || echoue "version_lt 0.3.0 0.4.0"
version_lt 0.10.0 0.9.0 && echoue "version_lt 0.10.0 0.9.0"
version_lt 0.4.0 0.4.0 && echoue "version_lt 0.4.0 0.4.0"
version_lt 0.4.9 1.0.0 || echoue "version_lt 0.4.9 1.0.0"
version_lt 0.08.0 0.9.0 || echoue "version_lt 0.08.0 0.9.0: leading zero read as octal"

# --- plugin_version ---
[[ $(plugin_version) =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || echoue "plugin_version: $(plugin_version)"

# --- state.sh ---
projet="$tmp/p"
mkdir -p "$projet/.izanagi"
git -C "$projet" init -q -b main
git -C "$projet" config user.email essai@example.invalid
git -C "$projet" config user.name Essai
cd "$projet"

# Outside an Izanagi project: no config.env.
code 2 bash "$state" get
message="$(bash "$state" get 2>&1 || true)"
[[ $message == 'state.sh: not an Izanagi project' ]] || echoue "message outside a project: $message"

echo 'branch=main' >.izanagi/config.env
mkdir -p "$tmp/gh-off"
printf '#!/bin/sh
exit 1
' >"$tmp/gh-off/gh"
chmod +x "$tmp/gh-off/gh"
export PATH="$tmp/gh-off:$PATH"
git add -A && git commit -q -m "cadre"

# Without a state.
code 1 bash "$state" get
[[ -z $(bash "$state" get 2>/dev/null || true) ]] || echoue "get no state affiche quelque chose"
code 0 bash "$state" clear

# Refusal of start.
code 2 bash "$state" start milestone "Mon Jalon"
code 2 bash "$state" start autre x
code 2 bash "$state" start milestone
[[ ! -e .izanagi/state.env ]] || echoue "refused start created the file"

# start.
bash "$state" start milestone essai
[[ $(bash "$state" get flow) == milestone ]] || echoue "start: flow"
[[ $(bash "$state" get name) == essai ]] || echoue "start: name"
[[ $(bash "$state" get phase) == framing ]] || echoue "start: phase of a milestone"
[[ $(bash "$state" get updated) =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$ ]] || echoue "start: updated: $(bash "$state" get updated)"
[[ $(grep -c '=' .izanagi/state.env) -eq 4 ]] || echoue "start: four keys expected: $(cat .izanagi/state.env)"
code 2 bash "$state" start milestone autre
code 1 bash "$state" get slice

# set.
bash "$state" set phase=slices slice=2
[[ $(bash "$state" get slice) == 2 && $(bash "$state" get phase) == slices ]] || echoue "set: phase and slice"
[[ $(bash "$state" get name) == essai ]] || echoue "set lost the name"
avant="$(cat .izanagi/state.env)"
code 2 bash "$state" set phase=inconnue
code 2 bash "$state" set flow=task
code 2 bash "$state" set slice=deux
code 2 bash "$state" set round=1 phase=inconnue
code 2 bash "$state" set
[[ $(cat .izanagi/state.env) == "$avant" ]] || echoue "refused set changed the file"
bash "$state" set plan=docs/plans/2026-01-01-essai.md
[[ $(bash "$state" get plan) == docs/plans/2026-01-01-essai.md ]] || echoue "set: plan"
bash "$state" get | grep -qx 'flow=milestone' || echoue "get without a key does not print the file"

# --commit: the state file alone, even with another changed file.
echo "autre" >autre.txt
git add autre.txt
bash "$state" set --commit phase=review
[[ $(git show --name-only --format= HEAD) == .izanagi/state.env ]] || echoue "--commit took other files: $(git show --name-only --format= HEAD)"
[[ $(git log -1 --format=%s) == 'chore(izanagi): state milestone essai, review' ]] || echoue "--commit: message: $(git log -1 --format=%s)"
git status --porcelain | grep -q 'autre.txt' || echoue "--commit touched autre.txt"
# Sans changement, ni commit ni nouvelle date.
bash "$state" set --commit round=1
tete="$(git rev-parse HEAD)"
maj="$(bash "$state" get updated)"
sleep 1
bash "$state" set --commit round=1
[[ $(git rev-parse HEAD) == "$tete" ]] || echoue "set --commit without a change committed"
[[ $(bash "$state" get updated) == "$maj" ]] || echoue "set without a change changed the date"
# A change made without --commit goes with the next --commit, even without a new value.
bash "$state" set round=2
bash "$state" set --commit round=2
[[ $(git rev-parse HEAD) != "$tete" ]] || echoue "set --commit did not commit a pending change"
[[ -z $(git status --porcelain -- .izanagi/state.env) ]] || echoue "state.env stays changed after set --commit"
tete="$(git rev-parse HEAD)"

# --with: the state and the journal in one commit; the journal alone when the state
# does not change; nothing when neither changes; no other file.
mkdir -p .izanagi/journal
echo "# Journal" >.izanagi/journal/essai.md
bash "$state" set --commit round=3 --with .izanagi/journal/essai.md
[[ $(git rev-list --count "$tete"..HEAD) == 1 ]] || echoue "--with: more than one commit"
[[ $(git show --name-only --format= HEAD | sort | tr '
' ' ') == '.izanagi/journal/essai.md .izanagi/state.env ' ]] || echoue "--with: files: $(git show --name-only --format= HEAD)"
[[ $(git log -1 --format=%s) == 'chore(izanagi): state milestone essai, review' ]] || echoue "--with: message: $(git log -1 --format=%s)"
git status --porcelain | grep -q 'autre.txt' || echoue "--with touched autre.txt"
tete="$(git rev-parse HEAD)"
echo "Round 3" >>.izanagi/journal/essai.md
bash "$state" set --commit round=3 --with .izanagi/journal/essai.md
[[ $(git rev-list --count "$tete"..HEAD) == 1 ]] || echoue "--with, state unchanged: not one commit"
[[ $(git show --name-only --format= HEAD) == .izanagi/journal/essai.md ]] || echoue "--with, state unchanged: files: $(git show --name-only --format= HEAD)"
[[ $(git log -1 --format=%s) == 'chore(izanagi): journal milestone essai, review' ]] || echoue "--with, state unchanged: message: $(git log -1 --format=%s)"
tete="$(git rev-parse HEAD)"
bash "$state" set --commit round=3 --with .izanagi/journal/essai.md
[[ $(git rev-parse HEAD) == "$tete" ]] || echoue "--with without a change committed"
code 2 bash "$state" set --commit round=3 --with .izanagi/journal/absent.md
code 2 bash "$state" set round=3 --with .izanagi/journal/essai.md
code 2 bash "$state" set --commit round=3 --with
[[ $(git rev-parse HEAD) == "$tete" ]] || echoue "refused --with committed"

# Keys of 0.5: risk, issue, fix, and the diagnosis and work phases.
bash "$state" set risk=high issue=42 fix=bouton-mort phase=work
[[ $(bash "$state" get risk) == high && $(bash "$state" get issue) == 42 ]] || echoue "set: risk and issue"
[[ $(bash "$state" get fix) == bouton-mort && $(bash "$state" get phase) == work ]] || echoue "set: fix and work phase"
[[ $(grep -v '^updated=' .izanagi/state.env | cut -d= -f1 | tr '\n' ' ') == 'flow name phase slice round plan risk issue fix ' ]] || echoue "order of the keys: $(cut -d= -f1 .izanagi/state.env | tr '\n' ' ')"
code 2 bash "$state" set risk=élevé
code 2 bash "$state" set risk=moyen
code 2 bash "$state" set issue=douze
code 2 bash "$state" set fix='Bouton Mort'
bash "$state" set fix=
code 1 bash "$state" get fix
grep -q '^fix=' .izanagi/state.env && echoue "set fix= did not remove the key"
[[ $(bash "$state" get risk) == high ]] || echoue "set fix= lost another key"
bash "$state" set phase=diagnosis
git add .izanagi/state.env && git commit -q -m "clés de la 0.5" -- .izanagi/state.env
tete="$(git rev-parse HEAD)"

# clear.
bash "$state" clear --commit
[[ ! -e .izanagi/state.env ]] || echoue "clear did not delete the file"
[[ $(git rev-parse HEAD) != "$tete" ]] || echoue "clear --commit did not commit"
[[ $(git log -1 --format=%s) == 'chore(izanagi): state milestone essai, end' ]] || echoue "clear --commit: message: $(git log -1 --format=%s)"
git ls-files --error-unmatch .izanagi/state.env >/dev/null 2>&1 && echoue "state.env still tracked after clear --commit"
tete="$(git rev-parse HEAD)"
code 0 bash "$state" clear --commit
[[ $(git rev-parse HEAD) == "$tete" ]] || echoue "second clear --commit committed"

# A flow outside a milestone starts in the start phase.
bash "$state" start task petit-changement --commit
[[ $(bash "$state" get phase) == start ]] || echoue "start task: phase"
[[ $(git log -1 --format=%s) == 'chore(izanagi): state task petit-changement, start' ]] || echoue "start --commit: message"

# A state written by hand, without flow or name, does not stop set.
git switch -q -c task/main-seule
printf 'phase=start\n' >.izanagi/state.env
code 0 bash "$state" set --commit round=1
[[ -z $(git status --porcelain -- .izanagi/state.env) ]] || echoue "set --commit on an incomplete state did not commit"
git switch -q -
git branch -q -D task/main-seule

# A fix starts with the diagnosis.
git switch -q -c fix/essai
bash "$state" clear --commit
bash "$state" start fix essai
[[ $(bash "$state" get phase) == diagnosis ]] || echoue "start fix: phase $(bash "$state" get phase)"
bash "$state" clear
git checkout -q -- .izanagi/state.env 2>/dev/null || true
git switch -q -
git branch -q -D fix/essai

# --- owner and restore (decisions 165, 166, 169) ---
# A fake gh keeps these tests off the network.
mkdir -p "$tmp/gh-ok" "$tmp/gh-ko"
printf '#!/bin/sh\n[ "$1 $2" = "api user" ] && echo Alextradus\n' >"$tmp/gh-ok/gh"
printf '#!/bin/sh\nexit 1\n' >"$tmp/gh-ko/gh"
chmod +x "$tmp/gh-ok/gh" "$tmp/gh-ko/gh"
cd "$tmp"
q="$tmp/q"
mkdir -p "$q/.izanagi"
git -C "$q" init -q -b main
git -C "$q" config user.email essai@example.invalid
git -C "$q" config user.name Essai
cd "$q"
echo 'branch=main' >.izanagi/config.env
git add -A && git commit -q -m "cadre"

PATH="$tmp/gh-ok:$PATH" bash "$state" start milestone jalon
[[ $(bash "$state" get owner) == Alextradus ]] || echoue "start milestone: owner"
[[ $(grep -v '^updated=' .izanagi/state.env | cut -d= -f1 | tr '\n' ' ') == 'flow name owner phase ' ]] || echoue "owner key order: $(cat .izanagi/state.env)"
bash "$state" set owner=autre-login
[[ $(bash "$state" get owner) == autre-login ]] || echoue "set owner"
code 2 bash "$state" set 'owner=a;b'
code 2 bash "$state" set 'owner=a b'
code 2 bash "$state" set owner=
[[ $(bash "$state" get owner) == autre-login ]] || echoue "refused set owner changed the file"
bash "$state" clear

# Without a login from gh, no owner. The warning only comes in group; solo stays quiet
# (and still writes the owner when gh answers, tested above).
avertissement="$(PATH="$tmp/gh-ko:$PATH" bash "$state" start milestone jalon 2>&1 >/dev/null)"
[[ -z $avertissement ]] || echoue "warning in solo: $avertissement"
code 1 bash "$state" get owner
bash "$state" clear
echo team=group >>.izanagi/config.env
avertissement="$(PATH="$tmp/gh-ko:$PATH" bash "$state" start milestone jalon 2>&1 >/dev/null)"
[[ $avertissement == 'state.sh: gh did not give the login, owner not written' ]] || echoue "warning without gh in group: $avertissement"
code 1 bash "$state" get owner
bash "$state" clear
git checkout -q -- .izanagi/config.env
# A task and a fix get no owner and no call to gh.
PATH="$tmp/gh-ok:$PATH" bash "$state" start task petit
code 1 bash "$state" get owner
bash "$state" clear
PATH="$tmp/gh-ok:$PATH" bash "$state" start fix petit
code 1 bash "$state" get owner
bash "$state" clear

# restore: two parallel slice branches merge without a conflict on state.env.
PATH="$tmp/gh-ok:$PATH" bash "$state" start milestone jalon --commit
bash "$state" set phase=slices --commit
git switch -q -c jalon
for n in 1 2; do
  git switch -q -c "jalon-t$n" jalon
  bash "$state" set --commit slice=$n round=$n risk=high
  echo "travail $n" >"t$n.txt"
  git add "t$n.txt" && git commit -q -m "tranche $n"
  code 1 bash "$state" restore branche-inconnue
  bash "$state" restore jalon
  [[ $(git log -1 --format=%s) == 'chore(izanagi): state restored from jalon' ]] || echoue "restore: message $(git log -1 --format=%s)"
  [[ $(git show --name-only --format= HEAD) == .izanagi/state.env ]] || echoue "restore took other files"
  [[ -z $(git diff jalon -- .izanagi/state.env) ]] || echoue "restore: state differs from jalon"
  code 1 bash "$state" get slice
  tete="$(git rev-parse HEAD)"
  bash "$state" restore jalon >"$tmp/sortie"
  [[ $(cat "$tmp/sortie") == 'state.sh: state already matches jalon' ]] || echoue "restore twice: $(cat "$tmp/sortie")"
  [[ $(git rev-parse HEAD) == "$tete" ]] || echoue "restore twice committed"
  [[ -z $(git status --porcelain -- .izanagi/state.env) ]] || echoue "restore left the file changed"
done
# restore --with (#110): the slice journal's closing line goes in the same commit.
git switch -q -c jalon-t3 jalon
bash "$state" set slice=3 round=1 --commit
mkdir -p .izanagi/journal
printf '# Journal\nSlice 3: merged\n' >.izanagi/journal/j-t3.md
bash "$state" restore jalon --with .izanagi/journal/j-t3.md
[[ $(git log -1 --format=%s) == 'chore(izanagi): state restored from jalon' ]] || echoue "restore --with: message $(git log -1 --format=%s)"
[[ $(git show --name-only --format= HEAD | sort | tr '
' ' ') == '.izanagi/journal/j-t3.md .izanagi/state.env ' ]] || echoue "restore --with: files $(git show --name-only --format= HEAD)"
[[ -z $(git status --porcelain) ]] || echoue "restore --with left changes: $(git status --porcelain)"
# The state already matches: the journal is committed alone.
echo "Decision: x" >>.izanagi/journal/j-t3.md
bash "$state" restore jalon --with .izanagi/journal/j-t3.md >/dev/null
[[ $(git log -1 --format=%s) == 'chore(izanagi): journal, state matches jalon' ]] || echoue "restore --with, state unchanged: message $(git log -1 --format=%s)"
[[ $(git show --name-only --format= HEAD) == .izanagi/journal/j-t3.md ]] || echoue "restore --with, state unchanged: files"
tete="$(git rev-parse HEAD)"
bash "$state" restore jalon --with .izanagi/journal/j-t3.md >/dev/null
[[ $(git rev-parse HEAD) == "$tete" ]] || echoue "restore --with with nothing to commit made a commit"
code 2 bash "$state" set slice=4 --with .izanagi/journal/j-t3.md
git switch -q jalon
git branch -q -D jalon-t3
git merge -q --no-edit jalon-t1 || echoue "merge of slice 1"
git merge -q --no-edit jalon-t2 || echoue "merge of slice 2: conflict on state.env"
[[ $(bash "$state" get phase) == slices ]] || echoue "milestone state after merges"
code 1 bash "$state" get slice
# restore: usage and a missing state.
code 2 bash "$state" restore
code 2 bash "$state" restore a b
code 2 bash "$state" restore -x
# An existing branch with no state: code 1. The root commit has none.
git branch -q sans-etat "$(git rev-list --max-parents=0 HEAD)"
code 1 bash "$state" restore sans-etat
code 1 bash "$state" restore branche-inconnue
# A branch that only exists on the remote: restore reads origin/<branch>.
git init -q --bare "$tmp/q-distant.git"
git remote add origin "$tmp/q-distant.git"
git branch -q distant-seul jalon
git push -q origin distant-seul
git branch -q -D distant-seul
git fetch -q origin
git switch -q -c essai-distant sans-etat
bash "$state" restore distant-seul
[[ -z $(git diff jalon -- .izanagi/state.env) ]] || echoue "restore from origin: state differs from jalon"
[[ $(git log -1 --format=%s) == 'chore(izanagi): state restored from distant-seul' ]] || echoue "restore from origin: message $(git log -1 --format=%s)"

cd "$projet"
# From a subfolder of the project.
mkdir -p sous/dossier && cd sous/dossier
[[ $(bash "$state" get flow) == task ]] || echoue "get from a subfolder"

echo "state.sh: all cases pass"
