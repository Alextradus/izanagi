#!/usr/bin/env bash
# Tests scripts/check-contract.sh on projects set up by install.sh.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
install="$racine/scripts/install.sh"
contrat="$racine/scripts/check-contract.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echoue() { echo "FAILED: $*" >&2; exit 1; }

base=(project=essai spec=s.md test_location=ici manual_test=x version_file=y)

# poser <name> <values line>...: creates $tmp/<name> with install.sh.
poser() {
  local nom="$1"
  shift
  mkdir "$tmp/$nom"
  printf '%s\n' "${base[@]}" "$@" >"$tmp/$nom.v"
  "$install" "$tmp/$nom" "$tmp/$nom.v" >/dev/null
}

# Rust: contract met.
poser ok component='cli|.|rust|cargo run' systems=linux,windows
sortie="$("$contrat" "$tmp/ok")" || echoue "Rust refused: $sortie"
[[ $sortie == 'contract: met' ]] || echoue "Rust: output $sortie"

# The check writes nothing.
avant="$(cd "$tmp/ok" && find . -type f | sort | xargs cat | cksum)"
"$contrat" "$tmp/ok" >/dev/null
apres="$(cd "$tmp/ok" && find . -type f | sort | xargs cat | cksum)"
[[ $avant == "$apres" ]] || echoue "check-contract.sh wrote into the project"

# Without the secret search: refused.
cp -r "$tmp/ok" "$tmp/sanssecret"
sed -i '/gitleaks git/d' "$tmp/sanssecret/scripts/check.sh"
if sortie="$("$contrat" "$tmp/sanssecret")"; then echoue "check.sh without gitleaks accepted"; fi
grep -qF 'contract: scripts/check.sh: does not run the secret search (gitleaks git)' <<<"$sortie" || echoue "without gitleaks: $sortie"

# zig without filling anything: TO WRITE in check.sh and ci.yml.
poser zig component='api|.|zig|' systems=linux,windows
if sortie="$("$contrat" "$tmp/zig")"; then echoue "empty zig accepted"; fi
grep -q '^contract: scripts/check.sh: .*TO WRITE' <<<"$sortie" || echoue "zig: check.sh: $sortie"
grep -q '^contract: .github/workflows/ci.yml: .*TO WRITE' <<<"$sortie" || echoue "zig: ci.yml: $sortie"
grep -q '^contract: .github/workflows/security.yml: .*TO WRITE' <<<"$sortie" || echoue "zig: security.yml: $sortie"

# zig rempli.
sed -i 's/^\( *\)# TO WRITE: api (zig).*/\1true/' "$tmp/zig/scripts/check.sh"
sed -i 's/^\( *\)# TO WRITE: install of zig.*/\1- run: echo zig/' "$tmp/zig/.github/workflows/ci.yml"
sed -i 's/^\( *\)# TO WRITE: dependency audit of api (zig).*/\1- run: echo audit/' \
  "$tmp/zig/.github/workflows/ci.yml" "$tmp/zig/.github/workflows/security.yml"
sortie="$("$contrat" "$tmp/zig")" || echoue "filled zig refused: $sortie"

# Install without a lock file.
for ajout in 'npm install' 'pip install x' 'uv pip install -r x.txt' 'uv sync' 'cargo build'; do
  cp -r "$tmp/ok" "$tmp/nl"
  sed -i "s/^    echo \"-- cli: format\"/    $ajout\n&/" "$tmp/nl/scripts/check.sh"
  if sortie="$("$contrat" "$tmp/nl")"; then echoue "\"$ajout\" accepted"; fi
  grep -q 'lock file' <<<"$sortie" || echoue "\"$ajout\": output without a lock file: $sortie"
  rm -rf "$tmp/nl"
done
# The locked forms and the comments pass.
cp -r "$tmp/ok" "$tmp/nl"
sed -i 's/^    echo "-- cli: format"/    # npm install\n    uv sync --locked\n    npm ci\n    uv pip install --python x --require-hashes -r tools\/python\/x.txt\n&/' "$tmp/nl/scripts/check.sh"
"$contrat" "$tmp/nl" >/dev/null || echoue "locked forms refused"
rm -rf "$tmp/nl"

