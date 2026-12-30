package com.grokbot.android.ui.state

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.grokbot.android.data.local.GrokLocalStorage
import com.grokbot.android.data.local.PersistedAppState
import com.grokbot.android.data.protocol.*
import com.grokbot.android.data.repository.MockPcGatewayClient
import com.grokbot.android.data.repository.OkHttpPcGatewayClient
import com.grokbot.android.data.repository.PcGatewayClient
import com.grokbot.android.system.AppReleaseInfo
import com.grokbot.android.system.AppUpdateManager
import com.grokbot.android.system.ApprovalEventBus
import com.grokbot.android.system.ApprovalNotificationManager
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

enum class AppTab(val label: String) {
    CHAT("对话"),
    PULSE("热脉"),
    APPROVALS("任务"),
    AURORA("生图"),
    VOICE("语音"),
    AGENTS("节点"),
    SETTINGS("设置")
}

enum class SettingsSubpage(
    val title: String,
    val subtitle: String
) {
    APPEARANCE("配色方案", "共 12 套精选主题 · 实时生效并自动记住"),
    NODES("PC 节点与智能体矩阵", "多电脑节点 · omp / pi / Claude / Codex"),
    GATEWAY("PC 网关与接入方式", "LAN / Tailscale · Herdr / pi·omp 插件直连"),
    QUOTAS("能力配额与用量", "实时环形仪表 · 本机调用统计"),
    MEMORY("长期个人记忆", "公开透明 · 支持单条立即擦除"),
    SECURITY("安全与审批策略", "高危命令拦截 · 锁屏一键批准/拒绝"),
    ABOUT("协议与版本信息", "Grok Bot Android · Kotlin Compose")
}

enum class AppThemeMode(
    val label: String,
    val subtitle: String,
    val isDark: Boolean
) {
    OLED("极曜纯黑", "OLED Pure", true),
    GRAPHITE("石墨钛灰", "Titanium", true),
    MIDNIGHT("深海星蓝", "Midnight", true),
    EMERALD("极客翡翠", "Terminal", true),
    SOLAR("熔岩琥珀", "Solar Ember", true),
    NEBULA("星云冷紫", "Nebula", true),
    CRIMSON("绯红碳纤", "Crimson", true),
    NORD("北欧冰霜", "Nord Frost", true),
    DAYLIGHT("日光纸白", "Daylight", false),
    WARM_SAND("暖纸象牙", "Warm Ivory", false),
    MINT("青瓷薄荷", "Porcelain", false),
    ROSE("晨雾蔷薇", "Mist Rose", false)
}

enum class VoiceStage(val label: String) {
    LISTENING("正在聆听 · 可随时打断"),
    THINKING("正在调度 PC 智能体..."),
    SPEAKING("语音实时播报中"),
    MUTED("麦克风已静音")
}

data class GrokBotUiState(
    val activeTab: AppTab = AppTab.CHAT,
    val inChatDetail: Boolean = false,
    val settingsSubpage: SettingsSubpage? = null,
    val selectedProjectFilterId: String? = null,
    val themeMode: AppThemeMode = AppThemeMode.OLED,
    val connectionConfig: ConnectionConfig = ConnectionConfig(),
    val computers: List<PcComputerNode> = MockPcGatewayClient.defaultComputers(),
    val selectedComputerId: String = "mac-local",
    val pcOnline: Boolean = false,
    val agents: List<PcAgentDescriptor> = MockPcGatewayClient.defaultAgents(),
    val selectedAgentId: String = "omp-main",
    val workspaces: List<PcWorkspace> = MockPcGatewayClient.defaultWorkspaces(),
    val selectedWorkspaceId: String = "ws-1",
    val pinnedWorkspaceIds: List<String> = emptyList(),
    val recentWorkspaceIds: List<String> = emptyList(),
    val thinkingEnabled: Boolean = true,
    val deepSearchEnabled: Boolean = true,
    val ghostMode: Boolean = false,
    val requireBiometricForHighRisk: Boolean = true,
    val autoApproveReadOnly: Boolean = true,
    val memoryEnabled: Boolean = true,
    val directnessX: Float = 0.68f,
    val depthY: Float = 0.76f,
    val inputText: String = "",
    val attachments: List<String> = emptyList(),
    val isStreaming: Boolean = false,
    val speakingMessageId: String? = null,
    val messages: List<ChatMessage> = initialMessages(),
    val approvals: List<ApprovalRequest> = initialApprovals(),
    val backgroundRuns: List<PcBackgroundRun> = initialBackgroundRuns(),
    val activeApprovalSheetId: String? = null,
    val activeCodeCanvas: CodeArtifact? = null,
    val activeCitation: CitationCard? = null,
    val activeShareMessage: ChatMessage? = null,
    val activeSessionId: String = "s1",
    val sessions: List<ChatSessionSummary> = initialSessions(),
    val sessionMessages: Map<String, List<ChatMessage>> = initialSessionMessages(),
    // Pulse
    val pulseCategory: String = "全部",
    val pulseSyncedLabel: String = "待同步",
    val pulseStories: List<PulseStory> = initialPulseStories(),
    // Aurora
    val auroraPrompt: String = "黑曜石工业质感星际控制台，冷青全息光轨切过暗色钛金属表面，85mm 浅景深电影摄影",
    val auroraStyle: String = "电影摄影",
    val auroraRatio: String = "1:1",
    val auroraQuality: String = "2K",
    val auroraGenerating: Boolean = false,
    val auroraArtworks: List<AuroraArtwork> = initialArtworks(),
    val activeLightboxArtwork: AuroraArtwork? = null,
    // Voice + Vision
    val voiceStage: VoiceStage = VoiceStage.MUTED,
    val voiceVisionEnabled: Boolean = false,
    val voiceTranscript: List<Pair<Boolean, String>> = listOf(
        true to "让 PC 上的 omp 检查一下当前分支的状态",
        false to "点击下方麦克风开始语音直控，或直接点快捷指令调度 PC 端智能体。"
    ),
    // Settings: Memory & Quotas & Updates
    val memories: List<MemoryItem> = initialMemories(),
    val quotas: List<QuotaMetric> = initialQuotas(),
    val updateChecking: Boolean = false,
    val updateStatusText: String = "当前 v${AppUpdateManager.currentVersion} · 从 GitHub Releases 检查更新",
    val availableRelease: AppReleaseInfo? = null,
    val updateDownloadProgress: Float? = null,
    val bannerToast: String? = null
) {
    val selectedComputer: PcComputerNode
        get() = computers.firstOrNull { it.id == selectedComputerId }
            ?: computers.firstOrNull()
            ?: PcComputerNode("mac-local", "Mac", "macOS", false, 0)

    val selectedAgent: PcAgentDescriptor
        get() = agents.firstOrNull { it.id == selectedAgentId }
            ?: agents.firstOrNull()
            ?: PcAgentDescriptor("omp-main", PcAgentKind.OMP, "oh-my-pi (omp)", "auto", "local", online = false)

    val selectedWorkspace: PcWorkspace
        get() = workspaces.firstOrNull { it.id == selectedWorkspaceId }
            ?: workspaces.firstOrNull()
            ?: PcWorkspace("ws-1", "mac-local", "workspace", "~/code", "main", "herdr:p_local")

    val orderedWorkspaces: List<PcWorkspace>
        get() {
            val pinRank = pinnedWorkspaceIds.withIndex().associate { it.value to it.index }
            val recentRank = recentWorkspaceIds.withIndex().associate { it.value to it.index }
            return workspaces.sortedWith(
                compareBy<PcWorkspace>(
                    { if (it.id in pinRank) 0 else if (it.id in recentRank) 1 else 2 },
                    { pinRank[it.id] ?: recentRank[it.id] ?: Int.MAX_VALUE },
                    { it.name.lowercase() }
                )
            )
        }

    val pendingApprovalCount: Int
        get() = approvals.count { it.status == ApprovalStatus.PENDING }

    val activeRunningCount: Int
        get() = backgroundRuns.count { it.status == "running" || it.status == "waiting_approval" }
}

