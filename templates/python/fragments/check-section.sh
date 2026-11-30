# --- composant {{component}} ({{pile}}) ---
verifier_{{id}}() {
  (
    cd "{{chemin}}"
    echo "-- {{component}} : installation"
    uv sync --locked
    echo "-- {{component}} : format"
    uv run ruff format --check
    echo "-- {{component}} : lint"
    uv run ruff check
{{etapes}}
  )
}
