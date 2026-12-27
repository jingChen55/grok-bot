#!/usr/bin/env zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PORT="${GROK_GATEWAY_PORT:-8787}"

# Optional: map USB-connected Android device localhost:8787 -> Mac:8787
if command -v adb >/dev/null 2>&1; then
  for serial in $(adb devices | awk 'NR>1 && $2=="device" {print $1}'); do
    adb -s "$serial" reverse "tcp:${PORT}" "tcp:${PORT}" >/dev/null 2>&1 || true
    echo "[start-gateway] adb reverse tcp:${PORT} enabled for ${serial}"
  done
fi

exec node "${SCRIPT_DIR}/server.mjs"
