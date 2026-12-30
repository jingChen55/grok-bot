package com.grokbot.android.data.repository

import com.grokbot.android.data.protocol.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import okhttp3.sse.EventSource
import okhttp3.sse.EventSourceListener
import okhttp3.sse.EventSources
import java.io.IOException
import java.util.UUID
import java.util.concurrent.TimeUnit

interface PcGatewayClient {
    suspend fun checkHealth(config: ConnectionConfig): Result<GatewayHealthResponse>

    fun streamMessage(
        config: ConnectionConfig,
        sessionId: String,
        request: SendMessageRequest
    ): Flow<GatewayEvent>

    suspend fun submitApprovalDecision(
        config: ConnectionConfig,
        approvalId: String,
        payload: ApprovalDecisionPayload
    ): Result<Unit>

    suspend fun fetchRunsAndApprovals(config: ConnectionConfig): Result<RunsSyncResponse>

    suspend fun cancelRun(config: ConnectionConfig, runId: String): Result<Unit>

    suspend fun createRemoteTestApproval(
        config: ConnectionConfig,
        agentId: String,
        workspaceId: String
    ): Result<ApprovalRequest>

    suspend fun fetchPulseStories(
        config: ConnectionConfig,
        forceRefresh: Boolean = false
    ): Result<List<PulseStory>>

    suspend fun enhanceAuroraPrompt(
        config: ConnectionConfig,
        prompt: String,
        style: String
    ): Result<String>

    suspend fun generateAuroraArtwork(
        config: ConnectionConfig,
        prompt: String,
        style: String,
        ratio: String,
        quality: String
    ): Result<AuroraArtwork>

    suspend fun transcribeVoiceAudio(
        config: ConnectionConfig,
        audioBytes: ByteArray,
        ext: String = "m4a"
    ): Result<String>

    suspend fun addWorkspace(
        config: ConnectionConfig,
        path: String,
        name: String? = null,
        createIfMissing: Boolean = false,
        initGit: Boolean = false
    ): Result<WorkspaceMutationResponse>

    suspend fun removeWorkspace(
        config: ConnectionConfig,
        workspaceId: String
    ): Result<WorkspaceMutationResponse>
}

class MockPcGatewayClient : PcGatewayClient {

    override suspend fun checkHealth(config: ConnectionConfig): Result<GatewayHealthResponse> {
        delay(220)
        return Result.success(
            GatewayHealthResponse(
                status = "ok",
                transportMode = config.transportMode,
                hostname = "K7-MacBook-Pro.local",
                os = "macOS 15.2 · Apple M4 Max",
                gatewayVersion = "2.0.0-mock",
                computers = defaultComputers(),
                agents = defaultAgents(),
                workspaces = defaultWorkspaces()
            )
        )
    }

