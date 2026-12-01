#!/usr/bin/env bash
# SubagentStop hook on izanagi:implementer: runs the project's verification (the
# `verification` key of .izanagi/config.env) when an implementer stops.
#
# - Status `Status: blocked` or `Status: question` (`Statut : bloqué`, `Statut : question` before 0.10): no verification.
# - Green verification: the implementer stops.
# - Red verification, `hook_verification=block` (default): exits with 2. The error
#   output becomes the implementer's next instruction. After two refusals for the same
#   subagent, the hook lets it stop and warns the user.
# - Red verification, `hook_verification=warn`: warns the user.

# shellcheck source=../scripts/lib.sh
. "$(dirname "$0")/../scripts/lib.sh"

entree="$(cat)"
hook_enter "$entree"
racine="$(izanagi_root)" || exit 0
config="$racine/.izanagi/config.env"
verification="$(kv_get "$config" verification || true)"
[[ -n $verification ]] || exit 0

# The status is in the last message, or at the end of the transcript when the
# implementer returned its report through a tool. This hook's refusal message never
# writes this pattern, so it does not read itself back in the transcript.
statut_sans_verification='(Status: (blocked|question)|Statut : (bloqu|question))'
if grep -qE "$statut_sans_verification" <<<"$entree"; then exit 0; fi
if transcript="$(json_string "$entree" agent_transcript_path)"; then
  transcript="${transcript/#\~/$HOME}"
  if [[ -f $transcript ]] && tail -n 3 "$transcript" | grep -qE "$statut_sans_verification"; then
    exit 0
  fi
fi

identifiant="$(json_string "$entree" agent_id || true)"
identifiant="${identifiant//[^A-Za-z0-9_-]/}"
compteur="${TMPDIR:-/tmp}/izanagi-verify-${identifiant:-inconnu}"

journal="$(mktemp)"
trap 'rm -f "$journal"' EXIT
if (cd "$racine" && bash -c "$verification") >"$journal" 2>&1; then
  rm -f "$compteur"
  exit 0
fi

if [[ $(kv_get "$config" hook_verification || true) == warn ]]; then
  refus_noter "$racine" verification "red verification"
  printf '%s\n' "{\"systemMessage\": \"Izanagi: the verification fails when the implementer stops.\"}"
  exit 0
fi

refus=0
[[ -f $compteur ]] && refus="$(cat "$compteur")"
if ((refus >= 2)); then
  rm -f "$compteur"
  refus_noter "$racine" verification "red verification after two refusals"
  printf '%s\n' "{\"systemMessage\": \"Izanagi: the verification still fails after two refusals, the implementer stops.\"}"
  exit 0
fi
echo $((refus + 1)) >"$compteur"
refus_noter "$racine" verification "red verification"
{
  echo "Izanagi: the verification fails ($verification). Fix it, then return your report. If you cannot fix it, return a report with the blocked status."
  echo "End of the verification output:"
  tail -n 40 "$journal"
} >&2
exit 2