class GrokBotViewModel : ViewModel() {

    private val mockClient: PcGatewayClient = MockPcGatewayClient()
    private val liveClient: PcGatewayClient = OkHttpPcGatewayClient()

    private val _uiState = MutableStateFlow(GrokBotUiState())
    val uiState: StateFlow<GrokBotUiState> = _uiState.asStateFlow()

    private var storage: GrokLocalStorage? = null
    private var storageAttached = false
    private var saveJob: Job? = null
    private var streamJob: Job? = null
    private var voiceStreamJob: Job? = null
    private var pollJob: Job? = null
    private var activeRunId: String? = null
    private var onRemoteApprovalNotifier: ((ApprovalRequest) -> Unit)? = null
    private val notifiedApprovalIds = mutableSetOf<String>()

    init {
        viewModelScope.launch {
            ApprovalEventBus.actions.collect { action ->
                resolveApproval(
                    approvalId = action.approvalId,
                    approve = action.decision == "approve",
                    scope = "once",
                    biometricVerified = false,
                    skipRemotePost = !_uiState.value.connectionConfig.useMockGateway
                )
            }
        }
    }

    fun attachStorage(
        localStorage: GrokLocalStorage,
        onNewPendingApproval: (ApprovalRequest) -> Unit
    ) {
        onRemoteApprovalNotifier = onNewPendingApproval
        if (storageAttached) return
        storageAttached = true
        storage = localStorage

        val saved = localStorage.loadState()
        if (saved != null) {
            _uiState.update { cur ->
                val mergedSessions = saved.sessions
                val mergedMap = saved.sessionMessages
                val activeId = saved.activeSessionId.takeIf { id -> mergedSessions.any { it.id == id } }
                    ?: mergedSessions.firstOrNull()?.id ?: saved.activeSessionId
                val activeMsgs = if (mergedSessions.isEmpty()) emptyList() else (mergedMap[activeId] ?: cur.messages)
                cur.copy(
                    connectionConfig = saved.connectionConfig,
                    selectedComputerId = saved.selectedComputerId,
                    selectedAgentId = saved.selectedAgentId,
                    selectedWorkspaceId = saved.selectedWorkspaceId,
                    selectedProjectFilterId = saved.selectedProjectFilterId,
                    pinnedWorkspaceIds = saved.pinnedWorkspaceIds,
                    recentWorkspaceIds = saved.recentWorkspaceIds,
                    thinkingEnabled = saved.thinkingEnabled,
                    deepSearchEnabled = saved.deepSearchEnabled,
                    requireBiometricForHighRisk = saved.requireBiometricForHighRisk,
                    autoApproveReadOnly = saved.autoApproveReadOnly,
                    memoryEnabled = saved.memoryEnabled,
                    directnessX = saved.directnessX,
                    depthY = saved.depthY,
                    activeSessionId = activeId,
                    sessions = mergedSessions,
                    sessionMessages = mergedMap,
                    messages = activeMsgs,
                    memories = saved.memories,
                    auroraArtworks = saved.auroraArtworks
                )
            }
        } else {
            scheduleSave()
        }

        // Initial auto-connect & background run sync
        testConnection(silent = true)
        refreshPulse(silent = true)
        checkForUpdates(silent = true)
        startLiveSyncLoop()
    }

    private fun startLiveSyncLoop() {
        pollJob?.cancel()
        pollJob = viewModelScope.launch {
            while (isActive) {
                delay(5000)
                if (!_uiState.value.connectionConfig.useMockGateway) {
                    syncRunsFromGateway(silent = true)
                }
            }
        }
    }

    private fun scheduleSave() {
        val local = storage ?: return
        saveJob?.cancel()
        saveJob = viewModelScope.launch(Dispatchers.IO) {
            delay(350)
            val s = _uiState.value
            val fullMap = if (s.ghostMode) {
                s.sessionMessages - s.activeSessionId
            } else {
                s.sessionMessages + (s.activeSessionId to s.messages.map { it.copy(isStreaming = false) })
            }
            local.saveState(
                PersistedAppState(
                    connectionConfig = s.connectionConfig,
                    selectedComputerId = s.selectedComputerId,
                    selectedAgentId = s.selectedAgentId,
                    selectedWorkspaceId = s.selectedWorkspaceId,
                    selectedProjectFilterId = s.selectedProjectFilterId,
                    pinnedWorkspaceIds = s.pinnedWorkspaceIds,
                    recentWorkspaceIds = s.recentWorkspaceIds,
                    thinkingEnabled = s.thinkingEnabled,
                    deepSearchEnabled = s.deepSearchEnabled,
                    requireBiometricForHighRisk = s.requireBiometricForHighRisk,
                    autoApproveReadOnly = s.autoApproveReadOnly,
                    memoryEnabled = s.memoryEnabled,
                    directnessX = s.directnessX,
                    depthY = s.depthY,
                    activeSessionId = s.activeSessionId,
                    sessions = s.sessions.take(30),
                    sessionMessages = fullMap.entries.take(20).associate { it.key to it.value.takeLast(60) },
                    memories = s.memories,
                    auroraArtworks = s.auroraArtworks.take(24)
                )
            )
        }
    }

    private fun activeClient(): PcGatewayClient =
        if (_uiState.value.connectionConfig.useMockGateway) mockClient else liveClient

    fun selectTab(tab: AppTab) {
        _uiState.update {
            it.copy(
                activeTab = tab,
                inChatDetail = if (tab == AppTab.CHAT) false else it.inChatDetail,
                settingsSubpage = if (tab == AppTab.SETTINGS) null else it.settingsSubpage
            )
        }
        if (tab == AppTab.APPROVALS && !_uiState.value.connectionConfig.useMockGateway) {
            viewModelScope.launch { syncRunsFromGateway(silent = true) }
        }
    }

    fun openSettingsSubpage(subpage: SettingsSubpage) = _uiState.update {
        it.copy(activeTab = AppTab.SETTINGS, settingsSubpage = subpage)
    }

    fun exitSettingsSubpage() = _uiState.update {
        it.copy(settingsSubpage = null)
    }

    fun exitChatDetail() = _uiState.update { it.copy(inChatDetail = false) }
    fun openChatDetail() = _uiState.update { it.copy(activeTab = AppTab.CHAT, inChatDetail = true) }
    fun setProjectFilter(workspaceId: String?) {
        _uiState.update { s ->
            val nextRecent = if (workspaceId != null) {
                (listOf(workspaceId) + s.recentWorkspaceIds.filterNot { it == workspaceId }).take(12)
            } else s.recentWorkspaceIds
            s.copy(selectedProjectFilterId = workspaceId, recentWorkspaceIds = nextRecent)
        }
        scheduleSave()
    }

