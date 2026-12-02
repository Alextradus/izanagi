# --- component {{component}} ({{stack}}) ---
verify_{{id}}() {
  (
    cd "{{path}}"
    # TO WRITE: {{component}} ({{stack}}), format, lint
{{steps}}
  )
}