    override fun streamMessage(
        config: ConnectionConfig,
        sessionId: String,
        request: SendMessageRequest
    ): Flow<GatewayEvent> = flow {
        val runId = "run_${UUID.randomUUID().toString().take(8)}"
        val agent = defaultAgents().firstOrNull { it.id == request.agentId } ?: defaultAgents().first()
        val transportTag = if (config.transportMode == PcTransportMode.HERDR) {
            "Herdr Pane (${request.paneRef})"
        } else {
            "${agent.displayName} Plugin WS"
        }

        emit(GatewayEvent.RunStarted(runId = runId, agentId = agent.id))
        delay(180)

        if (request.options.thinkingEnabled) {
            emit(GatewayEvent.ThinkingStep("已通过 $transportTag 路由到 PC 端 ${agent.displayName}。"))
            delay(320)
            emit(GatewayEvent.ThinkingStep("正在扫描目标工作区上下文并核对工具执行权限策略..."))
            delay(280)
        }

        val toolName = when (agent.kind) {
            PcAgentKind.OMP -> "omp:read_tree"
            PcAgentKind.PI -> "pi:read"
            PcAgentKind.CODEX -> "codex:shell_read"
            PcAgentKind.CLAUDE -> "claude:Read"
            PcAgentKind.CUSTOM -> "agent:inspect"
        }
        emit(
            GatewayEvent.ToolTrace(
                ToolCallTrace(
                    id = "tc_${UUID.randomUUID().toString().take(6)}",
                    toolName = toolName,
                    summary = "读取工作区变更与依赖状态（${request.paneRef}）",
                    status = "success",
                    durationMs = 112
                )
            )
        )
        delay(260)

        val needsApproval = request.prompt.contains("提交", ignoreCase = true) ||
            request.prompt.contains("push", ignoreCase = true) ||
            request.prompt.contains("运行", ignoreCase = true) ||
            request.prompt.contains("构建", ignoreCase = true) ||
            request.prompt.contains("审批", ignoreCase = true)

        if (needsApproval) {
            val approval = ApprovalRequest(
                id = "apr_${UUID.randomUUID().toString().take(6)}",
                runId = runId,
                agentId = agent.id,
                agentName = agent.displayName,
                paneRef = request.paneRef,
                workspacePath = defaultWorkspaces().firstOrNull { it.id == request.workspaceId }?.path
                    ?: "/Users/k7/code/chrome-extension",
                toolName = when (agent.kind) {
                    PcAgentKind.OMP -> "omp:bash"
                    PcAgentKind.PI -> "pi:bash"
                    PcAgentKind.CODEX -> "sandbox_exec"
                    else -> "Bash"
                },
                title = "${agent.displayName} 请求在 PC 端执行构建与推送",
                commandPreview = "./gradlew assembleDebug && git push origin feat/herdr-bridge",
                riskLevel = RiskLevel.HIGH,
                scopes = listOf("shell:exec", "git:push", request.paneRef),
                expiresInSec = 180,
                requireBiometric = false
            )
            emit(GatewayEvent.ApprovalNeeded(approval))
            delay(380)
        }

        val answer = when (agent.kind) {
            PcAgentKind.OMP -> """
                已由 PC 端 **oh-my-pi (`omp`)** 经由 **$transportTag** 完成分析（Mock 演示模式）：

                1. **插件/Herdr 直连**：Android 端消息直达 `omp` 活跃会话，保留你在 PC 端已安装的扩展、Skills 与多模型路由。
                2. **高风险拦截**：写文件与 Shell 执行前自动挂起并通过 `approval_required` 推送到 Android 锁屏，一键确认后秒级继续。
                3. **切换真实模式**：在「设置 → PC 网关与接入方式」关闭 Mock 开关即可直连你电脑上的真实 `omp` / `Claude Code` / `Codex CLI`。
            """.trimIndent()

            else -> """
                已由 PC 端 **${agent.displayName}** 经 **$transportTag** 执行完毕（Mock 演示模式）：

                1. 已同步读取工作区结构与 Git 状态，未发现阻塞性编译问题。
                2. 你随时可以在输入框使用 `/omp`、`/pi`、`/codex`、`/claude` 毫秒级切换底层执行的 PC 智能体。
            """.trimIndent()
        }

        var idx = 0
        while (idx < answer.length) {
            val next = (idx + 12).coerceAtMost(answer.length)
            emit(GatewayEvent.ContentDelta(answer.substring(idx, next)))
            idx = next
            delay(30)
        }

        emit(GatewayEvent.RunCompleted(elapsedSec = 1.9f))
    }

    override suspend fun submitApprovalDecision(
        config: ConnectionConfig,
        approvalId: String,
        payload: ApprovalDecisionPayload
    ): Result<Unit> {
        delay(120)
        return Result.success(Unit)
    }

    override suspend fun fetchRunsAndApprovals(config: ConnectionConfig): Result<RunsSyncResponse> =
        Result.failure(UnsupportedOperationException("Mock mode keeps local runs"))

    override suspend fun cancelRun(config: ConnectionConfig, runId: String): Result<Unit> =
        Result.success(Unit)

    override suspend fun createRemoteTestApproval(
        config: ConnectionConfig,
        agentId: String,
        workspaceId: String
    ): Result<ApprovalRequest> =
        Result.failure(UnsupportedOperationException("Mock mode creates local approval"))

    override suspend fun fetchPulseStories(
        config: ConnectionConfig,
        forceRefresh: Boolean
    ): Result<List<PulseStory>> =
        Result.failure(UnsupportedOperationException("Mock mode keeps built-in pulse"))

    override suspend fun enhanceAuroraPrompt(
        config: ConnectionConfig,
        prompt: String,
        style: String
    ): Result<String> = Result.success(
        "$prompt，anamorphic 85mm f/1.4 浅景深，冷青体积光与细腻胶片颗粒"
    )