    fun togglePinWorkspace(workspaceId: String) {
        val ws = _uiState.value.workspaces.firstOrNull { it.id == workspaceId } ?: return
        _uiState.update { s ->
            val pinned = workspaceId in s.pinnedWorkspaceIds
            val nextPinned = if (pinned) s.pinnedWorkspaceIds.filterNot { it == workspaceId }
            else listOf(workspaceId) + s.pinnedWorkspaceIds
            s.copy(
                pinnedWorkspaceIds = nextPinned,
                bannerToast = if (pinned) "已取消置顶 ${ws.name}" else "已置顶 ${ws.name}"
            )
        }
        scheduleSave()
    }

    fun addCustomWorkspace(
        path: String,
        createIfMissing: Boolean = false,
        initGit: Boolean = false,
        onResult: (PcWorkspace?) -> Unit = {}
    ) {
        val trimmed = path.trim()
        if (trimmed.isEmpty()) {
            showToast("请输入文件夹名称或路径")
            onResult(null)
            return
        }
        val cfg = _uiState.value.connectionConfig
        viewModelScope.launch {
            val res = activeClient().addWorkspace(
                config = cfg,
                path = trimmed,
                name = null,
                createIfMissing = createIfMissing,
                initGit = initGit
            )
            res.onSuccess { mutation ->
                val added = mutation.workspace
                _uiState.update { s ->
                    val merged = mutation.workspaces ?: if (added != null) {
                        listOf(added) + s.workspaces.filterNot { it.id == added.id }
                    } else s.workspaces
                    val nextRecent = if (added != null) {
                        (listOf(added.id) + s.recentWorkspaceIds.filterNot { it == added.id }).take(12)
                    } else s.recentWorkspaceIds
                    s.copy(
                        workspaces = merged,
                        recentWorkspaceIds = nextRecent,
                        pcOnline = true,
                        bannerToast = if (createIfMissing) {
                            "已新建工作区文件夹：${added?.name ?: trimmed}"
                        } else {
                            "已添加工作区目录：${added?.name ?: trimmed}"
                        }
                    )
                }
                scheduleSave()
                onResult(added)
            }.onFailure { err ->
                showToast("${if (createIfMissing) "新建" else "添加"}工作区失败：${err.message}")
                onResult(null)
            }
        }
    }

    fun removeCustomWorkspace(workspaceId: String) {
        val target = _uiState.value.workspaces.firstOrNull { it.id == workspaceId } ?: return
        val cfg = _uiState.value.connectionConfig
        viewModelScope.launch {
            val res = activeClient().removeWorkspace(cfg, workspaceId)
            res.onSuccess { mutation ->
                _uiState.update { s ->
                    val merged = mutation.workspaces ?: s.workspaces.filterNot { it.id == workspaceId }
                    val nextFilter = if (s.selectedProjectFilterId == workspaceId) null else s.selectedProjectFilterId
                    val nextWsId = if (s.selectedWorkspaceId == workspaceId) {
                        merged.firstOrNull()?.id ?: s.selectedWorkspaceId
                    } else s.selectedWorkspaceId
                    s.copy(
                        workspaces = merged,
                        pinnedWorkspaceIds = s.pinnedWorkspaceIds.filterNot { it == workspaceId },
                        recentWorkspaceIds = s.recentWorkspaceIds.filterNot { it == workspaceId },
                        selectedProjectFilterId = nextFilter,
                        selectedWorkspaceId = nextWsId,
                        bannerToast = "已移除自定义工作区：${target.name}"
                    )
                }
                scheduleSave()
            }.onFailure { err ->
                showToast("移除工作区失败：${err.message}")
            }
        }
    }
    fun setThemeMode(mode: AppThemeMode) = _uiState.update { it.copy(themeMode = mode) }
    fun setSpeakingMessageId(id: String?) = _uiState.update { it.copy(speakingMessageId = id) }

    fun selectSession(session: ChatSessionSummary) {
        val targetAgentId = when (session.agentKind) {
            PcAgentKind.OMP -> "omp-main"
            PcAgentKind.PI -> "pi-core"
            PcAgentKind.CLAUDE -> "claude-code"
            PcAgentKind.CODEX -> "codex-cli"
            PcAgentKind.CUSTOM -> _uiState.value.selectedAgentId
        }
        val targetWs = _uiState.value.workspaces.firstOrNull {
            it.id == session.workspaceId || it.paneRef == session.paneRef || it.name == session.workspaceName
        }
        val targetWsId = targetWs?.id ?: _uiState.value.selectedWorkspaceId
        val targetComputerId = targetWs?.computerId ?: _uiState.value.selectedComputerId
        _uiState.update { s ->
            val savedMap = s.sessionMessages + (s.activeSessionId to s.messages)
            val loadedMessages = savedMap[session.id] ?: emptyList()
            s.copy(
                activeTab = AppTab.CHAT,
                inChatDetail = true,
                activeSessionId = session.id,
                selectedAgentId = targetAgentId,
                selectedWorkspaceId = targetWsId,
                selectedComputerId = targetComputerId,
                messages = loadedMessages,
                sessionMessages = savedMap
            )
        }
        scheduleSave()
    }

    fun startNewChatInProject(workspaceId: String? = null) {
        streamJob?.cancel()
        val state = _uiState.value
        val ws = workspaceId?.let { id -> state.workspaces.firstOrNull { it.id == id } } ?: state.selectedWorkspace
        val newId = "s_${UUID.randomUUID().toString().take(6)}"
        val summary = ChatSessionSummary(
            id = newId,
            title = "新会话 · ${ws.name}",
            agentKind = state.selectedAgent.kind,
            workspaceName = ws.name,
            paneRef = ws.paneRef,
            updatedAt = "刚刚",
            pinned = false,
            workspaceId = ws.id,
            lastMessagePreview = "等待发送指令给 ${state.selectedAgent.displayName}..."
        )
        _uiState.update { s ->
            val savedMap = s.sessionMessages + (s.activeSessionId to s.messages) + (newId to emptyList())
            s.copy(
                activeTab = AppTab.CHAT,
                inChatDetail = true,
                activeSessionId = newId,
                selectedWorkspaceId = ws.id,
                selectedComputerId = ws.computerId,
                messages = emptyList(),
                isStreaming = false,
                attachments = emptyList(),
                sessions = listOf(summary) + s.sessions,
                sessionMessages = savedMap,
                bannerToast = "已在 ${ws.name} 新建会话"
            )
        }
        scheduleSave()
    }

    fun selectComputer(computerId: String) {
        val comp = _uiState.value.computers.firstOrNull { it.id == computerId } ?: return
        val firstWs = _uiState.value.workspaces.firstOrNull { it.computerId == computerId }
        _uiState.update {
            it.copy(
                selectedComputerId = computerId,
                selectedWorkspaceId = firstWs?.id ?: it.selectedWorkspaceId,
                bannerToast = "已切换 PC 节点：${comp.name}"
            )
        }
        scheduleSave()
    }

    fun selectAgent(agentId: String) {
        val name = _uiState.value.agents.firstOrNull { it.id == agentId }?.displayName ?: agentId
        _uiState.update { it.copy(selectedAgentId = agentId, bannerToast = "当前 PC 智能体：$name") }
        scheduleSave()
    }

