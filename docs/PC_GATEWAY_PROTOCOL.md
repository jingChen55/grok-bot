# Grok Bot Android ↔ PC Agent Gateway 协议契约（v2 · Herdr / 插件双模）

本文档定义 Android Kotlin 客户端如何通过 **局域网 (LAN) / Tailscale** 直接调用 PC 端 **`pi`**、**`omp` (oh-my-pi)**、**`Claude Code`**、**`Codex CLI`** 等智能体，同时兼容两种 PC 端接入形态：
1. **Herdr 桥接模式 (`HERDR`)**：PC 端直接复用意图/会话总线（对应 `herdr:<paneId>`、多电脑 `computerId` 与 `workspace`），手机端等同于远端 Herdr 控制台。
2. **独立插件守护模式 (`PLUGIN_WS`)**：在 `pi` / `omp` 内挂载轻量 Bridge 插件，向 LAN / Tailscale 暴露统一 REST + SSE / WebSocket 接口。

---

## 1. 连接与鉴权

- **基础地址**：`http://<pc-lan-or-tailscale-ip>:<port>`（如 `http://100.88.12.5:8787`）
- **双向事件流**：`ws://<host>:<port>/v1/ws`（推荐，承载流式分片 + 审批阻塞通知 + Herdr Pane 状态同步）
- **单向流式备选**：`POST /v1/sessions/{sessionId}/messages:stream`（SSE `text/event-stream`）
- **通用请求头**：
  ```http
  Authorization: Bearer <pairing_token>
  X-Device-Id: <android-device-id>
  X-Transport-Mode: HERDR | PLUGIN_WS
  ```

---

## 2. 节点、Agent 与 Herdr Pane 发现

### `GET /v1/health`
返回当前连接的 PC 主机（或多台 Herdr 互联电脑）、可用智能体运行时（`PI` / `OMP` / `CLAUDE` / `CODEX`）、工作区与活跃 Pane：

```json
{
  "status": "ok",
  "transportMode": "HERDR",
  "hostname": "K7-MacBook-Pro.local",
  "os": "macOS 15.2 · Apple M4 Max",
  "gatewayVersion": "2.0.0",
  "computers": [
    { "id": "mac-m4", "name": "K7-MacBook-Pro.local", "os": "macOS", "online": true, "latencyMs": 12 },
    { "id": "gpu-box", "name": "Linux-4090-Node", "os": "Ubuntu 24.04", "online": true, "latencyMs": 28 }
  ],
  "agents": [
    {
      "id": "omp-main",
      "kind": "OMP",
      "displayName": "oh-my-pi (omp)",
      "model": "claude-sonnet-4 / gemini-pro",
      "cliVersion": "0.18.4",
      "runtime": "herdr-pane",
      "online": true,
      "capabilities": ["bash", "edit", "multi-model", "skills", "herdr"]
    },
    {
      "id": "pi-core",
      "kind": "PI",
      "displayName": "pi Coding Agent",
      "model": "gpt-5 / claude-sonnet-4",
      "cliVersion": "0.14.2",
      "runtime": "pi-plugin",
      "online": true,
      "capabilities": ["bash", "read", "write", "extensions"]
    },
    {
      "id": "claude-code",
      "kind": "CLAUDE",
      "displayName": "Claude Code",
      "model": "claude-sonnet-4",
      "cliVersion": "1.0.32",
      "runtime": "herdr-pane",
      "online": true,
      "capabilities": ["bash", "edit", "mcp", "git"]
    },
    {
      "id": "codex-cli",
      "kind": "CODEX",
      "displayName": "Codex CLI",
      "model": "gpt-5-codex",
      "cliVersion": "0.42.0",
      "runtime": "herdr-pane",
      "online": true,
      "capabilities": ["sandbox_exec", "patch", "git"]
    }
  ],
  "workspaces": [
    { "id": "ws-1", "computerId": "mac-m4", "name": "chrome-extension", "path": "/Users/k7/code/chrome-extension", "gitBranch": "main", "paneRef": "herdr:p_84a1" },
    { "id": "ws-2", "computerId": "mac-m4", "name": "codex-workbench", "path": "/Users/k7/code/codex", "gitBranch": "feat/p0-a", "paneRef": "herdr:p_91c4" }
  ]
}
```

---

## 3. 发送指令与绑定 Herdr Pane

### `POST /v1/sessions/{sessionId}/messages:stream`
```json
{
  "agentId": "omp-main",
  "computerId": "mac-m4",
  "workspaceId": "ws-1",
  "paneRef": "herdr:p_84a1",
  "prompt": "用 omp 跑一次全量单测并检查并发锁，推远端前发手机审批",
  "attachments": ["ui_capture.png"],
  "options": {
    "thinkingEnabled": true,
    "deepSearchEnabled": true,
    "approvalPolicy": "ask_write_and_shell",
    "style": { "directness": 0.68, "depth": 0.76 }
  }
}
```

---

## 4. 工具授权审批回调（Android 锁屏通知 / `BiometricPrompt`）

### `POST /v1/approvals/{approvalId}/decision`
```json
{
  "decision": "approve",
  "scope": "once",
  "biometricVerified": true,
  "deviceId": "Android-Pixel-9-Pro",
  "decidedAtEpochMs": 1798308400000
}
```

---

## 5. 流式事件帧 (`WireGatewayFrame`)

| `type` | 说明 |
| :--- | :--- |
| `run_started` | 任务在指定 `paneRef` 启动 |
| `thinking_delta` | 推演步骤增量（渲染到可折叠 Think 卡片） |
| `tool_call` | PC 端工具执行轨迹（`pi:bash` / `omp:edit` / `codex:patch` / `herdr:spawn`） |
| `approval_required` | 高风险命令暂停并推送至 Android 锁屏通知 + 审批中心 |
| `content_delta` | Markdown 增量正文 |
| `code_artifact` | 代码/Diff 工件，支持全屏 Code Canvas 审阅 |
| `run_completed` | 结束并返回耗时与引用摘要 |
| `error` | 异常信息与重试标识 |
