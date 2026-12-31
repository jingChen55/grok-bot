#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Grok Bot PC Agent Gateway — One-Command Installer & Background Service Setup
#
# Supports:
#   - macOS  (launchd user agent, auto-start on login & keep-alive)
#   - Linux  (systemd --user service, auto-start & restart on failure)
#
# Usage (local repo):
#   bash pc-gateway/install.sh
#
# Usage (remote one-liner from GitHub):
#   curl -fsSL https://raw.githubusercontent.com/jingChen55/grok-bot/main/pc-gateway/install.sh | bash
# ==============================================================================

REPO_RAW_BASE="${GROK_REPO_RAW_BASE:-https://raw.githubusercontent.com/jingChen55/grok-bot/main/pc-gateway}"
INSTALL_HOME="${GROK_GATEWAY_HOME:-$HOME/.grok-bot-gateway}"
# Safety guard: never allow empty, root, or home directory as INSTALL_HOME
if [ -z "$INSTALL_HOME" ] || [ "$INSTALL_HOME" = "/" ] || [ "$INSTALL_HOME" = "$HOME" ]; then
  echo "❌ 非法的 GROK_GATEWAY_HOME: '${INSTALL_HOME}'"
  exit 1
fi
APP_DIR="${INSTALL_HOME}/app"
LOG_DIR="${INSTALL_HOME}/logs"
CONFIG_FILE="${INSTALL_HOME}/config.json"
BIN_DIR="$HOME/.local/bin"
CLI_BIN="${BIN_DIR}/grok-gateway"
PORT="${GROK_GATEWAY_PORT:-8787}"
TOKEN="${GROK_GATEWAY_TOKEN:-}"
CODE_ROOT="${GROK_CODE_ROOT:-$HOME/code}"

OS_TYPE="$(uname -s)"
NODE_BIN="$(command -v node || command -v /opt/homebrew/bin/node || command -v /usr/local/bin/node || true)"

if [ -z "$NODE_BIN" ]; then
  echo "❌ 未检测到 Node.js (>=20)。请先安装 Node.js：brew install node"
  exit 1
fi

NODE_MAJOR="$("$NODE_BIN" -e 'console.log(process.versions.node.split(".")[0])')"
if [ "$NODE_MAJOR" -lt 18 ]; then
  echo "❌ 当前 Node.js 版本过低 ($("$NODE_BIN" -v))，需要 Node.js >= 18（推荐 >= 20）。"
  exit 1
fi

echo "==> 安装目录: ${INSTALL_HOME}"
mkdir -p "${APP_DIR}/public" "${APP_DIR}/lib" "${LOG_DIR}" "${BIN_DIR}"

# Copy from local pc-gateway directory if available; otherwise fetch from GitHub raw
SCRIPT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [ -n "$SCRIPT_DIR" ] && [ -f "${SCRIPT_DIR}/server.mjs" ] && [ -f "${SCRIPT_DIR}/public/index.html" ]; then
  echo "==> 从本地目录复制服务程序..."
  cp "${SCRIPT_DIR}/server.mjs" "${APP_DIR}/server.mjs"
  cp "${SCRIPT_DIR}/public/index.html" "${APP_DIR}/public/index.html"
  for mod in pulse.mjs discovery.mjs agent-runner.mjs; do
    cp "${SCRIPT_DIR}/lib/${mod}" "${APP_DIR}/lib/${mod}"
  done
  [ -f "${SCRIPT_DIR}/pi-mobile-bridge.ts" ] && cp "${SCRIPT_DIR}/pi-mobile-bridge.ts" "${APP_DIR}/pi-mobile-bridge.ts"
else
  echo "==> 从 GitHub 拉取最新 PC Gateway 程序..."
  curl -fsSL "${REPO_RAW_BASE}/server.mjs" -o "${APP_DIR}/server.mjs"
  curl -fsSL "${REPO_RAW_BASE}/public/index.html" -o "${APP_DIR}/public/index.html"
  for mod in pulse.mjs discovery.mjs agent-runner.mjs; do
    curl -fsSL "${REPO_RAW_BASE}/lib/${mod}" -o "${APP_DIR}/lib/${mod}"
  done
  curl -fsSL "${REPO_RAW_BASE}/pi-mobile-bridge.ts" -o "${APP_DIR}/pi-mobile-bridge.ts" || true
fi
chmod +x "${APP_DIR}/server.mjs"

