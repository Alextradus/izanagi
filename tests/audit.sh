#!/usr/bin/env bash
# Tests scripts/audit.sh: run folders, check, prior, rejected, earlier, visibility and publication.
# The runs are written by the test in a trial git repository; a fake gh on the PATH
# logs its calls and the JSON it receives.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
audit="$racine/scripts/audit.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echoue() { echo "FAILED: $*" >&2; exit 1; }

[[ -f $audit ]] || echoue "scripts/audit.sh missing"

# lancer <arguments…>: fills $sortie, $erreur and $code.
lancer() {
  code=0
  sortie="$(bash "$audit" "$@" 2>"$tmp/err")" || code=$?
  erreur="$(cat "$tmp/err")"
}

projet="$tmp/p"
mkdir -p "$projet/src"
cd "$projet"
git init -q -b main
git config user.email essai@example.invalid
git config user.name Essai
git config core.autocrlf false
printf 'pub fn login() {}\n' >src/auth.rs
printf 'function find(q) { return db.query(q); }\n' >src/db.js
git add -A && git commit -q -m cadre

# ecrire_run <run>: writes a valid run, one record of each verdict.
ecrire_run() {
  local run=$1 h_auth h_db
  h_auth="$(git hash-object src/auth.rs)"
  h_db="$(git hash-object src/db.js)"
  mkdir -p "$run"
  printf '# Architecture\n\nOne Rust service.\n' >"$run/architecture.md"
  cat >"$run/ledger.md" <<'FIN'
# Ledger

| Id | Surface | Boundary | Class | State | Note |
|---|---|---|---|---|---|
| U1 | src/auth.rs | public route | missing-authorization | candidate | |
| U2 | src/db.js | public route | sql-injection | covered | |
| U3 | docs/ | none | xss | out of scope | |
FIN
  cat >"$run/findings.md" <<FIN
# Findings

### missing-authorization:src/auth.rs:crate::auth::login

**Verdict:** confirmed
**Class:** missing-authorization
**Severity:** high
**Trace:** src/auth.rs:1, src/auth.rs:1
**Principal:** anonymous user
**Boundary:** the public route
**Result:** reads any account
**Fix:** check the owner in login; test login_refuses_other_account
**Files:** src/auth.rs@$h_auth

### sql-injection:src/db.js:find

**Verdict:** rejected
**Class:** sql-injection
**Trace:** src/db.js:1
**Reason:** the caller passes a constant
**Files:** src/db.js@$h_db

### missing-authorization:src/db.js:find

**Verdict:** to validate
**Class:** missing-authorization
**Trace:** src/db.js:1
**Principal:** anonymous user
**Boundary:** the proxy
**Result:** reads any row
**Missing fact:** whether the proxy checks the session
**Check:** read the proxy configuration
**Files:** src/db.js@$h_db
FIN
  printf '# Report\n\nScope: whole repository.\nPartial: no\n' >"$run/report.md"
}

# --- new -------------------------------------------------------------------------
jour="$(date +%F)"
lancer new .izanagi/audit
[[ $code -eq 0 && $sortie == ".izanagi/audit/$jour-1" && -d $sortie ]] || echoue "new: code $code, \"$sortie\" ($erreur)"
lancer new .izanagi/audit/
[[ $code -eq 0 && $sortie == ".izanagi/audit/$jour-2" && -d $sortie ]] || echoue "new, second run: \"$sortie\" ($erreur)"
lancer new
[[ $code -eq 2 && $erreur == 'audit.sh: usage: audit.sh new <audit folder>' ]] || echoue "new without a folder: code $code, $erreur"

# --- slugs -----------------------------------------------------------------------
lancer slugs
grep -qxF missing-authorization <<<"$sortie" || echoue "slugs: missing-authorization absent"
grep -qxF sql-injection <<<"$sortie" || echoue "slugs: sql-injection absent"
[[ $(sort -u <<<"$sortie" | wc -l) -eq $(wc -l <<<"$sortie") ]] || echoue "slugs: repeated lines"

# --- check -----------------------------------------------------------------------
valide="$tmp/runs/valide"
ecrire_run "$valide"
lancer check "$valide"
[[ $code -eq 0 && $sortie == 'audit.sh: ok' ]] || echoue "check on a valid run: code $code, $sortie $erreur"

# variante <name> <sed expression> <file>: a copy of the valid run with one change.
variante() {
  rm -rf "$tmp/runs/$1"
  cp -r "$valide" "$tmp/runs/$1"
  sed -i "$2" "$tmp/runs/$1/$3"
  echo "$tmp/runs/$1"
}

