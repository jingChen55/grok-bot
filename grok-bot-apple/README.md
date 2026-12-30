# Grok Bot Apple App（iOS 17+ / iPadOS / macOS 14+ 原生 SwiftUI）

基于 **SwiftUI Universal** 打造的 Apple 全平台原生客户端，与 Android 版保持 1:1 界面设计、12 套主题配色、5 Tab 两级导航和 PC 网关全链路能力。

## 核心功能
- **12 套精选配色方案**：8 套暗色（`极曜纯黑 OLED` ~ `北欧冰霜 Nord`）+ 4 套亮色（`日光纸白` ~ `晨雾蔷薇`），实时切换并持久化。
- **5 Tab 两级导航**：`对话` · `热脉` · `任务` · `生图` · `设置`；进入聊天详情、设置二级页与语音模式自动隐藏底栏。
- **真实 PC Agent 实时流式调度**：原生 `URLSession` SSE 流式连接 `pc-gateway`，支持 `/omp`、`/claude`、`/codex`、`/pi` 随时切换，自动提取代码工件进入全屏 Code Canvas。
- **高危命令拦截与通知中心一键审批**：基于 Apple `UserNotifications`（`UNNotificationCategory`）提供无生物识别打断的一键「批准执行 / 拒绝拦截」。
- **多源实时热脉 & Aurora 工坊 & 语音直控**：原生 `AVAudioRecorder`（带 VAD 静音自动结束）对接 PC 网关 Apple Speech 转写 + 原生 `AVSpeechSynthesizer` 中文播报。

## 编译与运行

### 1. macOS 原生 App（免 Xcode，仅需 Apple Command Line Tools）
```bash
chmod +x ./build-macos-app.sh
./build-macos-app.sh
open "./dist/Grok Bot.app"
```

### 2. iPhone / iPad（iOS 17+，在安装 Xcode 后运行）
```bash
# 方式 A：使用 XcodeGen 生成 .xcodeproj（推荐）
brew install xcodegen
xcodegen generate
open GrokBotApple.xcodeproj

# 方式 B：直接用 Xcode 打开 Package.swift（Swift Package）
open Package.swift
```

### 3. 运行端到端自动化实证测试
```bash
swift run GrokBotSelfTest
```