# os: line changed by hand.
cp -r "$tmp/ok" "$tmp/os"
sed -i 's/os: \[ubuntu-latest, windows-latest\]/os: [ubuntu-latest]/' "$tmp/os/.github/workflows/ci.yml"
if sortie="$("$contrat" "$tmp/os")"; then echoue "changed os accepted"; fi
grep -q 'ci.yml' <<<"$sortie" || echoue "os: $sortie"
rm -rf "$tmp/os"

# Rule 7: a CI that still runs `--host` alone is refused, even if the job
# couverture lance `--host --full`.
cp -r "$tmp/ok" "$tmp/r7"
sed -i 's/^\( *\)run: bash scripts\/check.sh --host --full$/\1run: bash scripts\/check.sh --host/' "$tmp/r7/.github/workflows/ci.yml"
grep -qxF '        run: bash scripts/check.sh --host' "$tmp/r7/.github/workflows/ci.yml" || echoue "rule 7: sed without effect"
if sortie="$("$contrat" "$tmp/r7")"; then echoue "CI without --full accepted"; fi
grep -qxF 'contract: .github/workflows/ci.yml: does not run bash scripts/check.sh --host --full' <<<"$sortie" || echoue "rule 7: $sortie"
# In a `run: |` block, the line alone also passes.
cp -r "$tmp/ok" "$tmp/r7b"
sed -i 's/^\( *\)run: bash scripts\/check.sh --host --full$/\1run: |\n\1  bash scripts\/check.sh --host --full/' "$tmp/r7b/.github/workflows/ci.yml"
sortie="$("$contrat" "$tmp/r7b")" || echoue "rule 7: run: | block refused: $sortie"
rm -rf "$tmp/r7" "$tmp/r7b"

# Component without a section in check.sh.
cp -r "$tmp/ok" "$tmp/sec"
sed -i 's/^# --- component cli (/# --- component autre (/' "$tmp/sec/scripts/check.sh"
if sortie="$("$contrat" "$tmp/sec")"; then echoue "missing section accepted"; fi
grep -q 'cli' <<<"$sortie" || echoue "section: $sortie"
rm -rf "$tmp/sec"

# check.sh without --host.
cp -r "$tmp/ok" "$tmp/h"
sed -i 's/--host)/--hote)/' "$tmp/h/scripts/check.sh"
if sortie="$("$contrat" "$tmp/h")"; then echoue "missing --host accepted"; fi
rm -rf "$tmp/h"

# check.sh that does not read its arguments: rule 2 is skipped, nothing sleeps.
cp -r "$tmp/ok" "$tmp/sd"
printf '#!/usr/bin/env bash\n# --- component cli (rust) ---\ncase "${1:-}" in --clean) ;; esac\nsleep 60\n' >"$tmp/sd/scripts/check.sh"
sortie="$(IZANAGI_CONTRACT_TIMEOUT=1 "$contrat" "$tmp/sd" || true)"
grep -q 'does not handle --host' <<<"$sortie" || echoue "without --host: $sortie"
grep -q 'option inconnue' <<<"$sortie" && echoue "rule 2 run without --host: $sortie"
rm -rf "$tmp/sd"

# check.sh whose unknown option branch sleeps: timeout, gap.
cp -r "$tmp/ok" "$tmp/sl"
printf '#!/usr/bin/env bash\n# --- component cli (rust) ---\ncase "${1:-}" in\n  --host|-h) ;;\n  --clean) exit 0 ;;\n  *) sleep 60 ;;\nesac\n' >"$tmp/sl/scripts/check.sh"
if sortie="$(IZANAGI_CONTRACT_TIMEOUT=1 "$contrat" "$tmp/sl")"; then echoue "timeout accepted"; fi
grep -q 'unknown option must exit with code 2' <<<"$sortie" || echoue "timeout: $sortie"
grep -qE 'does not handle --(host|clean)' <<<"$sortie" && echoue "--host|-h) unrecognised: $sortie"
rm -rf "$tmp/sl"