    fun selectWorkspace(workspaceId: String) {
        val ws = _uiState.value.workspaces.firstOrNull { it.id == workspaceId } ?: return
        _uiState.update {
            it.copy(
                selectedWorkspaceId = workspaceId,
                selectedComputerId = ws.computerId,
                bannerToast = "已挂载 ${ws.name} (${ws.paneRef})"
            )
        }
        scheduleSave()
    }

    fun toggleThinking() {
        _uiState.update { it.copy(thinkingEnabled = !it.thinkingEnabled) }
        scheduleSave()
    }

    fun toggleDeepSearch() {
        _uiState.update { it.copy(deepSearchEnabled = !it.deepSearchEnabled) }
        scheduleSave()
    }

    fun toggleGhostMode() = _uiState.update {
        val next = !it.ghostMode
        it.copy(ghostMode = next, bannerToast = if (next) "已开启无痕临时会话" else "已关闭无痕模式")
    }

    fun updateStyleMatrix(directness: Float, depth: Float) {
        _uiState.update { it.copy(directnessX = directness.coerceIn(0f, 1f), depthY = depth.coerceIn(0f, 1f)) }
        scheduleSave()
    }

    fun updateInputText(text: String) = _uiState.update { it.copy(inputText = text) }

    fun addAttachment(label: String) = _uiState.update {
        it.copy(attachments = it.attachments + label, bannerToast = "已挂载上下文：$label")
    }

    fun removeAttachment(index: Int) = _uiState.update { s ->
        s.copy(attachments = s.attachments.filterIndexed { i, _ -> i != index })
    }

    fun openCodeCanvas(artifact: CodeArtifact?) = _uiState.update { it.copy(activeCodeCanvas = artifact) }
    fun openCitation(card: CitationCard?) = _uiState.update { it.copy(activeCitation = card) }
    fun openShareCard(message: ChatMessage?) = _uiState.update { it.copy(activeShareMessage = message) }

    fun updateConnectionConfig(baseUrl: String, token: String, mode: PcTransportMode, useMock: Boolean) {
        _uiState.update {
            it.copy(
                connectionConfig = ConnectionConfig(
                    baseUrl = baseUrl,
                    pairingToken = token,
                    transportMode = mode,
                    useMockGateway = useMock
                )
            )
        }
        scheduleSave()
    }

    fun toggleBiometricPolicy() {
        _uiState.update { it.copy(requireBiometricForHighRisk = !it.requireBiometricForHighRisk) }
        scheduleSave()
    }

    fun toggleAutoApproveReadOnly() {
        _uiState.update { it.copy(autoApproveReadOnly = !it.autoApproveReadOnly) }
        scheduleSave()
    }

    fun toggleMemoryEnabled() {
        _uiState.update { it.copy(memoryEnabled = !it.memoryEnabled) }
        scheduleSave()
    }

    fun deleteMemory(id: String) {
        _uiState.update {
            it.copy(memories = it.memories.filterNot { m -> m.id == id }, bannerToast = "已擦除该条长期记忆")
        }
        scheduleSave()
    }

    fun clearToast() = _uiState.update { it.copy(bannerToast = null) }
    fun showToast(msg: String) = _uiState.update { it.copy(bannerToast = msg) }

    fun testConnection(silent: Boolean = false) {
        viewModelScope.launch {
            val start = System.currentTimeMillis()
            val result = activeClient().checkHealth(_uiState.value.connectionConfig)
            val rtt = (System.currentTimeMillis() - start).toInt().coerceAtLeast(1)
            result.onSuccess { health ->
                _uiState.update { s ->
                    val computers = health.computers.ifEmpty { s.computers }.map { c ->
                        c.copy(latencyMs = rtt)
                    }
                    val workspaces = health.workspaces.ifEmpty { s.workspaces }
                    val agents = health.agents.ifEmpty { s.agents }
                    val validComputerId = computers.firstOrNull { it.id == s.selectedComputerId }?.id
                        ?: computers.firstOrNull()?.id ?: s.selectedComputerId
                    val validWsId = workspaces.firstOrNull { it.id == s.selectedWorkspaceId }?.id
                        ?: workspaces.firstOrNull()?.id ?: s.selectedWorkspaceId
                    val validAgentId = agents.firstOrNull { it.id == s.selectedAgentId }?.id
                        ?: agents.firstOrNull()?.id ?: s.selectedAgentId
                    val validFilterId = s.selectedProjectFilterId?.takeIf { fid ->
                        workspaces.any { it.id == fid }
                    }
                    s.copy(
                        pcOnline = true,
                        computers = computers,
                        selectedComputerId = validComputerId,
                        agents = agents,
                        selectedAgentId = validAgentId,
                        workspaces = workspaces,
                        selectedWorkspaceId = validWsId,
                        selectedProjectFilterId = validFilterId,
                        bannerToast = if (silent) s.bannerToast else "已连上 ${health.hostname} (${health.transportMode.label} · ${rtt}ms)"
                    )
                }
                if (!_uiState.value.connectionConfig.useMockGateway) {
                    syncRunsFromGateway(silent = true)
                }
                scheduleSave()
            }.onFailure { err ->
                _uiState.update {
                    it.copy(
                        pcOnline = false,
                        bannerToast = if (silent) it.bannerToast else "连接失败：${err.message ?: "请检查 PC 网关是否已启动"}"
                    )
                }
            }
        }
    }

    private suspend fun syncRunsFromGateway(silent: Boolean = true) {
        val cfg = _uiState.value.connectionConfig
        if (cfg.useMockGateway) return
        liveClient.fetchRunsAndApprovals(cfg).onSuccess { synced ->
            val newPending = synced.approvals.filter {
                it.status == ApprovalStatus.PENDING && it.id !in notifiedApprovalIds
            }
            newPending.forEach { req ->
                notifiedApprovalIds.add(req.id)
                onRemoteApprovalNotifier?.invoke(req)
            }
            _uiState.update { s ->
                s.copy(
                    pcOnline = true,
                    backgroundRuns = synced.runs,
                    approvals = synced.approvals,
                    quotas = if (synced.quotas.isNotEmpty()) synced.quotas else s.quotas
                )
            }
        }.onFailure {
            if (!silent) {
                showToast("同步 PC 后台任务失败")
            }
        }
    }

    fun newChat() {
        startNewChatInProject(null)
    }