# probleme <name> <sed expression> <file> <expected line>: check fails and prints the line.
probleme() {
  local run
  run="$(variante "$1" "$2" "$3")"
  lancer check "$run"
  [[ $code -eq 1 ]] || echoue "check $1: code $code, expected 1 ($sortie)"
  grep -qxF -- "$4" <<<"$sortie" || echoue "check $1: line \"$4\" absent from: $sortie"
}

probleme etat 's/| covered |/| done |/' ledger.md 'audit.sh: ledger.md: unit U2: unknown state: done'
probleme planifie 's/| covered |/| planned |/' ledger.md 'audit.sh: ledger.md: unit U2 is planned and the run is not partial'
probleme sans-partiel '/^Partial:/d' report.md 'audit.sh: report.md: no line Partial: yes or Partial: no'
probleme champ-manquant '/^\*\*Fix:\*\*/d' findings.md 'audit.sh: findings.md: missing-authorization:src/auth.rs:crate::auth::login: missing field: Fix'
probleme champ-en-trop 's/^\*\*Reason:\*\* .*/&\n**Severity:** low/' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: field not allowed for rejected: Severity'
probleme champ-double 's/^\*\*Check:\*\* .*/&\n**Check:** again/' findings.md 'audit.sh: findings.md: missing-authorization:src/db.js:find: repeated field: Check'
probleme classe-inconnue 's/^\*\*Class:\*\* sql-injection/**Class:** sql-injektion/' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: unknown class: sql-injektion'
probleme empreinte-classe 's/^### sql-injection:/### xss:/' findings.md 'audit.sh: findings.md: xss:src/db.js:find: fingerprint slug differs from the class sql-injection'
probleme trace-absente 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** src/gone.js:4|' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: traced file not found: src/gone.js'
probleme severite 's/^\*\*Severity:\*\* high/**Severity:** severe/' findings.md 'audit.sh: findings.md: missing-authorization:src/auth.rs:crate::auth::login: unknown severity: severe'
probleme verdict 's/^\*\*Verdict:\*\* rejected/**Verdict:** dismissed/' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: unknown verdict: dismissed'
probleme empreinte 's/^### sql-injection:src\/db.js:find/### sql-injection-db-find/' findings.md 'audit.sh: findings.md: sql-injection-db-find: fingerprint not of the form <class slug>:<path>:<symbol>'
probleme hors-depot 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** ../secret.txt:1|' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: traced path outside the repository: ../secret.txt'
# Trace entries (#123): a range is one entry; a bare line, backticks, prose or a reversed
# range are not.
run="$(variante trace-plage 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** src/db.js:1-3, src/auth.rs:1|' findings.md)"
lancer check "$run"
[[ $code -eq 0 && $sortie == 'audit.sh: ok' ]] || echoue "check with a trace range: code $code, $sortie"
probleme trace-nue 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** src/db.js:1, :3|' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: trace entry not of the form path:line or path:first-last: :3'
probleme trace-guillemets 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** `src/db.js:1`|' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: trace entry not of the form path:line or path:first-last: `src/db.js:1`'
probleme trace-prose 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** src/db.js:1 (the query)|' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: trace entry not of the form path:line or path:first-last: src/db.js:1 (the query)'
probleme trace-inverse 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** src/db.js:8-3|' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: trace entry not of the form path:line or path:first-last: src/db.js:8-3'
probleme trace-zero 's|^\*\*Trace:\*\* src/db.js:1$|**Trace:** src/db.js:0|' findings.md 'audit.sh: findings.md: sql-injection:src/db.js:find: trace entry not of the form path:line or path:first-last: src/db.js:0'
# A ledger row takes only a known class (#124).
probleme ligne-classe 's/| sql-injection | covered |/| sql-injektion | covered |/' ledger.md 'audit.sh: ledger.md: unit U2: unknown class: sql-injektion'
rm -rf "$tmp/runs/fichier-absent"
cp -r "$valide" "$tmp/runs/fichier-absent"
rm "$tmp/runs/fichier-absent/report.md"
lancer check "$tmp/runs/fichier-absent"
grep -qxF 'audit.sh: report.md: missing' <<<"$sortie" || echoue "check without report.md: $sortie"

# A planned unit is allowed in a partial run.
run="$(variante partiel 's/| covered |/| planned |/' ledger.md)"
sed -i 's/^Partial: no$/Partial: yes/' "$run/report.md"
lancer check "$run"
[[ $code -eq 0 ]] || echoue "check: a planned unit in a partial run: $sortie"

