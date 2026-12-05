# The game's assets (decision 231): each source of a `tool:` line of
# docs/agents/harness.md has an up-to-date export. Needs neither Blender nor
# Aseprite, so it runs everywhere, before the components.
verify_assets() {
  echo "-- assets"
  bash scripts/assets.sh check
}
