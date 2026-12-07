#!/usr/bin/env bash
# Checks the verification contract of a project set up by install.sh.
#
#   check-contract.sh <project>
#
# Exits 0 and prints `contract: met` when everything conforms. Otherwise prints
# one line `contract: <file>: <broken rule>` per gap and exits 1. Writes nothing in
# the project.
set -euo pipefail

if [[ $# -ne 1 || ! -d $1 ]]; then
  echo "usage: check-contract.sh <project>" >&2
  exit 2
fi
projet="$(cd "$1" && pwd)"

ecarts=0
ecart() {
  echo "contract: $1: $2"
  ecarts=$((ecarts + 1))
}

harness=docs/agents/harness.md
check=scripts/check.sh
ci=.github/workflows/ci.yml
dev=scripts/dev.sh
secu=.github/workflows/security.yml

# Rule 8: harness.md exists.
if [[ ! -f $projet/$harness ]]; then
  ecart "$harness" "missing file"
  exit 1
fi

# Components and systems declared in harness.md.
noms=()
while IFS= read -r ligne; do
  ligne="${ligne%$'\r'}"
  nom="${ligne#- component: }"
  nom="${nom%% |*}"
  noms+=("$nom")
done < <(grep -E '^- component: ' "$projet/$harness" || true)
systemes="$(sed -n 's/^- \*\*Target systems\*\*: \(.*\)\.\r\{0,1\}$/\1/p' "$projet/$harness" | head -1)"

if [[ ${#noms[@]} -eq 0 ]]; then
  echo "contract: no component, nothing to check"
  exit 0
fi

# Lines of a file apart from comments (the lines that start with `#`).
sans_commentaires() { tr -d '\r' <"$1" | grep -vE '^[[:space:]]*#' || true; }

# Rule 1: check.sh exists, is executable, is valid shell.
syntaxe_ok=false
if [[ ! -f $projet/$check ]]; then
  ecart "$check" "missing file"
elif [[ ! -x $projet/$check ]]; then
  ecart "$check" "not executable"
elif ! bash -n "$projet/$check" 2>/dev/null; then
  ecart "$check" "syntax error (bash -n)"
else
  syntaxe_ok=true
fi

if [[ -f $projet/$check ]]; then
  # Rule 3: --host and --clean, alone or as an alternative (`--host|-h)`), with or
  # without quotes (`"--host")`, `'--host')`).
  gere_host=false
  for option in --host --clean; do
    if grep -qE -- "(^|[|[:space:]])[\"']?$option[\"']?[|)]" "$projet/$check"; then
      [[ $option == --host ]] && gere_host=true
    else
      ecart "$check" "does not handle $option"
    fi
  done
  # Rule 2: an unknown option exits with 2, checking nothing. It only runs if
  # check.sh reads its arguments (a `--host)` case): otherwise the script would
  # run the whole verification. Timeout: 20 s.
  if $syntaxe_ok && $gere_host; then
    code=0
    delai="${IZANAGI_CONTRACT_TIMEOUT:-20}"
    if command -v timeout >/dev/null; then
      (cd "$projet" && timeout "$delai" bash "$check" --unknown >/dev/null 2>&1) || code=$?
    else
      (cd "$projet" && bash "$check" --unknown >/dev/null 2>&1) || code=$?
    fi
    [[ $code -eq 2 ]] || ecart "$check" "an unknown option must exit with code 2 without running anything"
  fi
  # Rule 9: the secret search.
  grep -qF 'gitleaks git' "$projet/$check" || ecart "$check" "does not run the secret search (gitleaks git)"
  # Rule 11: --full, with the same search as rule 3.
  grep -qE -- "(^|[|[:space:]])[\"']?--full[\"']?[|)]" "$projet/$check" || ecart "$check" "does not handle --full"
  # Rule 10: one step per layer declared in harness.md. Only the first two fields
  # count, the command can contain any text.
  while IFS= read -r ligne; do
    ligne="${ligne%$'\r'}"
    IFS='|' read -r c_nom c_couche _ <<<"${ligne#- layer: }"
    c_nom="${c_nom#"${c_nom%%[![:space:]]*}"}"; c_nom="${c_nom%"${c_nom##*[![:space:]]}"}"
    c_couche="${c_couche#"${c_couche%%[![:space:]]*}"}"; c_couche="${c_couche%"${c_couche##*[![:space:]]}"}"
    grep -qF -- "-- $c_nom: $c_couche" "$projet/$check" || ecart "$check" "no $c_couche step for component $c_nom"
  done < <(grep -E '^- layer: ' "$projet/$harness" || true)
  # Rule 5: one section per component.
  for nom in "${noms[@]}"; do
    grep -qF -- "# --- component $nom (" "$projet/$check" || ecart "$check" "no section for component $nom"
  done
fi

# Rule 10, continued: components without any declared layer.
grep -qE '^- layer: ' "$projet/$harness" || ecart "$harness" "no declared test layer"

# Rule 4: no TO WRITE.
for f in "$check" "$ci" "$secu" "$dev"; do
  if [[ -f $projet/$f ]] && grep -qF 'TO WRITE' "$projet/$f"; then
    ecart "$f" "contains TO WRITE, to fill"
  fi
done

# Rule 6: installs without a lock file. A `pip install` with --require-hashes
# installs from a file where each package has its hash: that file stands in for
# a lock file (#113).
for f in "$check" "$ci" "$dev"; do
  [[ -f $projet/$f ]] || continue
  texte="$(sans_commentaires "$projet/$f" | grep -vE '(^|[^[:alnum:]_-])pip3? install .*--require-hashes' || true)"
  motifs=(
    '(^|[^[:alnum:]_-])npm (install|i)( |$)'
    '(^|[^[:alnum:]_-])pip3? install'
  )
  for motif in "${motifs[@]}"; do
    if grep -qE "$motif" <<<"$texte"; then
      ecart "$f" "install without a lock file: $(grep -oE "$motif" <<<"$texte" | head -1 | sed 's/^[^[:alnum:]]//') (use npm ci, uv sync --locked or a lock file)"
    fi
  done
  if grep -E '(^|[^[:alnum:]_-])uv sync' <<<"$texte" | grep -v -- '--locked' >/dev/null; then
    ecart "$f" "uv sync without a lock file: add --locked"
  fi
  if grep -E '(^|[^[:alnum:]_-])cargo (build|test|clippy)' <<<"$texte" | grep -v -- '--locked' >/dev/null; then
    ecart "$f" "cargo without a lock file: add --locked"
  fi
done

# Rule 7: the CI runs check.sh --host --full, on the systems of harness.md. The
# command stands alone on its line, after `run:` or in a `run: |` block: the line
# of the coverage job, prefixed by IZANAGI_COVERAGE=1, does not count.
#
if [[ -f $projet/$ci ]]; then
  # Read into a variable: `grep -q` exits at the first match, which breaks the pipe under pipefail.
  texte_ci="$(sans_commentaires "$projet/$ci")"
  grep -qE '^[[:space:]]*(-[[:space:]]*)?(run:[[:space:]]*)?bash scripts/check\.sh --host --full[[:space:]]*$' <<<"$texte_ci" ||
    ecart "$ci" "does not run bash scripts/check.sh --host --full"
  attendu=""
  IFS=',' read -r -a liste <<<"$systemes"
  for s in "${liste[@]}"; do
    # "linux, windows": the spaces around the commas do not count.
    s="${s//[[:space:]]/}"
    case "$s" in
      linux) attendu+="ubuntu-latest"$'\n' ;;
      windows) attendu+="windows-latest"$'\n' ;;
      macos) attendu+="macos-latest"$'\n' ;;
    esac
  done
  ligne_os="$(grep -E '^[[:space:]]*os:[[:space:]]*\[' "$projet/$ci" | head -1 || true)"
  if [[ -z $ligne_os ]]; then
    ecart "$ci" "no os: [..] line"
  else
    trouve="$(sed 's/^[^[]*\[\(.*\)\].*$/\1/' <<<"$ligne_os" | tr -d ' \r' | tr ',' '\n' | sort -u)"
    voulu="$(printf '%s' "$attendu" | sort -u)"
    [[ $trouve == "$voulu" ]] || ecart "$ci" "os: does not match the systems of $harness ($systemes)"
  fi
fi

# Rule 12: release.yml exists for every project that has components, and
# deploy.yml when the Deployment line of harness.md carries a command
# ("to define." is not one). In both: each `uses:` is pinned by a 40-character SHA
# and each job declares its permissions. Local actions (`./…`) have no SHA; a
# `docker://` image must be pinned by an `@sha256:` digest. A job is a key with
# two spaces of indentation, followed or not by a comment, under `jobs:`; deeper
# `steps:` or `with:` do not count.
deploiement="$(sed -n 's/^- \*\*Deployment\*\*: \(.*\)\r\{0,1\}$/\1/p' "$projet/$harness" | head -1)"
deploiement="${deploiement%$'\r'}"
fichiers_livraison=(.github/workflows/release.yml)
if [[ -n $deploiement && $deploiement != "to define." ]]; then
  fichiers_livraison+=(.github/workflows/deploy.yml)
fi
for f in "${fichiers_livraison[@]}"; do
  if [[ ! -f $projet/$f ]]; then
    ecart "$f" "missing file"
    continue
  fi
  while IFS= read -r action; do
    [[ -n $action ]] || continue
    case "$action" in
      ./*) continue ;;
      docker://*) [[ $action == *@sha256:* ]] && continue ;;
      *) [[ $action =~ @[0-9a-f]{40}$ ]] && continue ;;
    esac
    ecart "$f" "unpinned action: $action"
  done < <(sans_commentaires "$projet/$f" |
    sed -n 's/^[[:space:]]*\(-[[:space:]]*\)\{0,1\}uses:[[:space:]]*\([^[:space:]]*\).*$/\2/p' | tr -d "\"'")
  while IFS= read -r job; do
    [[ -n $job ]] && ecart "$f" "job $job does not declare its permissions"
  done < <(sans_commentaires "$projet/$f" | awk '
    function fin() { if (job != "" && !perm) print job }
    /^jobs:[[:space:]]*(#.*)?$/ { dans = 1; next }
    /^[^[:space:]]/ { if (dans) { fin(); job = "" } dans = 0 }
    dans && /^  [A-Za-z_][A-Za-z0-9_-]*:[[:space:]]*(#.*)?$/ { fin(); job = $1; sub(/:$/, "", job); perm = 0; next }
    dans && /^    permissions:/ { perm = 1 }
    END { if (dans) fin() }')
done

# Rule 13: ci.yml has an `analysis` job that runs semgrep scan.
if [[ -f $projet/$ci ]]; then
  sans_commentaires "$projet/$ci" | awk '
    /^  [A-Za-z_][A-Za-z0-9_-]*:[[:space:]]*(#.*)?$/ { dans = ($1 == "analysis:"); next }
    /^[^[:space:]]/ { dans = 0 }
    dans && /semgrep scan/ { trouve = 1 }
    END { exit !trouve }' || ecart "$ci" "no analysis job"
fi

if [[ $ecarts -eq 0 ]]; then
  echo "contract: met"
else
  exit 1
fi