# Create persistent config.json only if not already present (preserves user settings on upgrade)
if [ ! -f "${CONFIG_FILE}" ]; then
  if [ -z "$TOKEN" ]; then
    TOKEN="grok_$("$NODE_BIN" -e 'console.log(require("crypto").randomBytes(12).toString("hex"))')"
  fi
  CFG_PORT="$PORT" CFG_TOKEN="$TOKEN" CFG_CODE_ROOT="$CODE_ROOT" CFG_FILE="$CONFIG_FILE" "$NODE_BIN" -e '
    const fs = require("fs");
    const cfg = {
      port: Number(process.env.CFG_PORT || 8787),
      host: "0.0.0.0",
      token: process.env.CFG_TOKEN,
      codeRoot: process.env.CFG_CODE_ROOT
    };
    fs.writeFileSync(process.env.CFG_FILE, JSON.stringify(cfg, null, 2), { encoding: "utf8", mode: 0o600 });
  '
  echo "==> 已生成默认配置: ${CONFIG_FILE}"
else
  PORT="$(CFG_FILE="$CONFIG_FILE" "$NODE_BIN" -e 'const fs=require("fs");const c=JSON.parse(fs.readFileSync(process.env.CFG_FILE,"utf8"));console.log(c.port||8787)')"
  TOKEN="$(CFG_FILE="$CONFIG_FILE" "$NODE_BIN" -e 'const fs=require("fs");const c=JSON.parse(fs.readFileSync(process.env.CFG_FILE,"utf8"));console.log(c.token||"herdr_lan_token_k7")')"
  echo "==> 保留已有配置: ${CONFIG_FILE} (port=${PORT})"
fi

# Install global `grok-gateway` management CLI
cat > "${CLI_BIN}" <<'CLIEOF'
#!/usr/bin/env bash
set -euo pipefail

INSTALL_HOME="${GROK_GATEWAY_HOME:-$HOME/.grok-bot-gateway}"
CONFIG_FILE="${INSTALL_HOME}/config.json"
LOG_DIR="${INSTALL_HOME}/logs"
OS_TYPE="$(uname -s)"
LABEL="com.grokbot.gateway"
PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"
UNIT="grok-bot-gateway.service"
NODE_BIN="$(command -v node || command -v /opt/homebrew/bin/node || command -v /usr/local/bin/node || echo node)"

read_cfg() {
  "$NODE_BIN" -e "const fs=require('fs'); const c=fs.existsSync('${CONFIG_FILE}')?JSON.parse(fs.readFileSync('${CONFIG_FILE}','utf8')):{}; console.log(c['$1'] ?? '$2')"
}

PORT="$(read_cfg port 8787)"
TOKEN="$(read_cfg token herdr_lan_token_k7)"

get_lan_ip() {
  if [ "$OS_TYPE" = "Darwin" ]; then
    ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || echo "127.0.0.1"
  else
    hostname -I 2>/dev/null | awk '{print $1}' || echo "127.0.0.1"
  fi
}

