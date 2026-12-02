# --- component {{component}} ({{stack}}) ---
verify_{{id}}() {
  (
    cd "{{path}}"
    echo "-- {{component}}: install"
    npm ci
    echo "-- {{component}}: format"
    npm run format:check
    echo "-- {{component}}: lint"
    npm run lint
{{steps}}
  )
}