# An empty findings.md and CRLF line ends pass.
run="$(variante vide '1!d' findings.md)"
sed -i 's/$/\r/' "$run/ledger.md" "$run/report.md"
lancer check "$run"
[[ $code -eq 0 ]] || echoue "check: no finding and CRLF: $sortie"

lancer check "$tmp/runs/nulle-part"
[[ $code -eq 2 && $erreur == "audit.sh: run not found: $tmp/runs/nulle-part" ]] || echoue "check on a missing run: code $code, $erreur"

# --- prior -----------------------------------------------------------------------
lancer prior "$tmp/aucun"
[[ $code -eq 0 && -z $sortie ]] || echoue "prior without earlier runs: code $code, \"$sortie\""

dossier="$tmp/historique"
ecrire_run "$dossier/2026-11-02-1"
lancer prior "$dossier"
[[ $code -eq 0 ]] || echoue "prior: code $code ($erreur)"
grep -qxF "$(printf 'sql-injection:src/db.js:find\trejected\t2026-11-02-1')" <<<"$sortie" || echoue "prior: rejected record absent: $sortie"
grep -qxF "$(printf 'missing-authorization:src/auth.rs:crate::auth::login\tconfirmed\t2026-11-02-1')" <<<"$sortie" || echoue "prior: Rust symbol: $sortie"

# The newest run wins, run numbers sorted as numbers.
mkdir -p "$dossier/2026-11-02-10"
sed 's/^\*\*Verdict:\*\* rejected/**Verdict:** to validate/' "$dossier/2026-11-02-1/findings.md" >"$dossier/2026-11-02-10/findings.md"
mkdir -p "$dossier/2026-11-02-2"
cp "$dossier/2026-11-02-1/findings.md" "$dossier/2026-11-02-2/"
lancer prior "$dossier"
grep -qxF "$(printf 'sql-injection:src/db.js:find\tto validate\t2026-11-02-10')" <<<"$sortie" || echoue "prior: newest run: $sortie"
rm -rf "$dossier/2026-11-02-10" "$dossier/2026-11-02-2"

# A changed traced file drops the record; the others stay.
echo '// changed' >>src/db.js
lancer prior "$dossier"
grep -q '^sql-injection:src/db.js:find' <<<"$sortie" && echoue "prior: changed file kept: $sortie"
grep -q '^missing-authorization:src/auth.rs' <<<"$sortie" || echoue "prior: unchanged file dropped: $sortie"
git checkout -q src/db.js

# A deleted traced file drops the record, and check on the old run names it.
git rm -q src/auth.rs
lancer prior "$dossier"
grep -q '^missing-authorization:src/auth.rs' <<<"$sortie" && echoue "prior: deleted file kept: $sortie"
lancer check "$dossier/2026-11-02-1"
grep -qxF 'audit.sh: findings.md: missing-authorization:src/auth.rs:crate::auth::login: traced file not found: src/auth.rs' <<<"$sortie" || echoue "check: deleted file not named: $sortie"
git reset -q --hard

# --- rejected and earlier (#99) ---------------------------------------------------
# `rejected` lists the rejected records with their Reason, for the hunters.
lancer rejected "$dossier"
[[ $code -eq 0 ]] || echoue "rejected: code $code ($erreur)"
[[ $(grep -c . <<<"$sortie") -eq 1 ]] || echoue "rejected: expected one record: $sortie"
[[ $(cut -f1,2,3 <<<"$sortie") == "$(printf 'sql-injection:src/db.js:find	2026-11-02-1	same')" ]] || echoue "rejected: fields: $sortie"
[[ -n $(cut -f4 <<<"$sortie") && $(cut -f4 <<<"$sortie") != - ]] || echoue "rejected: Reason absent: $sortie"

# With paths: a path of another file gives nothing, the file or its folder gives the record.
lancer rejected "$dossier" src/auth.rs
[[ $code -eq 0 && -z $sortie ]] || echoue "rejected: another path: \"$sortie\""
lancer rejected "$dossier" docs src/
grep -q '^sql-injection:src/db.js:find' <<<"$sortie" || echoue "rejected: folder path: $sortie"

