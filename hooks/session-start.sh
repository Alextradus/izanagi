#!/usr/bin/env bash
# SessionStart hook: writes the current branch's flow state on standard output,
# which Claude Code adds to the context. Never blocks and exits with 0.
# Outside an Izanagi project, writes nothing.

# shellcheck source=../scripts/lib.sh
. "$(dirname "$0")/../scripts/lib.sh"

entree="$(cat)"
hook_enter "$entree"
racine="$(project_root)" || exit 0

if [[ ! -f $racine/.izanagi/config.env ]]; then
  if [[ -f $racine/docs/agents/jalon.md ]]; then
    echo "Izanagi: this project has a framework from before 0.4. Run /izanagi:upgrade."
  fi
  exit 0
fi

etat="$racine/.izanagi/state.env"
if flux="$(kv_get "$etat" flow)"; then
  ligne="Izanagi: flow $flux \"$(kv_get "$etat" name || true)\", phase $(kv_get "$etat" phase || true)"
  if tranche="$(kv_get "$etat" slice)"; then ligne+=", slice $tranche"; fi
  if tour="$(kv_get "$etat" round)"; then ligne+=", review round $tour"; fi
  if risque="$(kv_get "$etat" risk)"; then ligne+=", risk $risque"; fi
  if correctif="$(kv_get "$etat" fix)"; then
    # A fix born from a milestone is resumed through fix, not through milestone.
    ligne+=", fix \"$correctif\". Resume with /izanagi:fix."
  else
    ligne+="."
    case "$flux" in
      milestone | task | fix) ligne+=" Resume with /izanagi:$flux." ;;
    esac
  fi
  echo "$ligne"
else
  echo "Izanagi: no flow in progress on this branch."
fi

cadre="$(kv_get "$racine/.izanagi/config.env" izanagi_version || true)"
plugin="$(plugin_version)"
if [[ -n $cadre && -n $plugin ]] && version_lt "$cadre" "$plugin"; then
  echo "Izanagi: this project's framework is at $cadre, the plugin at $plugin. Run /izanagi:upgrade."
fi
exit 0
