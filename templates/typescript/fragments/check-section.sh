# --- composant {{component}} ({{pile}}) ---
verifier_{{id}}() {
  (
    cd "{{chemin}}"
    echo "-- {{component}} : installation"
    npm ci
    echo "-- {{component}} : format"
    npm run format:check
    echo "-- {{component}} : lint"
    npm run lint
{{etapes}}
  )
}
