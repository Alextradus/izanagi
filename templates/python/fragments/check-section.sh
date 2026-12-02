# --- component {{component}} ({{stack}}) ---
verify_{{id}}() {
  (
    cd "{{path}}"
    echo "-- {{component}}: install"
    uv sync --locked
    echo "-- {{component}}: format"
    uv run ruff format --check
    echo "-- {{component}}: lint"
    uv run ruff check
{{steps}}
  )
}
