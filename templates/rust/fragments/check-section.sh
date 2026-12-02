# --- component {{component}} ({{stack}}) ---
verify_{{id}}() {
  (
    cd "{{path}}"
    echo "-- {{component}}: format"
    cargo fmt --all --check
    echo "-- {{component}}: clippy"
    cargo clippy --workspace --all-targets --locked -q -- -D warnings
{{steps}}
  )
}
