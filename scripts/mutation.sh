#!/usr/bin/env bash
# Mutation pass on the diff of a project set up by install.sh.
#
#   mutation.sh <project> <base>
#
# Reads `mutation` and `mutation_timeout` (minutes) in .izanagi/config.env: a missing
# `mutation` key means `no`. For each component of docs/agents/harness.md that has a
# code file in `git diff <base>...HEAD`, runs its stack's tool in its folder, on the
# tests of the unit and integration layers. The timeout is shared: each component
# gets what is left.
#
# Prints one line per survivor, `survivor | <component> | <file>:<line> | <mutation>`,
# one line per component not mutated, `not mutated | <component> | <reason>`, then
# `mutation: <n> survivors`. Never makes the verification fail: exits with 0, except
# on a wrong usage (code 2).
#
# IZANAGI_MUTATION_DELAI=<seconds> replaces `mutation_timeout`, for trials.
#
# Facts read on 2026-11-19:
# - cargo-mutants: `--in-diff DIFF_FILE` only tests the mutants that touch the changed
#   regions of the diff. The diff's file names carry the `b/` prefix of `git diff`,
#   or none. A diff without Rust code gives no mutant.
#   https://mutants.rs/in-diff.html
# - cargo-mutants: `--output <folder>` creates `mutants.out` in that folder (the
#   source folder by default), and an existing `mutants.out` becomes `mutants.out.old`.
#   `missed.txt` there lists the missed mutants, that is survivors, one per line.
#   https://mutants.rs/mutants-out.html and src/options.rs of
#   https://github.com/sourcefrog/cargo-mutants
# - cargo-mutants: a `missed.txt` line is written with `mutant.name(true)`,
#   for example `src/process.rs:213:9: replace ProcessStatus::is_success -> bool with true`
#   (src/output.rs and its tests, same repository).
# - cargo-mutants, exit codes: 0 all mutants caught, 1 wrong usage, 2 missed mutants,
#   3 tests timed out, 4 baseline tests failing (no mutant tested), 5 `--in-diff`
#   diff that does not match the tree, 6 invalid diff, 70 internal error.
#   https://mutants.rs/exit-codes.html
# - Stryker: `--mutate` takes a list of files or patterns separated by commas,
#   `--reporters` a list of reporters. The `json` reporter writes
#   `reports/mutation/mutation.json` without indentation, which grep and sed cannot
#   read safely: the script reads the `clear-text` report on standard output.
#   https://stryker-mutator.io/docs/stryker-js/configuration/ and
#   packages/core/src/reporters/json-reporter.ts of https://github.com/stryker-mutator/stryker-js
# - Stryker, `clear-text` report: a surviving mutant shows as `[Survived] <mutator>`,
#   then `<file>:<line>:<column>`, then the original (`-   `) and mutated (`+   `)
#   lines, in ANSI colours that the script removes.
#   packages/core/src/reporters/clear-text-reporter.ts of the same repository.
# - Stryker and Vitest: the Vitest runner's page describes no option to choose
#   Vitest projects (`test.projects`). The fact is not established: Stryker runs the
#   whole Vitest configuration, functional layer included if it is a Vitest project.
#   `vitest.related` (true by default) limits the tests to those related to the
#   mutated files. https://stryker-mutator.io/docs/stryker-js/vitest-runner/
# - Stryker: `--testRunner <name>` chooses the test runner, `command` by default,
#   which runs `npm test` for each mutant. The Vitest runner is the
#   `@stryker-mutator/vitest-runner` package, chosen by `--testRunner vitest`, and
#   Stryker loads the `@stryker-mutator/*` packages of node_modules by itself. Read on
#   2026-11-19: https://stryker-mutator.io/docs/stryker-js/configuration/ and
#   https://stryker-mutator.io/docs/stryker-js/vitest-runner/
# - git quotes a non-ASCII path between double quotes, in octal, unless
#   `core.quotePath=false`. https://git-scm.com/docs/git-config#Documentation/git-config.txt-corequotePath
# - mutmut: `mutmut run [names]` filters the mutants by fnmatch pattern. A mutant's
#   name is `<module>.<mutated function>`, where the module is the file's path
#   without `.py`, the `/` changed into `.` and a `src.` prefix removed; `.__init__.`
#   becomes `.`. Mutated functions start with `x` (`x_sum__mutmut_1`).
#   src/mutmut/__main__.py and src/mutmut/utils/format_utils.py of https://github.com/boxed/mutmut
# - mutmut keeps its results in `mutants/`. `mutmut results` prints
#   `    <name>: <state>`, the `survived` state coming from the tests' exit code 0.
#   `mutmut show <name>` prints `# <name>: <state>` then a diff of that function only:
#   its line numbers start at the function, not the file. The script therefore looks
#   for the original line in the file. src/mutmut/__main__.py, stats.py and
#   mutation/diff_apply.py of the same repository; https://mutmut.readthedocs.io/en/latest/
# - mutmut chooses its tests through the `pytest_add_cli_args_test_selection`
#   configuration of pyproject.toml, with no command-line option (configuration.py).
#   pytest adds `PYTEST_ADDOPTS` to its command line, and `--ignore=<path>` leaves a
#   folder out of collection: the script thus leaves out `tests/fonctionnels`.
#   https://docs.pytest.org/en/stable/example/simple.html and
#   https://docs.pytest.org/en/stable/example/pythoncollection.html
set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if [[ $# -ne 2 ]]; then
  echo "usage: mutation.sh <project> <base>" >&2
  exit 2
fi
cible="$(cd "$1" 2>/dev/null && pwd)" || {
  echo "mutation.sh: folder not found: $1" >&2
  exit 2
}
point=$2
if ! git -C "$cible" rev-parse --verify -q "$point^{commit}" >/dev/null 2>&1; then
  echo "mutation.sh: base not found: $point" >&2
  exit 2
fi
config="$cible/.izanagi/config.env"
harness="$cible/docs/agents/harness.md"

if [[ $(kv_get "$config" mutation 2>/dev/null || true) != yes ]]; then
  echo "mutation: disabled"
  exit 0
fi
delai="$(kv_get "$config" mutation_timeout 2>/dev/null || true)"
[[ $delai =~ ^[0-9]+$ ]] || delai=15
budget=$((10#$delai * 60))
[[ ${IZANAGI_MUTATION_DELAI:-} =~ ^[0-9]+$ ]] && budget=$IZANAGI_MUTATION_DELAI

trim() { # trim <texte> : sans espaces de bord
  local t=$1
  t="${t#"${t%%[![:space:]]*}"}"
  printf '%s' "${t%"${t##*[![:space:]]}"}"
}

# code_a_muter <stack> <file>: returns 0 if the file, relative to the component, is
# code the stack's tool mutates. Tests, documentation and configuration are not.
#
code_a_muter() {
  local f=$2
  case "$1" in
    rust)
      [[ $f == *.rs && $f != tests/* && $f != */tests/* && $f != benches/* && $f != */benches/* ]]
      ;;
    typescript)
      case "$f" in
        *.d.ts | *.test.* | *.spec.* | *.config.* | tests/* | */tests/* | e2e/* | */e2e/*) return 1 ;;
        *.ts | *.tsx | *.mts | *.cts | *.js | *.jsx | *.mjs | *.cjs) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    python)
      case "$f" in
        tests/* | */tests/* | test_*.py | */test_*.py | *_test.py | conftest.py | */conftest.py) return 1 ;;
        *.py) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    *)
      [[ $f != *.md && $f != docs/* ]]
      ;;
  esac
}

# Components that have code in the diff. The paths are read in the component's
# folder (`--relative`): cargo-mutants and the other tools run there.
noms=() chemins=() piles=() fichiers=()
if [[ -f $harness ]]; then
  while IFS='|' read -r nom chemin pile _; do
    nom="$(trim "${nom#- composant :}")"
    chemin="$(trim "$chemin")"
    pile="$(trim "$pile")"
    [[ -z $chemin ]] && chemin=.
    [[ -d $cible/$chemin ]] || continue
    liste=""
    while IFS= read -r f; do
      [[ -n $f ]] && code_a_muter "$pile" "$f" && liste+="$f"$'\n'
    done < <(git -C "$cible/$chemin" -c core.quotePath=false diff --relative --name-only --diff-filter=d "$point...HEAD" 2>/dev/null)
    [[ -n $liste ]] || continue
    noms+=("$nom")
    chemins+=("$chemin")
    piles+=("$pile")
    fichiers+=("$liste")
  done < <(grep -E '^- composant : ' "$harness" | tr -d '\r')
fi
if [[ ${#noms[@]} -eq 0 ]]; then
  echo "mutation: nothing to mutate"
  exit 0
fi

travail="$(mktemp -d)"
trap 'rm -rf "$travail"' EXIT
fin=$(($(date +%s) + budget))
echappement=$'\033'

# natif <path>: the path readable by a Windows program (`C:/…`) when cygpath exists,
# as is otherwise. cargo thus receives paths of the temporary folder.
natif() {
  if command -v cygpath >/dev/null; then cygpath -m "$1"; else printf '%s' "$1"; fi
}

# lancer <log> <command>…: runs the command with the remaining time, output into the
# log. Returns 124 if the time runs out before or during the command. Without
# `timeout`, the command runs unbounded, as in check-contract.sh.
lancer() {
  local journal=$1 restant
  shift
  restant=$((fin - $(date +%s)))
  ((restant > 0)) || return 124
  if command -v timeout >/dev/null; then
    timeout "${restant}s" "$@" >"$journal" 2>&1
  else
    "$@" >"$journal" 2>&1
  fi
}

# Results of a component: one line `<file>\t<line>\t<mutation>` per survivor, the
# file relative to the component.
resultats_rust() { # resultats_rust <missed.txt>
  sed -n 's/^\([^:]*\):\([0-9]*\):[0-9]*: \(.*\)$/\1\t\2\t\3/p' "$1" | tr -d '\r'
}
resultats_typescript() { # resultats_typescript <journal> <dossier>
  sed "s/$echappement\[[0-9;]*m//g" "$1" | tr -d '\r' | awk -v dossier="$2/" '
    function sortir(remplacement) {
      fichier = lieu
      sub(/:[0-9]+$/, "", fichier)
      ligne = fichier
      sub(/^.*:/, "", ligne)
      sub(/:[0-9]+$/, "", fichier)
      if (index(fichier, dossier) == 1) fichier = substr(fichier, length(dossier) + 1)
      printf "%s\t%s\t%s%s\n", fichier, ligne, mutateur, remplacement
      etat = 0
    }
    etat == 2 && /^\+   / {
      r = substr($0, 5)
      sub(/^[ \t]+/, "", r)
      sub(/[ \t]+$/, "", r)
      sortir(" : " r)
      next
    }
    etat == 2 && !/^-   / { sortir("") }
    /^\[[^]]*Survived\] / {
      mutateur = $0
      sub(/^\[[^]]*\] /, "", mutateur)
      etat = 1
      next
    }
    etat == 1 { lieu = $0; etat = 2; next }
    END { if (etat == 2) sortir("") }
  '
}
# ligne_dans <file> <text>: number of the file's first line equal to the text, edge
# spaces ignored; `?` without a match.
ligne_dans() {
  awk -v t="$2" '
    BEGIN { sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t) }
    { l = $0; sub(/\r$/, "", l); sub(/^[ \t]+/, "", l); sub(/[ \t]+$/, "", l) }
    l == t { print NR; trouve = 1; exit }
    END { if (!trouve) print "?" }
  ' "$1"
}

survivants=0
for i in "${!noms[@]}"; do
  nom=${noms[i]}
  chemin=${chemins[i]}
  pile=${piles[i]}
  dossier="$cible/$chemin"
  prefixe=""
  [[ $chemin != . ]] && prefixe="${chemin%/}/"
  mapfile -t liste < <(printf '%s' "${fichiers[i]}")
  case "$pile" in
    rust) sonde=(cargo mutants --version) ;;
    typescript) sonde=(npx --no-install stryker --version) ;;
    python) sonde=(uv run mutmut --version) ;;
    *)
      echo "not mutated | $nom | stack without a tool"
      continue
      ;;
  esac
  if ((fin - $(date +%s) <= 0)); then
    echo "not mutated | $nom | timeout"
    continue
  fi
  if ! (cd "$dossier" && "${sonde[@]}" >/dev/null 2>&1); then
    echo "not mutated | $nom | missing tool"
    continue
  fi

  journal="$travail/$i.log"
  trouves="$travail/$i.survivants"
  : >"$trouves"
  code=0
  case "$pile" in
    rust)
      # The functional tests need the `fonctionnel` feature (required-features):
      # without `--features`, cargo skips them, and cargo-mutants only runs the unit
      # and integration layers.
      git -C "$dossier" diff --relative "$point...HEAD" >"$travail/$i.diff" 2>/dev/null
      (cd "$dossier" && lancer "$journal" cargo mutants --in-diff "$(natif "$travail/$i.diff")" --output "$(natif "$travail/$i.out")") || code=$?
      # 0, 2 and 3 give results, and 124 comes from timeout. The other codes are a
      # failure, even with a missed.txt (empty after a code 4).
      case "$code" in
        0 | 2 | 3 | 124) ;;
        *)
          echo "not mutated | $nom | tool failure (code $code)"
          continue
          ;;
      esac
      if [[ -f $travail/$i.out/mutants.out/missed.txt ]]; then
        resultats_rust "$travail/$i.out/mutants.out/missed.txt" >"$trouves"
      elif [[ $code -ne 124 ]]; then
        echo "not mutated | $nom | tool failure (code $code)"
        continue
      fi
      ;;
    typescript)
      mutate="$(IFS=,; printf '%s' "${liste[*]}")"
      (cd "$dossier" && lancer "$journal" npx --no-install stryker run --testRunner vitest --mutate "$mutate" --reporters clear-text) || code=$?
      if [[ $code -ne 0 && $code -ne 124 ]]; then
        echo "not mutated | $nom | tool failure (code $code)"
        continue
      fi
      resultats_typescript "$journal" "$dossier" >"$trouves"
      ;;
    python)
      declare -A module_de=()
      motifs=()
      for f in "${liste[@]}"; do
        m="${f%.py}"
        m="${m//\//.}"
        m="${m#src.}"
        m="${m%.__init__}"
        module_de[$m]=$f
        motifs+=("$m.x*")
      done
      (cd "$dossier" && PYTEST_ADDOPTS="${PYTEST_ADDOPTS:+$PYTEST_ADDOPTS }--ignore=tests/fonctionnels" \
        lancer "$journal" uv run mutmut run "${motifs[@]}") || code=$?
      # After the timeout, `mutmut results` would still take time: nothing is read.
      if [[ $code -ne 124 ]]; then
        if ! (cd "$dossier" && uv run mutmut results >"$travail/$i.res" 2>/dev/null); then
          echo "not mutated | $nom | tool failure (code $code)"
          unset module_de
          continue
        fi
        while IFS= read -r mutant; do
          m="${mutant%.*}"
          [[ -n ${module_de[$m]+x} ]] || continue
          f=${module_de[$m]}
          origine="$(cd "$dossier" && uv run mutmut show "$mutant" 2>/dev/null | tr -d '\r' |
            sed -n '/^@@/,$p' | sed -n 's/^-\(.*\)$/\1/p' | head -1)"
          ligne="?"
          [[ -n $origine && -f $dossier/$f ]] && ligne="$(ligne_dans "$dossier/$f" "$origine")"
          printf '%s\t%s\t%s\n' "$f" "$ligne" "$mutant" >>"$trouves"
        done < <(tr -d '\r' <"$travail/$i.res" | sed -n 's/^ *\([^ :]*\): survived$/\1/p')
      fi
      unset module_de
      ;;
  esac
  while IFS=$'\t' read -r f ligne texte; do
    [[ -n $f ]] || continue
    echo "survivor | $nom | $prefixe$f:$ligne | $texte"
    survivants=$((survivants + 1))
  done <"$trouves"
  [[ $code -eq 124 ]] && echo "not mutated | $nom | timeout"
done
echo "mutation: $survivants survivors"
exit 0