# A sibling of a rejected cause, under another symbol, is not an exact fingerprint: prior
# does not exclude it, rejected still shows the Reason of the root cause on that path.
lancer prior "$dossier"
grep -q 'sql-injection:src/db.js:findAll' <<<"$sortie" && echoue "prior: a sibling symbol matched: $sortie"
lancer rejected "$dossier" src/db.js
grep -q 'find' <<<"$sortie" || echoue "rejected: root cause not shown for the sibling's path: $sortie"

# A record whose files changed is listed too, marked changed.
echo '// changed' >>src/db.js
lancer rejected "$dossier" src/db.js
[[ $(cut -f3 <<<"$sortie") == changed ]] || echoue "rejected: changed file not marked: $sortie"
lancer earlier "$dossier" sql-injection:src/db.js:find
[[ $(cut -f1,2,4 <<<"$sortie") == "$(printf '2026-11-02-1	rejected	changed')" ]] || echoue "earlier: changed file: $sortie"
git checkout -q src/db.js

# A record that a newer run turned into `confirmed` is no longer rejected.
mkdir -p "$dossier/2026-11-03-1"
sed 's/^\*\*Verdict:\*\* rejected/**Verdict:** confirmed/' "$dossier/2026-11-02-1/findings.md" >"$dossier/2026-11-03-1/findings.md"
lancer rejected "$dossier"
[[ -z $sortie ]] || echoue "rejected: newest run ignored: $sortie"
rm -rf "$dossier/2026-11-03-1"

# `earlier`: the newest record of one fingerprint, run, verdict, severity, files, note.
lancer earlier "$dossier" missing-authorization:src/auth.rs:crate::auth::login
[[ $code -eq 0 ]] || echoue "earlier: code $code ($erreur)"
[[ $(cut -f1,2,3,4 <<<"$sortie") == "$(printf '2026-11-02-1	confirmed	high	same')" ]] || echoue "earlier: confirmed record: $sortie"
[[ $(cut -f5 <<<"$sortie") != - && -n $(cut -f5 <<<"$sortie") ]] || echoue "earlier: Result absent: $sortie"
lancer earlier "$dossier" sql-injection:src/db.js:find
[[ $(cut -f1,2,3,4 <<<"$sortie") == "$(printf '2026-11-02-1	rejected	-	same')" ]] || echoue "earlier: rejected record: $sortie"
lancer earlier "$dossier" sql-injection:src/db.js:unknown
[[ $code -eq 0 && -z $sortie ]] || echoue "earlier: unknown fingerprint: code $code \"$sortie\""
lancer earlier "$tmp/aucun" sql-injection:src/db.js:find
[[ $code -eq 0 && -z $sortie ]] || echoue "earlier: no run: \"$sortie\""
lancer earlier "$dossier"
[[ $code -eq 2 ]] || echoue "earlier without fingerprint: code $code"
lancer rejected
[[ $code -eq 2 ]] || echoue "rejected without folder: code $code"

# The newest record decides for `earlier` too.
mkdir -p "$dossier/2026-11-02-10"
sed 's/^\*\*Verdict:\*\* rejected/**Verdict:** to validate/' "$dossier/2026-11-02-1/findings.md" >"$dossier/2026-11-02-10/findings.md"
lancer earlier "$dossier" sql-injection:src/db.js:find
[[ $(cut -f1,2 <<<"$sortie") == "$(printf '2026-11-02-10	to validate')" ]] || echoue "earlier: newest run: $sortie"
rm -rf "$dossier/2026-11-02-10"

# --- publication, with a fake gh -------------------------------------------------
# The fake gh logs each call in $FAUX/calls and each JSON input in $FAUX/inputs.
# $FAUX_VIS: the visibility it answers. $FAUX_API: `403`, `500` or empty for the advisory
# call. $FAUX_LABELS: the labels it lists. $FAUX_FAIL: every call fails.
mkdir -p "$tmp/faux/bin"
cat >"$tmp/faux/bin/gh" <<'FAUX'
#!/usr/bin/env bash
echo "$*" >>"$FAUX/calls"
prec=""
for a in "$@"; do
  if [[ $prec == --input ]]; then cat "$a" >>"$FAUX/inputs"; fi
  prec=$a
