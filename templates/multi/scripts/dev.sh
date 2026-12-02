#!/usr/bin/env bash
# Starts the project's components together. Ctrl+C stops them all.
set -euo pipefail

cd "$(dirname "$0")/.."

pids=()

stop_all() {
  local pid winpid
  for pid in "${pids[@]}"; do
    # In Git Bash, `kill` does not reach native Windows processes (npm,
    # node.exe): taskkill stops the whole tree from the Windows PID.
    case "$(uname -s)" in
      MINGW* | MSYS* | CYGWIN*)
        winpid="$(cat "/proc/$pid/winpid" 2>/dev/null || true)"
        [[ -n $winpid ]] && taskkill //T //F //PID "$winpid" >/dev/null 2>&1 || true
        ;;
    esac
    kill "$pid" 2>/dev/null || true
  done
}
trap stop_all EXIT

{{launches}}

if [[ ${#pids[@]} -eq 0 ]]; then
  echo "dev.sh: no component to start" >&2
  exit 1
fi

wait