    override suspend fun generateAuroraArtwork(
        config: ConnectionConfig,
        prompt: String,
        style: String,
        ratio: String,
        quality: String
    ): Result<AuroraArtwork> {
        delay(900)
        val kinds = listOf("obsidian", "rain", "monolith", "glass")
        return Result.success(
            AuroraArtwork(
                id = "art_${UUID.randomUUID().toString().take(6)}",
                title = "Aurora 渲染",
                style = style,
                ratio = ratio,
                seed = (1000000L..9999999L).random(),
                cfg = 6.5f,
                steps = if (quality == "2K") 32 else 24,
                prompt = prompt,
                kind = kinds.random()
            )
        )
    }

    override suspend fun transcribeVoiceAudio(
        config: ConnectionConfig,
        audioBytes: ByteArray,
        ext: String
    ): Result<String> = Result.failure(UnsupportedOperationException("Mock 模式不支持 PC 语音转写"))

    override suspend fun addWorkspace(
        config: ConnectionConfig,
        path: String,
        name: String?,
        createIfMissing: Boolean,
        initGit: Boolean
    ): Result<WorkspaceMutationResponse> {
        delay(120)
        val trimmed = path.trim()
        val display = name?.takeIf { it.isNotBlank() } ?: trimmed.trimEnd('/').substringAfterLast('/').ifBlank { trimmed }
        val fullPath = if (trimmed.startsWith("/") || trimmed.startsWith("~")) trimmed else "~/code/$trimmed"
        val suffix = UUID.randomUUID().toString().take(8)
        val ws = PcWorkspace(
            id = "ws-custom-mock-$suffix",
            computerId = "mac-local",
            name = display,
            path = fullPath,
            gitBranch = if (initGit) "main" else "local",
            paneRef = "herdr:p_${suffix.take(4)}",
            isCustom = true,
            gitDirty = false
        )
        return Result.success(WorkspaceMutationResponse(ok = true, created = createIfMissing, workspace = ws))
    }

    override suspend fun removeWorkspace(
        config: ConnectionConfig,
        workspaceId: String
    ): Result<WorkspaceMutationResponse> {
        delay(100)
        return Result.success(WorkspaceMutationResponse(ok = true))
    }

    companion object {
        fun defaultComputers(): List<PcComputerNode> = listOf(
            PcComputerNode("mac-local", "K7deMac-mini-7.local", "macOS · Apple Silicon", true, 8)
        )

        fun defaultAgents(): List<PcAgentDescriptor> = listOf(
            PcAgentDescriptor(
                id = "omp-main",
                kind = PcAgentKind.OMP,
                displayName = "oh-my-pi (omp)",
                model = "auto / smart-code-routing",
                cliVersion = "19.8.14",
                runtime = "local-pty",
                online = true,
                capabilities = listOf("JSON-Stream", "Bash", "Skills", "Multi-Model")
            ),
            PcAgentDescriptor(
                id = "claude-code",
                kind = PcAgentKind.CLAUDE,
                displayName = "Claude Code",
                model = "claude-sonnet-4",
                cliVersion = "2.1.358",
                runtime = "local-pty",
                online = true,
                capabilities = listOf("Stream-JSON", "Edit", "MCP", "Git")
            ),
            PcAgentDescriptor(
                id = "codex-cli",
                kind = PcAgentKind.CODEX,
                displayName = "Codex CLI",
                model = "gpt-5-codex",
                cliVersion = "0.180.0",
                runtime = "local-pty",
                online = true,
                capabilities = listOf("Exec-JSON", "Sandbox", "Patch", "Git")
            ),
            PcAgentDescriptor(
                id = "pi-core",
                kind = PcAgentKind.PI,
                displayName = "pi Coding Agent",
                model = "omp-compat",
                cliVersion = "via omp 19.8.14",
                runtime = "omp-bridge",
                online = true,
                capabilities = listOf("Extension", "Bash", "Read/Write")
            )
        )

        fun defaultWorkspaces(): List<PcWorkspace> = listOf(
            PcWorkspace("ws-1", "mac-local", "chrome-extension", "/Users/k7/code/chrome-extension", "local", "herdr:p_84a1"),
            PcWorkspace("ws-2", "mac-local", "codex", "/Users/k7/code/codex", "main", "herdr:p_91c4"),
            PcWorkspace("ws-3", "mac-local", "userscript", "/Users/k7/code/userscript", "main", "herdr:p_30f9")
        )
    }
}