done
[[ -z ${FAUX_FAIL:-} ]] || { echo "fake gh: HTTP 500" >&2; exit 1; }
case "$1 $2" in
  'repo view')
    if [[ $* == *visibility* ]]; then echo "$FAUX_VIS"; else echo projet; fi ;;
  'api --method')
    if [[ $3 == POST ]]; then
      case "${FAUX_API:-}" in
        403) echo 'gh: Must have admin rights to Repository. (HTTP 403)' >&2; exit 1 ;;
        404) echo 'gh: Not Found (HTTP 404)' >&2; exit 1 ;;
        500) echo 'gh: Server Error (HTTP 500)' >&2; exit 1 ;;
      esac
      echo GHSA-abcd-efgh-ijkl
    elif [[ -n ${FAUX_PATCH:-} ]]; then
      echo 'gh: Validation Failed (HTTP 422)' >&2; exit 1
    fi ;;
  'label list') printf '%s' "${FAUX_LABELS:-}" ;;
  'label create') ;;
  'issue create') echo https://github.com/o/projet/issues/57 ;;
  *) echo "fake gh: $*" >&2; exit 1 ;;
esac
FAUX
chmod +x "$tmp/faux/bin/gh"
export FAUX="$tmp/faux"
# A public repository unless a test says otherwise: advisory refuses a private one.
export FAUX_VIS=PUBLIC
path_initial="$PATH"
export PATH="$tmp/faux/bin:$PATH"
remise() { : >"$FAUX/calls"; : >"$FAUX/inputs"; }
confirme='missing-authorization:src/auth.rs:crate::auth::login'

# visibility
for paire in PUBLIC:public PRIVATE:private INTERNAL:private; do
  remise
  FAUX_VIS="${paire%%:*}" lancer visibility
  [[ $code -eq 0 && $sortie == "${paire#*:}" ]] || echoue "visibility ${paire%%:*}: code $code, \"$sortie\""
done
FAUX_FAIL=1 lancer visibility
[[ $code -eq 1 ]] || echoue "visibility, gh failing: code $code"
grep -qxF 'audit.sh: gh failed: repo view' <<<"$erreur" || echoue "visibility, gh failing: $erreur"

# advisory: summary, severity, description, then the collaborators.
remise
lancer advisory "$valide" "$confirme" alice bob-2
[[ $code -eq 0 && $sortie == GHSA-abcd-efgh-ijkl ]] || echoue "advisory: code $code, \"$sortie\" ($erreur)"
grep -q '"summary":"missing-authorization: src/auth.rs"' "$FAUX/inputs" || echoue "advisory: summary: $(cat "$FAUX/inputs")"
grep -q '"severity":"high"' "$FAUX/inputs" || echoue "advisory: severity: $(cat "$FAUX/inputs")"
grep -q '### Principal\\n\\nanonymous user' "$FAUX/inputs" || echoue "advisory: description: $(cat "$FAUX/inputs")"
grep -q '"ecosystem":"other","name":"projet"' "$FAUX/inputs" || echoue "advisory: vulnerabilities: $(cat "$FAUX/inputs")"
grep -qF '{"collaborating_users":["alice","bob-2"]}' "$FAUX/inputs" || echoue "advisory: collaborators: $(cat "$FAUX/inputs")"
grep -q '^api --method PATCH repos/{owner}/{repo}/security-advisories/GHSA-abcd-efgh-ijkl ' "$FAUX/calls" || echoue "advisory: PATCH: $(cat "$FAUX/calls")"
[[ $(grep -c '^api --method POST ' "$FAUX/calls") -eq 1 ]] || echoue "advisory: one POST expected: $(cat "$FAUX/calls")"

# The collaborators refused: the draft's id still reaches the skill.
remise
FAUX_PATCH=1 lancer advisory "$valide" "$confirme" alice
[[ $code -eq 1 && $sortie == GHSA-abcd-efgh-ijkl ]] || echoue "advisory, PATCH failing: code $code, \"$sortie\""
grep -qxF 'audit.sh: gh failed: api security-advisories collaborators; draft GHSA-abcd-efgh-ijkl created without them' <<<"$erreur" || echoue "advisory, PATCH failing: $erreur"

# Quotes, backslashes and control characters in a record give valid JSON text.
run="$(variante echappe 's/^\*\*Result:\*\* reads any account/**Result:** reads "any" C:\\data\x07 account/' findings.md)"
remise
lancer advisory "$run" "$confirme"
[[ $code -eq 0 ]] || echoue "advisory, escaping: code $code ($erreur)"
grep -qF '\n\nreads \"any\" C:\\data account\n' "$FAUX/inputs" || echoue "advisory, escaping: $(cat "$FAUX/inputs")"

# A confirmed record with an empty section is not published.
run="$(variante sans-fix '/^\*\*Fix:\*\*/d' findings.md)"
for c in advisory issue; do
  remise
  FAUX_VIS=PRIVATE lancer "$c" "$run" "$confirme"
  [[ $code -eq 2 && $erreur == "audit.sh: $confirme: missing field: Fix" && ! -s $FAUX/calls ]] || echoue "$c without Fix: code $code, $erreur"
