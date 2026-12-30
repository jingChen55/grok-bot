# Grok Bot — Android 移动端 + PC 本地智能体桥接系统

一套面向开发者的**移动端 AI 智能体遥控器 + PC 端本地零依赖桥接网关**：手机端采用原生 **Kotlin + Jetpack Compose**（12 套精选主题、Soft Bold 无底框图标、两级导航、锁屏无生物识别一键审批、真实语音收音与播报），底层直接调度你 Mac/Linux 电脑上的 **`oh-my-pi (omp)`、`Claude Code`、`Codex CLI`、`pi`**。

## 仓库结构

```text
.
├── grok-bot-android/          # 原生 Android App (Kotlin + Jetpack Compose + OkHttp SSE)
├── grok-bot-apple/            # 原生 Apple 全平台 App (SwiftUI Universal · iOS 17+ / iPadOS / macOS 14+)
├── pc-gateway/                # 零依赖 Node.js PC Agent 网关 + 极简 Web 配置日志页 + 一键后台服务安装脚本
│   ├── server.mjs             # 网关主程序 (SSE 多 Agent / 高危审批 / 多源热脉 / 本地语音转写)
│   ├── public/index.html      # 极简 Web 运维页（仅保留网关配置与实时日志）
│   ├── install.sh             # macOS launchd / Linux systemd 一键安装为后台服务脚本
│   ├── uninstall.sh           # 一键卸载后台服务脚本
│   └── pi-mobile-bridge.ts    # 可选 pi / omp 工具拦截扩展插件
└── docs/
    └── PC_GATEWAY_PROTOCOL.md # 手机 ↔ PC 网关 REST + SSE 通信协议规范
```

## 快速开始

### 1. PC 端一键安装为后台服务（含 Web 控制台）

```bash
curl -fsSL https://raw.githubusercontent.com/jingChen55/grok-bot/main/pc-gateway/install.sh | bash
```

或在克隆本仓库后运行：

```bash
bash pc-gateway/install.sh
```

安装完成后即可通过浏览器打开可操作控制台：
- 本机控制台：`http://127.0.0.1:8787`
- 常用运维命令：`grok-gateway status | web | adb | logs | restart | uninstall`

### 2. Android 端编译安装

```bash
cd grok-bot-android
./gradlew assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
grok-gateway adb   # 可选：为 USB 手机开启 127.0.0.1:8787 隧道
```

在手机 App 的 **「设置 → PC 网关与接入方式」** 中填入控制台显示的局域网地址（或 `http://127.0.0.1:8787`）和 Pairing Token，即可实时调度电脑上的智能体。

## 核心特性

- **多 PC Agent 真实流式调度**：原生支持 `omp`、`Claude Code`、`Codex CLI`、`pi`，支持 `/omp`、`/claude`、`/codex`、`/pi` 快捷切换，自动提取代码块进入全屏 Code Canvas。
- **高危命令拦截与锁屏一键审批**：输入 `/run <命令>` 或高风险操作时 PC 端挂起等待，手机应用内、Android 锁屏通知栏或 Web 控制台均可一键放行/拒绝（无生物识别打断）。
- **多源实时热脉（免 API Key）**：聚合 HuggingFace Daily Papers、GitHub AI、Hacker News、金十 7×24、东方财富 7×24、Binance 实时行情与 V2EX 热议。
- **双通道语音直控**：兼容无 Google 服务的国行安卓机（手机原生录音 + Mac 端 Apple Speech 本地转写 + 系统原生 TTS 语音播报）。
- **12 套主题配色 & 完整本地持久化**：8 套暗色 + 4 套亮色主题实时切换，会话、记忆、网关配置自动落盘。
