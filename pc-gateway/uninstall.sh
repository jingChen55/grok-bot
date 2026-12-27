#!/usr/bin/env bash
set -euo pipefail

if [ -x "$HOME/.local/bin/grok-gateway" ]; then
  exec "$HOME/.local/bin/grok-gateway" uninstall
fi

OS_TYPE="$(uname -s)"
if [ "$OS_TYPE" = "Darwin" ]; then
  launchctl bootout "gui/$(id -u)/com.grokbot.gateway" 2>/dev/null || true
  rm -f "$HOME/Library/LaunchAgents/com.grokbot.gateway.plist"
elif [ "$OS_TYPE" = "Linux" ]; then
  systemctl --user disable --now grok-bot-gateway.service 2>/dev/null || true
  rm -f "$HOME/.config/systemd/user/grok-bot-gateway.service"
  systemctl --user daemon-reload 2>/dev/null || true
fi

rm -rf "${GROK_GATEWAY_HOME:-$HOME/.grok-bot-gateway}"
echo "🗑 Grok Bot PC Gateway 后台服务已卸载。"