done

# Without a login, no PATCH.
remise
lancer advisory "$valide" "$confirme"
[[ $code -eq 0 ]] || echoue "advisory without a login: code $code ($erreur)"
grep -q PATCH "$FAUX/calls" && echoue "advisory without a login: PATCH sent"

# A user who is not admin.
remise
FAUX_API=403 lancer advisory "$valide" "$confirme"
[[ $code -eq 1 ]] || echoue "advisory 403: code $code"
grep -qxF 'audit.sh: advisory refused: admin role needed' <<<"$erreur" || echoue "advisory 403: $erreur"
# A 404 does not prove a missing role (#100).
FAUX_API=404 lancer advisory "$valide" "$confirme"
[[ $code -eq 1 ]] && grep -qxF 'audit.sh: advisory refused: security advisories not available on this repository, or no admin role' <<<"$erreur" || echoue "advisory 404: code $code, $erreur"
FAUX_API=500 lancer advisory "$valide" "$confirme"
[[ $code -eq 1 ]] && grep -qxF 'audit.sh: gh failed: api security-advisories' <<<"$erreur" || echoue "advisory 500: code $code, $erreur"

# A private repository: no advisory, and the message points to `issue` (#100).
remise
FAUX_VIS=PRIVATE lancer advisory "$valide" "$confirme"
[[ $code -eq 2 && $erreur == 'audit.sh: advisory refused: the repository is private, publish an issue with audit.sh issue' ]] || echoue "advisory on a private repository: code $code, $erreur"
grep -q 'api --method' "$FAUX/calls" && echoue "advisory on a private repository: advisory requested"

# A login of the wrong shape.
remise
lancer advisory "$valide" "$confirme" 'al ice'
[[ $code -eq 2 && $erreur == 'audit.sh: login refused: al ice' && ! -s $FAUX/calls ]] || echoue "advisory, bad login: code $code, $erreur"

# issue: creates the label when missing, then the issue.
remise
FAUX_VIS=PRIVATE FAUX_LABELS='' lancer issue "$valide" "$confirme"
[[ $code -eq 0 && $sortie == 57 ]] || echoue "issue: code $code, \"$sortie\" ($erreur)"
grep -qxF 'label create security --color B60205 --description Failing security check' "$FAUX/calls" || echoue "issue: label: $(cat "$FAUX/calls")"
grep -q '^issue create --label security --title Security: missing-authorization in src/auth.rs --body-file ' "$FAUX/calls" || echoue "issue: create: $(cat "$FAUX/calls")"
[[ $(grep -n 'label create' "$FAUX/calls" | cut -d: -f1) -lt $(grep -n 'issue create' "$FAUX/calls" | cut -d: -f1) ]] || echoue "issue: label after the issue"

# The label exists: no creation.
remise
FAUX_VIS=PRIVATE FAUX_LABELS=$'security\nslice\n' lancer issue "$valide" "$confirme"
[[ $code -eq 0 ]] || echoue "issue, label present: code $code ($erreur)"
grep -q 'label create' "$FAUX/calls" && echoue "issue: label created again"

# A public repository: no issue.
remise
FAUX_VIS=PUBLIC lancer issue "$valide" "$confirme"
[[ $code -eq 2 && $erreur == 'audit.sh: issue refused: the repository is public' ]] || echoue "issue on a public repository: code $code, $erreur"
grep -q 'issue create' "$FAUX/calls" && echoue "issue on a public repository: issue created"

# Neither command publishes a record that is not confirmed, nor sends a gh call.
for c in advisory issue; do
  remise
  lancer "$c" "$valide" 'missing-authorization:src/db.js:find'
  [[ $code -eq 2 && $erreur == 'audit.sh: missing-authorization:src/db.js:find is not confirmed' ]] || echoue "$c on a record to validate: code $code, $erreur"
  [[ ! -s $FAUX/calls ]] || echoue "$c on a record to validate: gh called: $(cat "$FAUX/calls")"
  lancer "$c" "$valide" 'xss:src/none.js:f'
  [[ $code -eq 2 && ! -s $FAUX/calls ]] || echoue "$c on an absent fingerprint: code $code, $erreur"
done
export PATH="$path_initial"

lancer
[[ $code -eq 2 ]] || echoue "without a subcommand: code $code"

echo "audit.sh: all cases pass"
