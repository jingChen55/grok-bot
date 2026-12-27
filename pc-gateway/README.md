# Grok Bot PC Agent Gateway

零外部依赖的本地 PC Agent 桥接网关（Node.js ESM），内置**可操作 Web 控制台**与**系统后台守护服务一键安装脚本**，让 Android 端 Grok Bot 与浏览器通过 Wi-Fi 局域网 / Tailscale / USB (`adb reverse`) 直接调度本机真实智能体：

- **`oh-my-pi (omp)`**（`--mode=json` 实时流式思考、工具调用、正文与代码工件）
- **`Claude Code`**（`--output-format stream-json`）
- **`Codex CLI`**（`codex exec --json`）
- **`pi Coding Agent`**（原生 `pi` 或自动桥接 `omp`）
- **实时多源热脉**（HuggingFace Papers / GitHub / HN / 金十 7×24 / 东方财富 / Binance / V2EX）
- **本地中文语音转写**（`POST /v1/voice/transcribe`，macOS Meso Apple Speech）

## 一键安装为后台服务（macOS `launchd` / Linux `systemd`）

### 方式 1：远程一键安装
```bash
curl -fsSL https://raw.githubusercontent.com/jingChen55/grok-bot/main/pc-gateway/install.sh | bash
```

### 方式 2：仓库内本地安装
```bash
bash pc-gateway/install.sh
```

安装完成后会自动注册开机自启与崩溃自动拉起服务，并安装管理命令 `grok-gateway`：

```bash
grok-gateway status     # 查看服务状态、Web 地址、手机局域网地址与 Token
grok-gateway web        # 浏览器打开可操作 Web 控制台
grok-gateway adb        # 为 USB 连接的 Android 手机一键开启 adb reverse
grok-gateway logs       # 实时跟踪后台日志
grok-gateway restart    # 重启后台服务
grok-gateway uninstall  # 彻底卸载后台服务
```

## Web 控制台

安装启动后直接访问：
- 本机：`http://127.0.0.1:8787`
- 局域网：`http://<你的电脑IP>:8787`

支持：
1. **概览与手机配对**：一键复制局域网/USB 地址与 Token、查看本机在线 Agent 与工作区、一键触发 `adb reverse`。
2. **智能体控制台**：浏览器直接选择 `omp` / `Claude` / `Codex` / `pi` 发起实时 SSE 流式对话，支持 `/run <cmd>` 与 `SIGINT` 中断。
3. **任务与审批中心**：与手机端双向实时同步，网页端一键「批准执行 / 拒绝拦截」高危命令。
4. **实时热脉**：查看三大分栏实时科技/财经/热议卡片并一键深挖。
5. **配置与日志**：可视化修改 Token / `CODE_ROOT` / 端口，实时查看网关运行日志。