cmd="${1:-status}"
case "$cmd" in
  start)
    if [ "$OS_TYPE" = "Darwin" ]; then
      launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null || launchctl kickstart -k "gui/$(id -u)/${LABEL}"
    else
      systemctl --user start "$UNIT"
    fi
    echo "✅ Grok Bot PC Gateway 已启动 (http://127.0.0.1:${PORT})"
    ;;
  stop)
    if [ "$OS_TYPE" = "Darwin" ]; then
      launchctl bootout "gui/$(id -u)/${LABEL}" 2>/dev/null || true
    else
      systemctl --user stop "$UNIT" || true
    fi
    echo "⏹ Grok Bot PC Gateway 已停止"
    ;;
  restart)
    if [ "$OS_TYPE" = "Darwin" ]; then
      launchctl bootout "gui/$(id -u)/${LABEL}" 2>/dev/null || true
      sleep 0.4
      launchctl bootstrap "gui/$(id -u)" "$PLIST"
    else
      systemctl --user restart "$UNIT"
    fi
    echo "🔄 Grok Bot PC Gateway 已重启 (http://127.0.0.1:${PORT})"
    ;;
  status)
    LAN_IP="$(get_lan_ip)"
    echo "=== Grok Bot PC Agent Gateway ==="
    if [ "$OS_TYPE" = "Darwin" ]; then
      if launchctl print "gui/$(id -u)/${LABEL}" >/dev/null 2>&1; then
        PID="$(launchctl list | awk -v l="$LABEL" '$3==l {print $1}')"
        echo "服务状态 : 运行中 (launchd, PID=${PID:-active})"
      else
        echo "服务状态 : 未运行"
      fi
    else
      systemctl --user is-active "$UNIT" 2>/dev/null && echo "服务状态 : 运行中 (systemd)" || echo "服务状态 : 未运行"
    fi
    echo "Web 控制台: http://127.0.0.1:${PORT}"
    echo "手机局域网: http://${LAN_IP}:${PORT}"
    echo "Pairing  : ${TOKEN}"
    echo "配置文件 : ${CONFIG_FILE}"
    echo "日志路径 : ${LOG_DIR}/gateway.log"
    ;;
  logs)
    tail -n 60 -f "${LOG_DIR}/gateway.log" "${LOG_DIR}/gateway.err.log"
    ;;
  web)
    URL="http://127.0.0.1:${PORT}"
    if [ "$OS_TYPE" = "Darwin" ]; then
      open "$URL"
    else
      xdg-open "$URL" 2>/dev/null || echo "请在浏览器打开: $URL"
    fi
    ;;
  adb)
    ADB_BIN="$(command -v adb || command -v /opt/homebrew/bin/adb || true)"
    if [ -z "$ADB_BIN" ]; then
      echo "❌ 未检测到 adb"
      exit 1
    fi
    for s in $("$ADB_BIN" devices | awk 'NR>1 && $2=="device" {print $1}'); do
      "$ADB_BIN" -s "$s" reverse "tcp:${PORT}" "tcp:${PORT}"
      echo "✅ 已为设备 ${s} 开启 USB 隧道 (127.0.0.1:${PORT})"
    done
    ;;
  upgrade)
    RAW_BASE="${GROK_REPO_RAW_BASE:-https://raw.githubusercontent.com/jingChen55/grok-bot/main/pc-gateway}"
    APP_DIR="${INSTALL_HOME}/app"
    echo "==> 正在从 GitHub 检查并拉取最新 PC Agent Gateway..."
    mkdir -p "${APP_DIR}/public" "${APP_DIR}/lib"
    curl -fsSL "${RAW_BASE}/server.mjs" -o "${APP_DIR}/server.mjs.tmp"
    curl -fsSL "${RAW_BASE}/public/index.html" -o "${APP_DIR}/public/index.html.tmp"
    for mod in pulse.mjs discovery.mjs agent-runner.mjs; do
      curl -fsSL "${RAW_BASE}/lib/${mod}" -o "${APP_DIR}/lib/${mod}.tmp"
    done
    mv "${APP_DIR}/server.mjs.tmp" "${APP_DIR}/server.mjs"
    mv "${APP_DIR}/public/index.html.tmp" "${APP_DIR}/public/index.html"
    for mod in pulse.mjs discovery.mjs agent-runner.mjs; do
      mv "${APP_DIR}/lib/${mod}.tmp" "${APP_DIR}/lib/${mod}"
    done
    if curl -fsSL "${RAW_BASE}/pi-mobile-bridge.ts" -o "${APP_DIR}/pi-mobile-bridge.ts.tmp" 2>/dev/null; then
      mv "${APP_DIR}/pi-mobile-bridge.ts.tmp" "${APP_DIR}/pi-mobile-bridge.ts"
    else
      rm -f "${APP_DIR}/pi-mobile-bridge.ts.tmp"
    fi
    chmod +x "${APP_DIR}/server.mjs"
    if [ "$OS_TYPE" = "Darwin" ]; then
      launchctl bootout "gui/$(id -u)/${LABEL}" 2>/dev/null || true
      sleep 0.4
      launchctl bootstrap "gui/$(id -u)" "$PLIST"
    else
      systemctl --user restart "$UNIT"
    fi
    sleep 1.0
    if curl -fsS -H "Authorization: Bearer ${TOKEN}" "http://127.0.0.1:${PORT}/v1/health" >/dev/null 2>&1; then
      echo "✅ PC Agent Gateway 已升级并重启就绪 (http://127.0.0.1:${PORT})"
    else
      echo "⚠️ 升级完成，服务正在启动中，请运行 grok-gateway logs 查看详情"
    fi
    ;;
  uninstall)
    if [ -z "${INSTALL_HOME:-}" ] || [ "${INSTALL_HOME}" = "/" ] || [ "${INSTALL_HOME}" = "$HOME" ]; then
      echo "❌ 拒绝卸载非法路径: '${INSTALL_HOME}'"
      exit 1
    fi
    if [ "$OS_TYPE" = "Darwin" ]; then
      launchctl bootout "gui/$(id -u)/${LABEL}" 2>/dev/null || true
      rm -f "$PLIST"
    else
      systemctl --user disable --now "$UNIT" 2>/dev/null || true
      rm -f "$HOME/.config/systemd/user/${UNIT}"
      systemctl --user daemon-reload 2>/dev/null || true
    fi
    rm -rf "${INSTALL_HOME}"
    rm -f "$HOME/.local/bin/grok-gateway"
    echo "🗑 Grok Bot PC Gateway 后台服务已彻底卸载。"
    ;;
  *)
    echo "用法: grok-gateway {status|start|stop|restart|upgrade|logs|web|adb|uninstall}"
    exit 1
    ;;
esac
CLIEOF
chmod +x "${CLI_BIN}"