# Cases between quotes: `"--host")` and `'--clean')` are recognised.
cp -r "$tmp/ok" "$tmp/gu"
sed -i -e 's/^\( *\)--host)/\1"--host")/' -e "s/^\\( *\\)--clean)/\\1'--clean')/" "$tmp/gu/scripts/check.sh"
grep -qF '"--host")' "$tmp/gu/scripts/check.sh" && grep -qF "'--clean')" "$tmp/gu/scripts/check.sh" || echoue "quotes: sed without effect"
sortie="$("$contrat" "$tmp/gu")" || echoue "cases between quotes refused: $sortie"
rm -rf "$tmp/gu"

# Systems of harness.md with spaces: "linux, windows" means linux,windows.
cp -r "$tmp/ok" "$tmp/sp"
sed -i 's/^- \*\*Target systems\*\*: linux,windows\./- **Target systems**: linux, windows./' "$tmp/sp/docs/agents/harness.md"
grep -qF 'linux, windows.' "$tmp/sp/docs/agents/harness.md" || echoue "spaces: sed without effect"
sortie="$("$contrat" "$tmp/sp")" || echoue "systems with spaces refused: $sortie"
rm -rf "$tmp/sp"

# CRLF section with `npm install`: reported.
cp -r "$tmp/ok" "$tmp/cr"
sed -i 's/^    echo "-- cli: format"/    npm install/' "$tmp/cr/scripts/check.sh"
sed -i 's/$/\r/' "$tmp/cr/scripts/check.sh"
if sortie="$("$contrat" "$tmp/cr")"; then echoue "npm install in CRLF accepted"; fi
grep -q 'lock file' <<<"$sortie" || echoue "CRLF: $sortie"
rm -rf "$tmp/cr"

# Rule 10: one step per layer declared in harness.md.
poser couches component='cli|.|rust|cargo run|unit,integration,functional' systems=linux,windows \
  functional_project='e2e|bash e2e/run.sh'
sortie="$("$contrat" "$tmp/couches")" || echoue "project with three layers refused: $sortie"
[[ $sortie == 'contract: met' ]] || echoue "three layers: $sortie"
for couche in unit integration functional; do
  cp -r "$tmp/couches" "$tmp/manque"
  sed -i "/echo \"-- cli: $couche\"/d" "$tmp/manque/scripts/check.sh"
  if sortie="$("$contrat" "$tmp/manque")"; then echoue "missing $couche step accepted"; fi
  grep -qF "contract: scripts/check.sh: no $couche step for component cli" <<<"$sortie" || echoue "$couche step: $sortie"
  rm -rf "$tmp/manque"
done
cp -r "$tmp/couches" "$tmp/manque"
sed -i '/echo "-- project: functional"/d' "$tmp/manque/scripts/check.sh"
if sortie="$("$contrat" "$tmp/manque")"; then echoue "missing project step accepted"; fi
grep -qF "contract: scripts/check.sh: no functional step for component project" <<<"$sortie" || echoue "project step: $sortie"
rm -rf "$tmp/manque"

# Rule 11: check.sh handles --full.
cp -r "$tmp/ok" "$tmp/comp"
sed -i 's/--full)/--entier)/' "$tmp/comp/scripts/check.sh"
if sortie="$("$contrat" "$tmp/comp")"; then echoue "missing --full accepted"; fi
grep -qF 'contract: scripts/check.sh: does not handle --full' <<<"$sortie" || echoue "--full: $sortie"
rm -rf "$tmp/comp"

# Components and no declared layer: gap.
cp -r "$tmp/ok" "$tmp/nc"
sed -i '/^- layer: /d' "$tmp/nc/docs/agents/harness.md"
if sortie="$("$contrat" "$tmp/nc")"; then echoue "no declared layer accepted"; fi
grep -qF 'contract: docs/agents/harness.md: no declared test layer' <<<"$sortie" || echoue "no layer: $sortie"
rm -rf "$tmp/nc"

# Rules 12 and 13: release.yml, deploy.yml, pinning, permissions, analysis.
# The "ok" project set up by install.sh already passes above (contract: met).
refus() { # refus <nom> <ligne exacte attendue>
  local sortie code=0
  sortie="$("$contrat" "$tmp/$1")" || code=$?
  [[ $code -eq 1 ]] || echoue "$1: code $code instead of 1 ($sortie)"
  [[ $sortie == "$2" ]] || echoue "$1: output \"$sortie\" instead of \"$2\""
}
wf=.github/workflows

