# Grok Bot Android (Kotlin + Jetpack Compose)

面向 PC 端智能体（`Claude Code` / `Codex CLI` / 自定义本地 Agent）的 Android 原生控制端。采用 **Obsidian OLED 暗黑体系 + Jetpack Compose + Android 13+ AGSL GPU 着色器 + 原生 `BiometricPrompt` & Android 锁屏高优审批通知**。

## 目录结构

- `app/src/main/java/com/grokbot/android/`
  - `MainActivity.kt`：继承 `FragmentActivity`，接入 `BiometricPrompt` 与锁屏通知 Deep Link。
  - `data/protocol/PcGatewayContract.kt`：与 PC 端网关对齐的 `@Serializable` 数据模型与流式事件协议。
  - `data/repository/PcGatewayClient.kt`：内置开箱即用的 `MockPcGatewayClient` 与直连局域网 / Tailscale 的 `OkHttpPcGatewayClient`（OkHttp + SSE）。
  - `system/ApprovalNotificationManager.kt`：真实 Android 高优/锁屏授权通知（支持通知栏直接「拒绝拦截」或点击进入生物识别审批）。
  - `system/BiometricAuthHelper.kt`：硬件级指纹/人脸/设备凭证验证。
  - `ui/theme/`：`OLED 黑 / 石墨灰 / 日光白` 三套主题色板与排版系统。
  - `ui/components/VoiceOrbCanvas.kt`：Android 13+ 使用 `AGSL RuntimeShader` 在 GPU 上渲染声波球，低版本自动降级至 Compose Canvas。
  - `ui/screens/`：5 大核心页面（`ChatScreen`, `ApprovalCenterScreen`, `VoiceScreen`, `AgentsScreen`, `SettingsScreen`）。
- `../docs/PC_GATEWAY_PROTOCOL.md`：完整 PC 网关 REST + SSE/WebSocket 契约文档。

## 本地运行方式

1. 使用 **Android Studio (Ladybug / Meerkat 或更新版本)** 直接打开 `grok-bot-android/` 目录（需 JDK 17 与 Android SDK 35）。
2. 默认开启「内置 Mock 网关演示」，无需启动 PC 服务即可直接体验：
   - 顶部胶囊或输入框键入 `/codex`、`/claude` 切换 PC 智能体；
   - 发送包含「运行 / 推送 / 审批」的指令，自动触发工具审批弹窗 + Android 锁屏通知；
   - 在「审批」Tab 点击 **发锁屏通知** 后锁屏，可实测真机/模拟器上的 Android 锁屏授权通知与指纹/人脸放行。
3. 对接你已有的 PC 端网关时，打开 App 底部「设置」Tab → 关闭「使用内置 Mock 网关演示」→ 填写局域网/Tailscale 地址（如 `http://100.x.y.z:8787`）与 Bearer Token → 点击「测试连接」。