    fun sendMessage(overridePrompt: String? = null, onApprovalRequested: ((ApprovalRequest) -> Unit)? = null) {
        val state = _uiState.value
        val raw = (overridePrompt ?: state.inputText).trim()
        if (raw.isEmpty() || state.isStreaming) return

        var effectivePrompt = raw
        val slashAgentMap = mapOf(
            "/omp" to "omp-main",
            "/pi" to "pi-core",
            "/codex" to "codex-cli",
            "/claude" to "claude-code"
        )
        for ((prefix, targetId) in slashAgentMap) {
            if (raw.startsWith(prefix)) {
                selectAgent(targetId)
                effectivePrompt = raw.removePrefix(prefix).trim()
                if (effectivePrompt.isEmpty()) {
                    _uiState.update { it.copy(inputText = "") }
                    return
                }
                break
            }
        }

        val current = _uiState.value
        val now = currentClock()
        val userMsg = ChatMessage(
            id = "u_${UUID.randomUUID().toString().take(8)}",
            isUser = true,
            timestamp = now,
            content = effectivePrompt
        )
        val assistantId = "a_${UUID.randomUUID().toString().take(8)}"
        val placeholder = ChatMessage(
            id = assistantId,
            isUser = false,
            timestamp = now,
            agentName = current.selectedAgent.displayName,
            agentKind = current.selectedAgent.kind,
            paneRef = current.selectedWorkspace.paneRef,
            isStreaming = true
        )

        val outboundAttachments = buildList {
            addAll(current.attachments)
            if (current.memoryEnabled && !current.ghostMode && current.memories.isNotEmpty()) {
                current.memories.take(3).forEach { mem ->
                    add("[长期记忆] ${mem.text}")
                }
            }
        }

        _uiState.update {
            val nextMsgs = it.messages + userMsg + placeholder
            val updatedSessions = it.sessions.map { sess ->
                if (sess.id == it.activeSessionId) {
                    sess.copy(
                        title = if (sess.title.startsWith("新会话")) effectivePrompt.take(22) else sess.title,
                        lastMessagePreview = effectivePrompt,
                        updatedAt = "刚刚"
                    )
                } else sess
            }
            it.copy(
                activeTab = AppTab.CHAT,
                inChatDetail = true,
                inputText = "",
                attachments = emptyList(),
                isStreaming = true,
                messages = nextMsgs,
                sessions = updatedSessions,
                sessionMessages = if (it.ghostMode) it.sessionMessages else it.sessionMessages + (it.activeSessionId to nextMsgs)
            )
        }
        scheduleSave()

        val req = SendMessageRequest(
            agentId = current.selectedAgentId,
            computerId = current.selectedComputerId,
            workspaceId = current.selectedWorkspaceId,
            paneRef = current.selectedWorkspace.paneRef,
            prompt = effectivePrompt,
            attachments = outboundAttachments,
            options = RunOptions(
                thinkingEnabled = current.thinkingEnabled,
                deepSearchEnabled = current.deepSearchEnabled,
                approvalPolicy = if (current.requireBiometricForHighRisk) "ask_write_and_shell" else "auto",
                style = OutputStyle(current.directnessX, current.depthY)
            )
        )

        streamJob?.cancel()
        activeRunId = null
        streamJob = viewModelScope.launch {
            activeClient().streamMessage(current.connectionConfig, current.activeSessionId, req).collect { event ->
                when (event) {
                    is GatewayEvent.RunStarted -> {
                        activeRunId = event.runId
                        _uiState.update { it.copy(pcOnline = true) }
                    }
                    is GatewayEvent.ThinkingStep -> updateAssistant(assistantId) { msg ->
                        msg.copy(thinkingTrace = msg.thinkingTrace + event.step)
                    }
                    is GatewayEvent.ToolTrace -> updateAssistant(assistantId) { msg ->
                        val idx = msg.toolCalls.indexOfFirst { it.id == event.trace.id }
                        if (idx >= 0) {
                            val existing = msg.toolCalls[idx]
                            val mergedSummary = if (event.trace.summary == "执行完成" && existing.summary.isNotBlank()) {
                                existing.summary
                            } else {
                                event.trace.summary
                            }
                            val updated = msg.toolCalls.toMutableList()
                            updated[idx] = event.trace.copy(summary = mergedSummary)
                            msg.copy(toolCalls = updated)
                        } else {
                            msg.copy(toolCalls = msg.toolCalls + event.trace)
                        }
                    }
                    is GatewayEvent.ApprovalNeeded -> {
                        notifiedApprovalIds.add(event.request.id)
                        _uiState.update { s ->
                            val exists = s.approvals.any { it.id == event.request.id }
                            s.copy(
                                approvals = if (exists) s.approvals else listOf(event.request) + s.approvals,
                                activeApprovalSheetId = event.request.id
                            )
                        }
                        updateAssistant(assistantId) { msg -> msg.copy(pendingApprovalId = event.request.id) }
                        onApprovalRequested?.invoke(event.request)
                    }
                    is GatewayEvent.ContentDelta -> updateAssistant(assistantId) { msg ->
                        msg.copy(content = msg.content + event.delta)
                    }
                    is GatewayEvent.CodeReady -> updateAssistant(assistantId) { msg ->
                        msg.copy(codeArtifact = event.artifact)
                    }
                    is GatewayEvent.RunCompleted -> {
                        activeRunId = null
                        updateAssistant(assistantId) { msg ->
                            msg.copy(isStreaming = false, thinkingSeconds = event.elapsedSec)
                        }
                        _uiState.update { s ->
                            val finalPreview = s.messages.lastOrNull()?.content
                                ?.replace(Regex("[#*`\\n]+"), " ")
                                ?.trim()
                                ?.take(46)
                                ?: ""
                            s.copy(
                                isStreaming = false,
                                sessions = s.sessions.map { sess ->
                                    if (sess.id == s.activeSessionId && finalPreview.isNotEmpty()) {
                                        sess.copy(lastMessagePreview = finalPreview, updatedAt = "刚刚")
                                    } else sess
                                },
                                sessionMessages = s.sessionMessages + (s.activeSessionId to s.messages)
                            )
                        }
                        scheduleSave()
                        if (!_uiState.value.connectionConfig.useMockGateway) {
                            syncRunsFromGateway(silent = true)
                        }
                    }
                    is GatewayEvent.Error -> {
                        activeRunId = null
                        updateAssistant(assistantId) { msg ->
                            val hint = if (msg.content.isEmpty()) {
                                "连接 PC 网关失败：${event.message}\n\n请确认 Mac 端已运行 `pc-gateway/start-gateway.sh`，或在「设置 → PC 网关与接入方式」检查地址或切换演示模式。"
                            } else {
                                "${msg.content}\n\n[网关异常] ${event.message}"
                            }
                            msg.copy(isStreaming = false, content = hint)
                        }
                        _uiState.update { s ->
                            s.copy(
                                isStreaming = false,
                                pcOnline = false,
                                sessionMessages = s.sessionMessages + (s.activeSessionId to s.messages),
                                bannerToast = event.message
                            )
                        }
                        scheduleSave()
                    }
                }
            }
        }
    }

    fun stopStreaming() {
        val runToCancel = activeRunId
        activeRunId = null
        streamJob?.cancel()
        _uiState.update { s ->
            val updatedMsgs = s.messages.map { if (it.isStreaming) it.copy(isStreaming = false) else it }
            s.copy(
                isStreaming = false,
                messages = updatedMsgs,
                sessionMessages = s.sessionMessages + (s.activeSessionId to updatedMsgs),
                bannerToast = "已向 PC 端发送中止指令 (SIGINT)"
            )
        }
        scheduleSave()
        if (!runToCancel.isNullOrBlank() && !_uiState.value.connectionConfig.useMockGateway) {
            viewModelScope.launch {
                liveClient.cancelRun(_uiState.value.connectionConfig, runToCancel)
                syncRunsFromGateway(silent = true)
            }
        }
    }

    // Pulse
    fun setPulseCategory(cat: String) = _uiState.update { it.copy(pulseCategory = cat) }

