# --- composant {{component}} ({{pile}}) ---
verifier_{{id}}() {
  (
    cd "{{chemin}}"
    echo "-- {{component}} : format"
    cargo fmt --all --check
    echo "-- {{component}} : clippy"
    cargo clippy --workspace --all-targets --locked -q -- -D warnings
{{etapes}}
  )
}