class OkHttpPcGatewayClient(
    private val json: Json = Json { ignoreUnknownKeys = true; isLenient = true; encodeDefaults = true }
) : PcGatewayClient {

    private val shortClient = OkHttpClient.Builder()
        .connectTimeout(4, TimeUnit.SECONDS)
        .readTimeout(12, TimeUnit.SECONDS)
        .writeTimeout(10, TimeUnit.SECONDS)
        .build()

    private val streamClient = OkHttpClient.Builder()
        .connectTimeout(6, TimeUnit.SECONDS)
        .readTimeout(0, TimeUnit.MILLISECONDS)
        .writeTimeout(15, TimeUnit.SECONDS)
        .build()

    private val jsonMediaType = "application/json; charset=utf-8".toMediaType()

    @Volatile
    private var lastReachableBaseUrl: String? = null

    @Volatile
    private var lastReachableConfigUrl: String? = null

    private fun validCachedBase(config: ConnectionConfig): String? {
        val primary = config.baseUrl.trim().trimEnd('/')
        val cached = lastReachableBaseUrl ?: return null
        if (lastReachableConfigUrl != primary) return null
        return cached.takeIf { it == primary || it == LOCALHOST_BRIDGE_URL }
    }

    private fun candidateBaseUrls(config: ConnectionConfig): List<String> {
        val primary = config.baseUrl.trim().trimEnd('/')
        val list = mutableListOf<String>()
        validCachedBase(config)?.let { cached ->
            if (cached !in list) list.add(cached)
        }
        if (primary.isNotEmpty() && primary !in list) list.add(primary)
        // Automatic USB adb-reverse fallback when phone is wired to Mac!
        if (LOCALHOST_BRIDGE_URL !in list) list.add(LOCALHOST_BRIDGE_URL)
        return list
    }

    private fun <T> executeWithFallback(
        config: ConnectionConfig,
        block: (baseUrl: String) -> T
    ): T {
        val primary = config.baseUrl.trim().trimEnd('/')
        var lastError: Throwable? = null
        for (base in candidateBaseUrls(config)) {
            try {
                val res = block(base)
                lastReachableBaseUrl = base
                lastReachableConfigUrl = primary
                return res
            } catch (e: IOException) {
                lastError = e
            }
        }
        throw lastError ?: IOException("无法连接 PC 网关 (${config.baseUrl})")
    }

    private fun buildRequest(config: ConnectionConfig, url: String): Request.Builder =
        Request.Builder()
            .url(url)
            .header("Authorization", "Bearer ${config.pairingToken}")
            .header("X-Transport-Mode", config.transportMode.name)

    override suspend fun checkHealth(config: ConnectionConfig): Result<GatewayHealthResponse> =
        withContext(Dispatchers.IO) {
            runCatching {
                executeWithFallback(config) { base ->
                    val req = buildRequest(config, "$base/v1/health").get().build()
                    shortClient.newCall(req).execute().use { res ->
                        if (!res.isSuccessful) error("HTTP ${res.code}: ${res.message}")
                        json.decodeFromString<GatewayHealthResponse>(res.body?.string().orEmpty())
                    }
                }
            }
        }

    override fun streamMessage(
        config: ConnectionConfig,
        sessionId: String,
        request: SendMessageRequest
    ): Flow<GatewayEvent> = callbackFlow {
        val base = validCachedBase(config) ?: config.baseUrl.trim().trimEnd('/')
        val url = "$base/v1/sessions/$sessionId/messages:stream"
        val payload = json.encodeToString(request).toRequestBody(jsonMediaType)
        val httpReq = buildRequest(config, url)
            .header("Accept", "text/event-stream")
            .post(payload)
            .build()

        var completedNormally = false

        val eventSource = EventSources.createFactory(streamClient).newEventSource(
            httpReq,
            object : EventSourceListener() {
                override fun onEvent(eventSource: EventSource, id: String?, type: String?, data: String) {
                    runCatching {
                        val frame = json.decodeFromString<WireGatewayFrame>(data)
                        when (frame.type) {
                            "run_started" -> trySend(GatewayEvent.RunStarted(frame.runId.orEmpty(), frame.agentId ?: request.agentId))
                            "thinking_delta" -> frame.step?.let { trySend(GatewayEvent.ThinkingStep(it)) }
                            "tool_call" -> frame.toolCall?.let { trySend(GatewayEvent.ToolTrace(it)) }
                            "approval_required" -> frame.approval?.let { trySend(GatewayEvent.ApprovalNeeded(it)) }
                            "content_delta" -> frame.delta?.let { trySend(GatewayEvent.ContentDelta(it)) }
                            "code_artifact" -> frame.artifact?.let { trySend(GatewayEvent.CodeReady(it)) }
                            "run_completed" -> {
                                completedNormally = true
                                trySend(GatewayEvent.RunCompleted(frame.elapsedSec ?: 0f))
                                close()
                            }
                            "error" -> {
                                completedNormally = true
                                trySend(GatewayEvent.Error(frame.message ?: "PC Gateway Error"))
                                close()
                            }
                        }
                    }
                }

                override fun onFailure(eventSource: EventSource, t: Throwable?, response: Response?) {
                    if (!completedNormally) {
                        val detail = t?.message ?: "连接 PC 网关失败 (HTTP ${response?.code ?: -1})"
                        trySend(GatewayEvent.Error(detail))
                    }
                    close()
                }

                override fun onClosed(eventSource: EventSource) {
                    if (!completedNormally) {
                        trySend(GatewayEvent.RunCompleted(0f))
                    }
                    close()
                }
            }
        )
        awaitClose { eventSource.cancel() }
    }

    override suspend fun submitApprovalDecision(
        config: ConnectionConfig,
        approvalId: String,
        payload: ApprovalDecisionPayload
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val body = json.encodeToString(payload).toRequestBody(jsonMediaType)
                val req = buildRequest(config, "$base/v1/approvals/$approvalId/decision")
                    .post(body)
                    .build()
                shortClient.newCall(req).execute().use { res ->
                    if (!res.isSuccessful) error("Approval callback failed: HTTP ${res.code}")
                }
            }
        }
    }

    override suspend fun fetchRunsAndApprovals(config: ConnectionConfig): Result<RunsSyncResponse> =
        withContext(Dispatchers.IO) {
            runCatching {
                executeWithFallback(config) { base ->
                    val req = buildRequest(config, "$base/v1/runs").get().build()
                    shortClient.newCall(req).execute().use { res ->
                        if (!res.isSuccessful) error("HTTP ${res.code}")
                        json.decodeFromString<RunsSyncResponse>(res.body?.string().orEmpty())
                    }
                }
            }
        }

    override suspend fun cancelRun(config: ConnectionConfig, runId: String): Result<Unit> =
        withContext(Dispatchers.IO) {
            runCatching {
                executeWithFallback(config) { base ->
                    val req = buildRequest(config, "$base/v1/runs/$runId/cancel")
                        .post("{}".toRequestBody(jsonMediaType))
                        .build()
                    shortClient.newCall(req).execute().use { res ->
                        if (!res.isSuccessful) error("HTTP ${res.code}")
                    }
                }
            }
        }

    override suspend fun createRemoteTestApproval(
        config: ConnectionConfig,
        agentId: String,
        workspaceId: String
    ): Result<ApprovalRequest> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val body = json.encodeToString(CreateTestApprovalRequest(agentId, workspaceId))
                    .toRequestBody(jsonMediaType)
                val req = buildRequest(config, "$base/v1/approvals/test")
                    .post(body)
                    .build()
                shortClient.newCall(req).execute().use { res ->
                    if (!res.isSuccessful) error("HTTP ${res.code}")
                    json.decodeFromString<ApprovalRequest>(res.body?.string().orEmpty())
                }
            }
        }
    }

    override suspend fun fetchPulseStories(
        config: ConnectionConfig,
        forceRefresh: Boolean
    ): Result<List<PulseStory>> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val suffix = if (forceRefresh) "?refresh=1" else ""
                val req = buildRequest(config, "$base/v1/pulse$suffix").get().build()
                shortClient.newCall(req).execute().use { res ->
                    if (!res.isSuccessful) error("HTTP ${res.code}")
                    val feed = json.decodeFromString<PulseFeedResponse>(res.body?.string().orEmpty())
                    feed.stories.map { it.toDomain() }
                }
            }
        }
    }

    override suspend fun enhanceAuroraPrompt(
        config: ConnectionConfig,
        prompt: String,
        style: String
    ): Result<String> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val body = json.encodeToString(AuroraEnhanceRequest(prompt, style))
                    .toRequestBody(jsonMediaType)
                val req = buildRequest(config, "$base/v1/aurora/enhance")
                    .post(body)
                    .build()
                shortClient.newCall(req).execute().use { res ->
                    if (!res.isSuccessful) error("HTTP ${res.code}")
                    json.decodeFromString<AuroraEnhanceResponse>(res.body?.string().orEmpty()).prompt
                }
            }
        }
    }

    override suspend fun generateAuroraArtwork(
        config: ConnectionConfig,
        prompt: String,
        style: String,
        ratio: String,
        quality: String
    ): Result<AuroraArtwork> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val body = json.encodeToString(AuroraGenerateRequest(prompt, style, ratio, quality))
                    .toRequestBody(jsonMediaType)
                val req = buildRequest(config, "$base/v1/aurora/generate")
                    .post(body)
                    .build()
                shortClient.newCall(req).execute().use { res ->
                    if (!res.isSuccessful) error("HTTP ${res.code}")
                    json.decodeFromString<AuroraArtwork>(res.body?.string().orEmpty())
                }
            }
        }
    }

    override suspend fun transcribeVoiceAudio(
        config: ConnectionConfig,
        audioBytes: ByteArray,
        ext: String
    ): Result<String> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val body = audioBytes.toRequestBody("application/octet-stream".toMediaType())
                val req = buildRequest(config, "$base/v1/voice/transcribe?ext=$ext")
                    .post(body)
                    .build()
                shortClient.newCall(req).execute().use { res ->
                    if (!res.isSuccessful) error("语音识别 HTTP ${res.code}")
                    json.decodeFromString<VoiceTranscribeResponse>(res.body?.string().orEmpty()).text
                }
            }
        }
    }

    override suspend fun addWorkspace(
        config: ConnectionConfig,
        path: String,
        name: String?,
        createIfMissing: Boolean,
        initGit: Boolean
    ): Result<WorkspaceMutationResponse> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val payload = json.encodeToString(
                    WorkspaceAddRequest(
                        path = path,
                        name = name,
                        createIfMissing = createIfMissing,
                        initGit = initGit
                    )
                ).toRequestBody(jsonMediaType)
                val req = buildRequest(config, "$base/v1/workspaces")
                    .post(payload)
                    .build()
                shortClient.newCall(req).execute().use { res ->
                    val raw = res.body?.string().orEmpty()
                    if (!res.isSuccessful) {
                        val errMsg = runCatching { json.decodeFromString<GatewayErrorEnvelope>(raw).error }.getOrNull()
                        error(errMsg?.takeIf { it.isNotBlank() } ?: "HTTP ${res.code}")
                    }
                    json.decodeFromString<WorkspaceMutationResponse>(raw)
                }
            }
        }
    }

    override suspend fun removeWorkspace(
        config: ConnectionConfig,
        workspaceId: String
    ): Result<WorkspaceMutationResponse> = withContext(Dispatchers.IO) {
        runCatching {
            executeWithFallback(config) { base ->
                val encoded = java.net.URLEncoder.encode(workspaceId, "UTF-8")
                val req = buildRequest(config, "$base/v1/workspaces/$encoded")
                    .delete()
                    .build()
                shortClient.newCall(req).execute().use { res ->
                    val raw = res.body?.string().orEmpty()
                    if (!res.isSuccessful) {
                        val errMsg = runCatching { json.decodeFromString<GatewayErrorEnvelope>(raw).error }.getOrNull()
                        error(errMsg?.takeIf { it.isNotBlank() } ?: "HTTP ${res.code}")
                    }
                    json.decodeFromString<WorkspaceMutationResponse>(raw)
                }
            }
        }
    }

    companion object {
        const val LOCALHOST_BRIDGE_URL = "http://127.0.0.1:8787"
    }
}