    fun refreshPulse(silent: Boolean = false) {
        viewModelScope.launch {
            val cfg = _uiState.value.connectionConfig
            if (cfg.useMockGateway) {
                if (!silent) {
                    _uiState.update { it.copy(pulseSyncedLabel = "刚刚", bannerToast = "已刷新热脉列表（Mock 模式）") }
                }
                return@launch
            }
            liveClient.fetchPulseStories(cfg, forceRefresh = !silent).onSuccess { stories ->
                if (stories.isNotEmpty()) {
                    _uiState.update {
                        it.copy(
                            pulseStories = stories,
                            pulseSyncedLabel = "刚刚",
                            bannerToast = if (silent) it.bannerToast else "已同步 ${stories.size} 条最新全球科技热脉"
                        )
                    }
                } else if (!silent) {
                    _uiState.update { it.copy(pulseSyncedLabel = "刚刚", bannerToast = "热脉已是最新") }
                }
            }.onFailure {
                if (!silent) {
                    _uiState.update { it.copy(bannerToast = "实时热脉拉取失败，保留本地缓存") }
                }
            }
        }
    }

    // Aurora
    fun updateAuroraPrompt(p: String) = _uiState.update { it.copy(auroraPrompt = p) }
    fun setAuroraStyle(s: String) = _uiState.update { it.copy(auroraStyle = s) }
    fun setAuroraRatio(r: String) = _uiState.update { it.copy(auroraRatio = r) }
    fun toggleAuroraQuality() = _uiState.update { it.copy(auroraQuality = if (it.auroraQuality == "2K") "HD" else "2K") }

    fun enhanceAuroraPrompt() {
        val cur = _uiState.value
        viewModelScope.launch {
            val enhanced = activeClient()
                .enhanceAuroraPrompt(cur.connectionConfig, cur.auroraPrompt, cur.auroraStyle)
                .getOrElse {
                    "${cur.auroraPrompt}，anamorphic 85mm f/1.4 浅景深，冷青体积光与细腻胶片颗粒"
                }
            _uiState.update {
                it.copy(auroraPrompt = enhanced, bannerToast = "已润色为电影级提示词")
            }
        }
    }

    fun generateAuroraArtwork() {
        if (_uiState.value.auroraGenerating) return
        val cur = _uiState.value
        _uiState.update { it.copy(auroraGenerating = true) }
        viewModelScope.launch {
            val result = activeClient().generateAuroraArtwork(
                config = cur.connectionConfig,
                prompt = cur.auroraPrompt,
                style = cur.auroraStyle,
                ratio = cur.auroraRatio,
                quality = cur.auroraQuality
            )
            val created = result.getOrElse {
                val kinds = listOf("obsidian", "rain", "monolith", "glass")
                AuroraArtwork(
                    id = "art_${UUID.randomUUID().toString().take(6)}",
                    title = "Aurora 渲染 #${cur.auroraArtworks.size + 1}",
                    style = cur.auroraStyle,
                    ratio = cur.auroraRatio,
                    seed = (1000000L..9999999L).random(),
                    cfg = 6.5f,
                    steps = if (cur.auroraQuality == "2K") 32 else 24,
                    prompt = cur.auroraPrompt,
                    kind = kinds[cur.auroraArtworks.size % kinds.size]
                )
            }
            _uiState.update {
                it.copy(
                    auroraGenerating = false,
                    auroraArtworks = listOf(created) + it.auroraArtworks,
                    bannerToast = "Aurora ${cur.auroraQuality} 渲染完成"
                )
            }
            scheduleSave()
        }
    }

    fun openLightbox(art: AuroraArtwork?) = _uiState.update { it.copy(activeLightboxArtwork = art) }

    fun sendArtworkToChat(art: AuroraArtwork) {
        _uiState.update {
            it.copy(
                activeLightboxArtwork = null,
                activeTab = AppTab.CHAT,
                inChatDetail = true,
                attachments = listOf("${art.title}.png (Prompt: ${art.prompt.take(40)})"),
                bannerToast = "已携带作品回到对话，可直接自然语言局部修改"
            )
        }
    }

    // Approvals
    fun openApprovalSheet(approvalId: String?) = _uiState.update { it.copy(activeApprovalSheetId = approvalId) }

    fun createTestApprovalAsync(onReady: (ApprovalRequest) -> Unit) {
        val current = _uiState.value
        if (current.connectionConfig.useMockGateway) {
            onReady(createLocalTestApproval())
            return
        }
        viewModelScope.launch {
            val remote = liveClient.createRemoteTestApproval(
                config = current.connectionConfig,
                agentId = current.selectedAgentId,
                workspaceId = current.selectedWorkspaceId
            )
            val req = remote.getOrElse { createLocalTestApproval() }
            notifiedApprovalIds.add(req.id)
            _uiState.update { s ->
                val exists = s.approvals.any { it.id == req.id }
                s.copy(approvals = if (exists) s.approvals else listOf(req) + s.approvals)
            }
            syncRunsFromGateway(silent = true)
            onReady(req)
        }
    }

    private fun createLocalTestApproval(): ApprovalRequest {
        val current = _uiState.value
        val req = ApprovalRequest(
            id = "apr_${UUID.randomUUID().toString().take(6)}",
            runId = "run_test",
            agentId = current.selectedAgentId,
            agentName = current.selectedAgent.displayName,
            paneRef = current.selectedWorkspace.paneRef,
            workspacePath = current.selectedWorkspace.path,
            toolName = if (current.selectedAgent.kind == PcAgentKind.OMP) "omp:bash" else "pi:bash",
            title = "PC 端请求执行工作区状态检查",
            commandPreview = "git status -sb && git log -n 2 --oneline",
            riskLevel = RiskLevel.HIGH,
            scopes = listOf("shell:exec", current.selectedWorkspace.paneRef),
            expiresInSec = 180,
            requireBiometric = false
        )
        notifiedApprovalIds.add(req.id)
        _uiState.update { it.copy(approvals = listOf(req) + it.approvals) }
        return req
    }

    fun resolveApproval(
        approvalId: String,
        approve: Boolean,
        scope: String = "once",
        biometricVerified: Boolean,
        skipRemotePost: Boolean = false
    ) {
        val nextStatus = if (approve) ApprovalStatus.APPROVED else ApprovalStatus.DENIED
        val targetRunId = _uiState.value.approvals.firstOrNull { it.id == approvalId }?.runId
        ApprovalNotificationManager.cancelInApp(approvalId)
        _uiState.update { s ->
            val updatedRuns = if (targetRunId != null) {
                s.backgroundRuns.map { run ->
                    if (run.id == targetRunId) {
                        if (approve) {
                            run.copy(
                                status = "running",
                                progress = 0.85f,
                                logTail = "▶ 已批准放行，正在 PC 端执行命令..."
                            )
                        } else {
                            run.copy(
                                status = "blocked",
                                logTail = "✕ 已由手机端拒绝拦截，PC 现场已安全保留"
                            )
                        }
                    } else run
                }
            } else s.backgroundRuns
            s.copy(
                approvals = s.approvals.map { if (it.id == approvalId) it.copy(status = nextStatus) else it },
                backgroundRuns = updatedRuns,
                activeApprovalSheetId = if (s.activeApprovalSheetId == approvalId) null else s.activeApprovalSheetId,
                bannerToast = if (approve) "已批准执行（PC 端继续运行）" else "已拒绝拦截该 PC 操作"
            )
        }
        if (!skipRemotePost) {
            viewModelScope.launch {
                val res = activeClient().submitApprovalDecision(
                    config = _uiState.value.connectionConfig,
                    approvalId = approvalId,
                    payload = ApprovalDecisionPayload(
                        decision = if (approve) "approve" else "deny",
                        scope = scope,
                        biometricVerified = biometricVerified,
                        deviceId = "${Build.MANUFACTURER}-${Build.MODEL}",
                        decidedAtEpochMs = System.currentTimeMillis()
                    )
                )
                if (res.isFailure) {
                    val prevStatus = ApprovalStatus.PENDING
                    _uiState.update { s ->
                        s.copy(
                            approvals = s.approvals.map { if (it.id == approvalId) it.copy(status = prevStatus) else it },
                            backgroundRuns = s.backgroundRuns.map { run ->
                                if (run.id == targetRunId) run.copy(status = "waiting_approval", logTail = "等待重新审批...") else run
                            },
                            bannerToast = "审批提交失败：${res.exceptionOrNull()?.message ?: "网络异常"}"
                        )
                    }
                } else {
                    delay(700)
                    syncRunsFromGateway(silent = true)
                }
            }
        }
    }