# Register & start OS background daemon service
if [ "$OS_TYPE" = "Darwin" ]; then
  LABEL="com.grokbot.gateway"
  PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"
  mkdir -p "$HOME/Library/LaunchAgents"

  # Stop any existing launchd agent or verified ad-hoc gateway process listening on PORT
  launchctl bootout "gui/$(id -u)/${LABEL}" 2>/dev/null || true
  if command -v lsof >/dev/null 2>&1; then
    OLD_PIDS="$(lsof -tiTCP:${PORT} -sTCP:LISTEN 2>/dev/null || true)"
    for pid in $OLD_PIDS; do
      CMDLINE="$(ps -p "$pid" -o command= 2>/dev/null || true)"
      case "$CMDLINE" in
        *server.mjs*|*grok-bot-gateway*)
          echo "==> 停止端口 ${PORT} 上旧的临时网关进程 (${pid})..."
          kill "$pid" 2>/dev/null || true
          ;;
        *)
          echo "⚠️ 端口 ${PORT} 被非网关进程占用 (PID ${pid}): ${CMDLINE}"
          ;;
      esac
    done
    sleep 0.6
  fi

  cat > "${PLIST}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${NODE_BIN}</string>
    <string>${APP_DIR}/server.mjs</string>
  </array>
  <key>WorkingDirectory</key>
  <string>${APP_DIR}</string>
  <key>EnvironmentVariables</key>
  <dict>
    <key>HOME</key>
    <string>${HOME}</string>
    <key>GROK_GATEWAY_HOME</key>
    <string>${INSTALL_HOME}</string>
    <key>PATH</key>
    <string>${HOME}/.local/bin:${HOME}/.npm-global/bin:${HOME}/.bun/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
  </dict>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>StandardOutPath</key>
  <string>${LOG_DIR}/gateway.log</string>
  <key>StandardErrorPath</key>
  <string>${LOG_DIR}/gateway.err.log</string>
</dict>
</plist>
EOF

  launchctl bootstrap "gui/$(id -u)" "${PLIST}"
  echo "==> 已注册 macOS launchd 后台服务 (${LABEL})，开机自启 + 崩溃自动拉起"

elif [ "$OS_TYPE" = "Linux" ]; then
  UNIT_DIR="$HOME/.config/systemd/user"
  UNIT_FILE="${UNIT_DIR}/grok-bot-gateway.service"
  mkdir -p "${UNIT_DIR}"
  cat > "${UNIT_FILE}" <<EOF
[Unit]
Description=Grok Bot PC Agent Gateway
After=network-online.target

[Service]
Type=simple
WorkingDirectory=${APP_DIR}
Environment=HOME=${HOME}
Environment=GROK_GATEWAY_HOME=${INSTALL_HOME}
Environment=PATH=${HOME}/.local/bin:${HOME}/.npm-global/bin:${HOME}/.bun/bin:/usr/local/bin:/usr/bin:/bin
ExecStart=${NODE_BIN} ${APP_DIR}/server.mjs
Restart=always
RestartSec=2
StandardOutput=append:${LOG_DIR}/gateway.log
StandardError=append:${LOG_DIR}/gateway.err.log

[Install]
WantedBy=default.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now grok-bot-gateway.service
  echo "==> 已注册 Linux systemd --user 后台服务"
else
  echo "⚠️ 暂未针对 ${OS_TYPE} 配置守护进程，请直接运行: node ${APP_DIR}/server.mjs"
fi

# Wait briefly and verify health
sleep 1.2
if curl -fsS -H "Authorization: Bearer ${TOKEN}" "http://127.0.0.1:${PORT}/v1/health" >/dev/null 2>&1; then
  LAN_IP=""
  if [ "$OS_TYPE" = "Darwin" ]; then
    LAN_IP="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || echo '127.0.0.1')"
  else
    LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}' || echo '127.0.0.1')"
  fi
  echo ""
  echo "=========================================================="
  echo "  ✅ Grok Bot PC Agent Gateway 安装并启动成功！"
  echo "  Web 控制台 : http://127.0.0.1:${PORT}"
  echo "  手机局域网 : http://${LAN_IP}:${PORT}"
  echo "  Token      : ${TOKEN}"
  echo "  管理命令   : ${CLI_BIN} {status|restart|upgrade|logs|web|adb|uninstall}"
  echo "=========================================================="
  if [[ ":$PATH:" != *":${BIN_DIR}:"* ]]; then
    echo "提示: 可将 export PATH=\"\$HOME/.local/bin:\$PATH\" 加入 ~/.zshrc 直接使用 grok-gateway 命令"
  fi
else
  echo "⚠️ 服务已注册，健康检查暂未就绪，请运行查看日志: tail -n 30 ${LOG_DIR}/gateway.err.log"
fi