cp -r "$tmp/ok" "$tmp/r12a"
rm "$tmp/r12a/$wf/release.yml"
refus r12a 'contract: .github/workflows/release.yml: missing file'

# A deployment command requires deploy.yml.
poser deploy component='cli|.|rust|cargo run' systems=linux,windows deployment='./deploy.sh'
sortie="$("$contrat" "$tmp/deploy")" || echoue "project with a deployment refused: $sortie"
[[ $sortie == 'contract: met' ]] || echoue "deployment: $sortie"
[[ -f $tmp/deploy/$wf/deploy.yml ]] || echoue "deployment: deploy.yml not set up"
cp "$tmp/deploy/$wf/deploy.yml" "$tmp/deploiement-ok.yml"
rm "$tmp/deploy/$wf/deploy.yml"
refus deploy 'contract: .github/workflows/deploy.yml: missing file'

# "to define": no deploy.yml, no gap.
[[ ! -f $tmp/ok/$wf/deploy.yml ]] || echoue "to define: deploy.yml set up"
grep -qxF -- '- **Deployment**: to define.' "$tmp/ok/docs/agents/harness.md" || echoue "to define: line missing"

# Action without a SHA, in release.yml then in deploy.yml.
cp -r "$tmp/ok" "$tmp/r12b"
sed -i '0,/uses: actions\/checkout@[0-9a-f]\{40\}.*/s||uses: actions/checkout@v4|' "$tmp/r12b/$wf/release.yml"
refus r12b 'contract: .github/workflows/release.yml: unpinned action: actions/checkout@v4'
cp -r "$tmp/deploy" "$tmp/r12c"
sed -e 's/@[0-9a-f]\{40\} # v[0-9.]*/@main/' "$tmp/deploiement-ok.yml" >"$tmp/r12c/$wf/deploy.yml"
refus r12c 'contract: .github/workflows/deploy.yml: unpinned action: actions/checkout@main'

# Local actions and a docker:// image by digest: accepted. Docker without a digest: refused.
cp -r "$tmp/ok" "$tmp/r12d"
printf '      - uses: ./.github/actions/x\n      - uses: docker://alpine@sha256:abc\n' >>"$tmp/r12d/$wf/release.yml"
"$contrat" "$tmp/r12d" >/dev/null || echoue "local action or docker@sha256 refused"
printf '      - uses: docker://alpine:3\n' >>"$tmp/r12d/$wf/release.yml"
refus r12d 'contract: .github/workflows/release.yml: unpinned action: docker://alpine:3'

# A job without permissions (the job's name comes from release.yml, the steps:/with: keys do not count).
cp -r "$tmp/ok" "$tmp/r12e"
printf '  nouveau:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo x\n        with:\n          a: b\n' >>"$tmp/r12e/$wf/release.yml"
refus r12e 'contract: .github/workflows/release.yml: job nouveau does not declare its permissions'
# A job key followed by a comment is still a job.
cp -r "$tmp/ok" "$tmp/r12f"
printf '  nouveau: # added by hand\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo x\n' >>"$tmp/r12f/$wf/release.yml"
refus r12f 'contract: .github/workflows/release.yml: job nouveau does not declare its permissions'

# Rule 13: ci.yml without an analysis job, or whose job does not run semgrep.
cp -r "$tmp/ok" "$tmp/r13a"
sed -i 's/^  analysis:/  analyser:/' "$tmp/r13a/$wf/ci.yml"
refus r13a 'contract: .github/workflows/ci.yml: no analysis job'
cp -r "$tmp/ok" "$tmp/r13b"
sed -i 's/semgrep scan/echo scan/' "$tmp/r13b/$wf/ci.yml"
refus r13b 'contract: .github/workflows/ci.yml: no analysis job'

# harness.md deleted.
rm "$tmp/ok/docs/agents/harness.md"
if sortie="$("$contrat" "$tmp/ok")"; then echoue "missing harness.md accepted"; fi
grep -q 'harness.md' <<<"$sortie" || echoue "harness: $sortie"

# No component: nothing to check.
poser vide
sortie="$("$contrat" "$tmp/vide")" || echoue "empty project refused: $sortie"
[[ $sortie == 'contract: no component, nothing to check' ]] || echoue "empty: $sortie"

echo "check-contract.sh: all cases pass"