    fun cancelBackgroundRun(runId: String) {
        _uiState.update { s ->
            s.copy(
                backgroundRuns = s.backgroundRuns.map { run ->
                    if (run.id == runId) run.copy(status = "blocked", logTail = "✕ 已由手机端发送 SIGINT 终止该 PC 后台任务")
                    else run
                },
                bannerToast = "已向 PC 节点发送终止指令 (SIGINT)"
            )
        }
        viewModelScope.launch {
            activeClient().cancelRun(_uiState.value.connectionConfig, runId)
            delay(400)
            syncRunsFromGateway(silent = true)
        }
    }

    fun checkForUpdates(silent: Boolean = false) {
        _uiState.update {
            it.copy(
                updateChecking = true,
                updateStatusText = "正在连接 GitHub Releases 检查新版本..."
            )
        }
        viewModelScope.launch {
            val res = AppUpdateManager.fetchLatestRelease()
            res.onSuccess { rel ->
                if (rel == null) {
                    _uiState.update {
                        it.copy(
                            updateChecking = false,
                            availableRelease = null,
                            updateStatusText = "当前已是最新版本 v${AppUpdateManager.currentVersion}",
                            bannerToast = if (!silent) "当前已是最新版本 v${AppUpdateManager.currentVersion}" else it.bannerToast
                        )
                    }
                } else if (AppUpdateManager.isNewerVersion(rel.version)) {
                    _uiState.update {
                        it.copy(
                            updateChecking = false,
                            availableRelease = rel,
                            updateStatusText = "发现新版本 ${rel.tag}（发布于 ${rel.publishedAt.ifBlank { "最近" }}）",
                            bannerToast = if (!silent) "发现新版本 ${rel.tag}" else it.bannerToast
                        )
                    }
                } else {
                    _uiState.update {
                        it.copy(
                            updateChecking = false,
                            availableRelease = null,
                            updateStatusText = "当前已是最新版本 v${AppUpdateManager.currentVersion}（远端 ${rel.tag}）",
                            bannerToast = if (!silent) "当前已是最新版本 (${rel.tag})" else it.bannerToast
                        )
                    }
                }
            }.onFailure { err ->
                _uiState.update {
                    it.copy(
                        updateChecking = false,
                        updateStatusText = if (silent) {
                            "当前 v${AppUpdateManager.currentVersion} · 从 GitHub Releases 检查更新"
                        } else {
                            "检查失败：${err.message ?: "网络异常"}"
                        },
                        bannerToast = if (!silent) "检查更新失败：${err.message}" else it.bannerToast
                    )
                }
            }
        }
    }

    fun installLatestUpdate(context: Context) {
        val rel = _uiState.value.availableRelease
        val apkUrl = rel?.apkDownloadUrl
        if (apkUrl.isNullOrBlank()) {
            openReleasesPage(context)
            return
        }
        _uiState.update {
            it.copy(
                updateDownloadProgress = 0.01f,
                updateStatusText = "正在从 GitHub 下载 ${rel.tag} 安装包..."
            )
        }
        viewModelScope.launch {
            val res = AppUpdateManager.downloadAndInstallApk(context, apkUrl) { p ->
                _uiState.update {
                    it.copy(
                        updateDownloadProgress = p,
                        updateStatusText = "正在下载 ${rel.tag} (${(p * 100).toInt()}%)..."
                    )
                }
            }
            res.onSuccess {
                _uiState.update {
                    it.copy(
                        updateDownloadProgress = null,
                        updateStatusText = "安装包已就绪，请在系统弹窗确认升级",
                        bannerToast = "已下载新版 APK，正在拉起安装"
                    )
                }
            }.onFailure { err ->
                _uiState.update {
                    it.copy(
                        updateDownloadProgress = null,
                        updateStatusText = "自动下载失败：${err.message}",
                        bannerToast = "下载失败，请手动打开 Releases 页面"
                    )
                }
            }
        }
    }

    fun openReleasesPage(context: Context) {
        val url = _uiState.value.availableRelease?.htmlUrl ?: AppUpdateManager.RELEASES_PAGE_URL
        runCatching {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        }
    }

    // Voice & Vision
    fun setVoiceStage(stage: VoiceStage) = _uiState.update { it.copy(voiceStage = stage) }
    fun toggleVoiceVision() = _uiState.update { it.copy(voiceVisionEnabled = !it.voiceVisionEnabled) }

    fun transcribeAndSendVoiceAudio(audioBytes: ByteArray, onSpeakReply: (String) -> Unit) {
        val current = _uiState.value
        _uiState.update { it.copy(voiceStage = VoiceStage.THINKING) }
        viewModelScope.launch {
            val sttResult = activeClient().transcribeVoiceAudio(current.connectionConfig, audioBytes, "m4a")
            sttResult.onSuccess { text ->
                val clean = text.trim()
                if (clean.isEmpty()) {
                    _uiState.update {
                        it.copy(
                            voiceStage = VoiceStage.MUTED,
                            bannerToast = "未识别到清晰人声，点麦克风重新说"
                        )
                    }
                } else {
                    sendVoicePrompt(clean, onSpeakReply)
                }
            }.onFailure { err ->
                _uiState.update {
                    it.copy(
                        voiceStage = VoiceStage.MUTED,
                        bannerToast = err.message ?: "语音转写失败，请检查 PC 网关连接"
                    )
                }
            }
        }
    }

