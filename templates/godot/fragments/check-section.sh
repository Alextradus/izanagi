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

# gdtoolkit_install: sets gdtoolkit_env to a virtual environment holding the
# gdtoolkit of tools/python/gdtoolkit.txt, where each package is pinned with its
# hash and installed with --require-hashes (#113). The environment is kept between
# runs, in a folder named after the file's checksum: a change to the file gives
# a new one. Run from the repository's root.
gdtoolkit_install() {
  local requirements="$PWD/tools/python/gdtoolkit.txt" key
  if [[ ! -f $requirements ]]; then
    echo "-- gdtoolkit: tools/python/gdtoolkit.txt missing" >&2
    return 1
  fi
  key="$(cksum <"$requirements" | cut -d' ' -f1)"
  gdtoolkit_env="${XDG_CACHE_HOME:-$HOME/.cache}/izanagi/gdtoolkit-$key"
  [[ -f $gdtoolkit_env/.izanagi-ready ]] && return 0
  rm -rf "$gdtoolkit_env"
  uv venv -q --python 3.12 "$gdtoolkit_env"
  uv pip install -q --python "$gdtoolkit_env" --require-hashes -r "$requirements"
  touch "$gdtoolkit_env/.izanagi-ready"
}

verify_{{id}}() {
  (
    gdtoolkit_install
    # bin on Linux and macOS, Scripts on Windows.
    PATH="$gdtoolkit_env/bin:$gdtoolkit_env/Scripts:$PATH"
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
    # The addons and the import cache are not the project's code.
    mapfile -d '' scripts < <(find . -name '*.gd' -not -path './addons/*' -not -path './.godot/*' -print0)
    echo "-- {{component}}: format"
    if [[ ${#scripts[@]} -gt 0 ]]; then gdformat --check "${scripts[@]}"; fi
    echo "-- {{component}}: lint"
    if [[ ${#scripts[@]} -gt 0 ]]; then gdlint "${scripts[@]}"; fi
    echo "-- {{component}}: import"
    godot_run import --headless --path . --import
{{steps}}
  )
}
