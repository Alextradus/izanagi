# --- component {{component}} ({{stack}}) ---
# godot_run <label> <argument>…: runs godot and prints its output. Fails on a
# non-zero exit code, and also on a line holding `SCRIPT ERROR` or `Parse Error`:
# Godot can exit with 0 after a script error.
godot_run() {
  local label="$1" output code=0
  shift
  output="$(godot "$@" 2>&1)" || code=$?
  printf '%s\n' "$output"
  if [[ $code -ne 0 ]]; then
    echo "-- godot $label: exit code $code" >&2
    return 1
  fi
  if grep -E 'SCRIPT ERROR|Parse Error' <<<"$output" >&2; then
    echo "-- godot $label: script error" >&2
    return 1
  fi
}

verify_{{id}}() {
  (
    cd "{{path}}"
    echo "-- {{component}}: godot version"
    if [[ ! -f .godot-version ]]; then
      echo "-- {{component}}: .godot-version missing" >&2
      exit 1
    fi
    wanted="$(tr -d '[:space:]' <.godot-version)"
    found="$(godot --version 2>/dev/null | head -1 | tr -d '\r')" || found=""
    # `godot --version` prints `4.3.stable.official.<hash>`.
    if [[ $found != "$wanted".stable* ]]; then
      echo "-- {{component}}: godot ${found:-missing} does not match .godot-version $wanted" >&2
      exit 1
    fi
    # gdtoolkit 4.5.0 (https://pypi.org/project/gdtoolkit/, read on 2026-12-04).
    # The addons and the import cache are not the project's code.
    mapfile -d '' scripts < <(find . -name '*.gd' -not -path './addons/*' -not -path './.godot/*' -print0)
    echo "-- {{component}}: format"
    if [[ ${#scripts[@]} -gt 0 ]]; then uvx --from gdtoolkit==4.5.0 gdformat --check "${scripts[@]}"; fi
    echo "-- {{component}}: lint"
    if [[ ${#scripts[@]} -gt 0 ]]; then uvx --from gdtoolkit==4.5.0 gdlint "${scripts[@]}"; fi
    echo "-- {{component}}: import"
    godot_run import --headless --path . --import
{{steps}}
  )
}