    fun sendVoicePrompt(utterance: String, onSpeakReply: (String) -> Unit) {
        val text = utterance.trim()
        if (text.isEmpty()) return
        val current = _uiState.value
        _uiState.update {
            it.copy(
                voiceStage = VoiceStage.THINKING,
                voiceTranscript = (it.voiceTranscript + (true to text)).takeLast(12)
            )
        }

        val req = SendMessageRequest(
            agentId = current.selectedAgentId,
            computerId = current.selectedComputerId,
            workspaceId = current.selectedWorkspaceId,
            paneRef = current.selectedWorkspace.paneRef,
            prompt = "（语音模式，请用不超过 120 字的简洁口语回复）$text",
            options = RunOptions(
                thinkingEnabled = false,
                deepSearchEnabled = false,
                approvalPolicy = if (current.requireBiometricForHighRisk) "ask_write_and_shell" else "auto",
                style = OutputStyle(current.directnessX, 0.35f)
            )
        )

        voiceStreamJob?.cancel()
        voiceStreamJob = viewModelScope.launch {
            val replyBuilder = StringBuilder()
            activeClient().streamMessage(current.connectionConfig, "voice-session", req).collect { ev ->
                when (ev) {
                    is GatewayEvent.ContentDelta -> replyBuilder.append(ev.delta)
                    is GatewayEvent.Error -> {
                        if (replyBuilder.isEmpty()) replyBuilder.append("连接 PC 网关失败：${ev.message}")
                    }
                    else -> Unit
                }
            }
            val finalReply = replyBuilder.toString().trim()
                .ifEmpty { "已将指令转发给 ${current.selectedAgent.displayName}。" }
            _uiState.update {
                it.copy(
                    voiceStage = VoiceStage.SPEAKING,
                    voiceTranscript = (it.voiceTranscript + (false to finalReply)).takeLast(12)
                )
            }
            onSpeakReply(finalReply)
        }
    }

    private fun updateAssistant(id: String, transform: (ChatMessage) -> ChatMessage) {
        _uiState.update { s -> s.copy(messages = s.messages.map { if (it.id == id) transform(it) else it }) }
    }

    private fun currentClock(): String = SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date())
}

private fun initialMessages(): List<ChatMessage> = listOf(
    ChatMessage(
        id = "m-init-1",
        isUser = true,
        timestamp = "02:02",
        content = "连上我电脑上的 omp，随时准备调度本地仓库任务。"
    ),
    ChatMessage(
        id = "m-init-2",
        isUser = false,
        timestamp = "02:02",
        agentName = "oh-my-pi (omp)",
        agentKind = PcAgentKind.OMP,
        paneRef = "herdr:p_84a1",
        thinkingSeconds = 1.2f,
        thinkingTrace = listOf(
            "已配置真实 PC 网关直连模式（Wi-Fi LAN + USB adb reverse 自动切换）。",
            "支持调度本机 omp / Claude Code / Codex CLI / pi。"
        ),
        toolCalls = listOf(
            ToolCallTrace("tc-1", "gateway:ready", "PC Agent Gateway 协议已就绪", "success", 28)
        ),
        content = "已准备好直连你的 Mac mini PC 智能体。直接输入任意问题即可流式调用本机 **oh-my-pi (`omp`)**、**Claude Code** 或 **Codex CLI**；输入 `/run <命令>` 或 `/approve-test` 可实测手机与锁屏一键审批。"
    )
)

private fun initialApprovals(): List<ApprovalRequest> = emptyList()

private fun initialBackgroundRuns(): List<PcBackgroundRun> = emptyList()

private fun initialSessions(): List<ChatSessionSummary> = listOf(
    ChatSessionSummary(
        id = "s1",
        title = "Android 控制端直连 Mac mini · omp",
        agentKind = PcAgentKind.OMP,
        workspaceName = "chrome-extension",
        paneRef = "herdr:p_84a1",
        updatedAt = "刚刚",
        pinned = true,
        workspaceId = "ws-1",
        lastMessagePreview = "直接发送指令即可流式调度本机 omp / Claude / Codex"
    ),
    ChatSessionSummary(
        id = "s2",
        title = "Claude Code 仓库代码审查",
        agentKind = PcAgentKind.CLAUDE,
        workspaceName = "chrome-extension",
        paneRef = "herdr:p_84a1",
        updatedAt = "今天",
        pinned = false,
        workspaceId = "ws-1",
        lastMessagePreview = "随时切换到 Claude Code 执行工程分析与重构"
    ),
    ChatSessionSummary(
        id = "s3",
        title = "Codex CLI 沙箱补丁与测试",
        agentKind = PcAgentKind.CODEX,
        workspaceName = "codex",
        paneRef = "herdr:p_91c4",
        updatedAt = "今天",
        pinned = false,
        workspaceId = "ws-2",
        lastMessagePreview = "在 codex 工作区运行 Codex CLI 沙箱分析"
    )
)

private fun initialSessionMessages(): Map<String, List<ChatMessage>> = mapOf(
    "s1" to initialMessages(),
    "s2" to emptyList(),
    "s3" to emptyList()
)

private fun initialPulseStories(): List<PulseStory> = listOf(
    PulseStory(
        id = "p1",
        category = "AI & 科技",
        heat = "实时同步中",
        delta = "LIVE",
        credibility = "HN 实时源",
        title = "点击右上角「刷新」即可从 PC 网关拉取最新全球科技与 AI 实时热脉",
        bullets = listOf(
            "连接 Mac 端 PC Gateway 后自动实时拉取 Hacker News Top Stories",
            "支持一键将任意热点交由本机 omp / Claude / Codex 深度拆解"
        ),
        timeline = listOf(
            "实时" to "通过 PC 网关 /v1/pulse 实时聚合全球工程与科技讨论"
        ),
        posPct = 62,
        neuPct = 24,
        negPct = 14,
        sparkPoints = listOf(0.82f, 0.70f, 0.58f, 0.45f, 0.36f, 0.24f, 0.16f),
        prompt = "帮我总结今天 AI 与开源工程领域的重点技术动态"
    )
)

private fun initialArtworks(): List<AuroraArtwork> = listOf(
    AuroraArtwork("a1", "Obsidian Console", "电影摄影", "1:1", 4819204L, 6.5f, 28, "黑曜石工业质感星际控制台，冷青全息光轨切过暗色钛金属表面", "obsidian"),
    AuroraArtwork("a2", "Shibuya Rain Signal", "胶片暗调", "9:16", 9102341L, 7.0f, 32, "雨夜涩谷玻璃幕墙倒影，霓虹琥珀色微光与极简行人剪影", "rain"),
    AuroraArtwork("a3", "Helios Monolith", "瑞士海报", "4:3", 3328190L, 5.5f, 24, "极简建筑光影切片，黑白高反差混凝土斜光与几何星轨排版", "monolith"),
    AuroraArtwork("a4", "Orbital Glass OS", "UI 概念", "16:9", 7741290L, 6.0f, 28, "悬浮磨砂玻璃空间界面，微弱青紫折射边缘与精密切割暗黑卡片", "glass")
)

private fun initialMemories(): List<MemoryItem> = listOf(
    MemoryItem("mem1", "回答默认简体中文，代码标识符与类型名保持英文", "默认"),
    MemoryItem("mem2", "PC 端默认优先调度 oh-my-pi (omp)、Claude Code 与 Codex CLI", "默认"),
    MemoryItem("mem3", "涉及删文件或外部推送需先通过手机端一键审批确认", "默认")
)

private fun initialQuotas(): List<QuotaMetric> = listOf(
    QuotaMetric("PC Agent 调用", "0", "120/天", 4, "cyan"),
    QuotaMetric("DeepSearch 热脉", "0", "80/天", 8, "violet"),
    QuotaMetric("Aurora 生图", "0", "100/天", 6, "emerald"),
    QuotaMetric("Shell 审批放行", "0", "60/天", 5, "ember")
)
