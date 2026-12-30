package com.grokbot.android.data.protocol

import androidx.compose.runtime.Immutable
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
enum class PcAgentKind {
    OMP,
    PI,
    CLAUDE,
    CODEX,
    CUSTOM
}

@Serializable
enum class PcTransportMode(val label: String) {
    HERDR("Herdr 桥接"),
    PLUGIN_WS("pi/omp 插件直连")
}

@Serializable
enum class RiskLevel {
    LOW,
    MEDIUM,
    HIGH
}

@Serializable
enum class ApprovalStatus {
    PENDING,
    APPROVED,
    DENIED,
    EXPIRED
}

@Immutable
@Serializable
data class PcComputerNode(
    val id: String,
    val name: String,
    val os: String,
    val online: Boolean = true,
    val latencyMs: Int = 12
)

@Immutable
@Serializable
data class PcAgentDescriptor(
    val id: String,
    val kind: PcAgentKind,
    val displayName: String,
    val model: String,
    val cliVersion: String,
    val runtime: String = "herdr-pane",
    val online: Boolean = true,
    val capabilities: List<String> = emptyList()
)

@Immutable
@Serializable
data class PcWorkspace(
    val id: String,
    val computerId: String = "mac-local",
    val name: String,
    val path: String,
    val gitBranch: String = "main",
    val paneRef: String = "herdr:p_84a1",
    val isCustom: Boolean = false,
    val gitDirty: Boolean = false
)

@Serializable
data class WorkspaceAddRequest(
    val path: String,
    val name: String? = null,
    val createIfMissing: Boolean = false,
    val initGit: Boolean = false
)

@Serializable
data class WorkspaceMutationResponse(
    val ok: Boolean = true,
    val created: Boolean = false,
    val workspace: PcWorkspace? = null,
    val workspaces: List<PcWorkspace>? = null
)

@Serializable
data class GatewayErrorEnvelope(
    val error: String? = null
)

@Immutable
@Serializable
data class GatewayHealthResponse(
    val status: String,
    val transportMode: PcTransportMode = PcTransportMode.HERDR,
    val hostname: String,
    val os: String,
    val gatewayVersion: String,
    val lanIp: String? = null,
    val computers: List<PcComputerNode> = emptyList(),
    val agents: List<PcAgentDescriptor> = emptyList(),
    val workspaces: List<PcWorkspace> = emptyList()
)

@Immutable
@Serializable
data class ConnectionConfig(
    val baseUrl: String = "http://192.168.13.76:8787",
    val pairingToken: String = "herdr_lan_token_k7",
    val transportMode: PcTransportMode = PcTransportMode.HERDR,
    val useMockGateway: Boolean = false
)

@Immutable
@Serializable
data class SendMessageRequest(
    val agentId: String,
    val computerId: String,
    val workspaceId: String,
    val paneRef: String,
    val prompt: String,
    val attachments: List<String> = emptyList(),
    val options: RunOptions = RunOptions()
)

@Immutable
@Serializable
data class RunOptions(
    val thinkingEnabled: Boolean = true,
    val deepSearchEnabled: Boolean = false,
    val approvalPolicy: String = "ask_write_and_shell",
    val style: OutputStyle = OutputStyle()
)

@Immutable
@Serializable
data class OutputStyle(
    val directness: Float = 0.68f,
    val depth: Float = 0.75f
)

@Immutable
@Serializable
data class ApprovalRequest(
    val id: String,
    val runId: String,
    val agentId: String,
    val agentName: String,
    val paneRef: String = "herdr:p_84a1",
    val workspacePath: String,
    val toolName: String,
    val title: String,
    val commandPreview: String,
    val riskLevel: RiskLevel = RiskLevel.HIGH,
    val scopes: List<String> = emptyList(),
    val expiresInSec: Int = 180,
    val requireBiometric: Boolean = false,
    val status: ApprovalStatus = ApprovalStatus.PENDING
)

@Immutable
@Serializable
data class PcBackgroundRun(
    val id: String,
    val title: String,
    val agentName: String,
    val agentKind: PcAgentKind,
    val computerName: String,
    val workspaceName: String,
    val paneRef: String,
    val command: String,
    val status: String, // "running" | "waiting_approval" | "completed" | "blocked"
    val progress: Float,
    val elapsedLabel: String,
    val logTail: String
)

@Immutable
@Serializable
data class ApprovalDecisionPayload(
    val decision: String, // "approve" | "deny"
    val scope: String = "once", // "once" | "session"
    val biometricVerified: Boolean,
    val deviceId: String,
    val decidedAtEpochMs: Long
)

@Immutable
@Serializable
data class ToolCallTrace(
    val id: String,
    val toolName: String,
    val summary: String,
    val status: String, // "running" | "success" | "blocked" | "denied"
    val durationMs: Int = 0
)

@Immutable
@Serializable
data class CodeArtifact(
    val filename: String,
    val language: String,
    val code: String
)

@Immutable
@Serializable
data class CitationCard(
    val id: String,
    val handle: String,
    val authorName: String,
    val initials: String,
    val timeAgo: String,
    val sentimentTag: String,
    val likes: String,
    val reposts: String,
    val text: String
)

@Immutable
@Serializable
data class ChatMessage(
    val id: String,
    val isUser: Boolean,
    val timestamp: String,
    val agentName: String = "",
    val agentKind: PcAgentKind = PcAgentKind.OMP,
    val paneRef: String = "",
    val content: String = "",
    val thinkingTrace: List<String> = emptyList(),
    val thinkingSeconds: Float = 0f,
    val toolCalls: List<ToolCallTrace> = emptyList(),
    val citations: List<CitationCard> = emptyList(),
    val codeArtifact: CodeArtifact? = null,
    val pendingApprovalId: String? = null,
    val isStreaming: Boolean = false
)

@Immutable
@Serializable
data class ChatSessionSummary(
    val id: String,
    val title: String,
    val agentKind: PcAgentKind,
    val workspaceName: String,
    val paneRef: String,
    val updatedAt: String,
    val pinned: Boolean = false,
    val workspaceId: String = "ws-1",
    val lastMessagePreview: String = "",
    val pendingApprovals: Int = 0
)

@Immutable
data class PulseStory(
    val id: String,
    val category: String,
    val heat: String,
    val delta: String,
    val credibility: String,
    val title: String,
    val bullets: List<String>,
    val timeline: List<Pair<String, String>>,
    val posPct: Int,
    val neuPct: Int,
    val negPct: Int,
    val sparkPoints: List<Float>,
    val prompt: String
)

@Serializable
data class WirePulseStory(
    val id: String,
    val category: String,
    val heat: String,
    val delta: String,
    val credibility: String,
    val title: String,
    val bullets: List<String> = emptyList(),
    val timeline: List<List<String>> = emptyList(),
    val posPct: Int = 50,
    val neuPct: Int = 30,
    val negPct: Int = 20,
    val sparkPoints: List<Float> = listOf(0.8f, 0.6f, 0.4f, 0.25f),
    val prompt: String = ""
) {
    fun toDomain(): PulseStory = PulseStory(
        id = id,
        category = category,
        heat = heat,
        delta = delta,
        credibility = credibility,
        title = title,
        bullets = bullets,
        timeline = timeline.mapNotNull { row ->
            if (row.size >= 2) row[0] to row[1] else null
        },
        posPct = posPct,
        neuPct = neuPct,
        negPct = negPct,
        sparkPoints = sparkPoints,
        prompt = prompt
    )
}

@Serializable
data class PulseFeedResponse(
    val stories: List<WirePulseStory> = emptyList(),
    val syncedAt: String = ""
)

@Serializable
data class RunsSyncResponse(
    val runs: List<PcBackgroundRun> = emptyList(),
    val approvals: List<ApprovalRequest> = emptyList(),
    val quotas: List<QuotaMetric> = emptyList()
)

@Serializable
data class AuroraEnhanceRequest(
    val prompt: String,
    val style: String
)

@Serializable
data class AuroraEnhanceResponse(
    val prompt: String
)

@Serializable
data class AuroraGenerateRequest(
    val prompt: String,
    val style: String,
    val ratio: String,
    val quality: String
)

@Serializable
data class VoiceTranscribeResponse(
    val text: String = "",
    val language: String = "zh-CN",
    val provider: String = ""
)

@Serializable
data class CreateTestApprovalRequest(
    val agentId: String,
    val workspaceId: String
)

@Immutable
@Serializable
data class AuroraArtwork(
    val id: String,
    val title: String,
    val style: String,
    val ratio: String,
    val seed: Long,
    val cfg: Float,
    val steps: Int,
    val prompt: String,
    val kind: String // "obsidian" | "rain" | "monolith" | "glass"
)

@Immutable
@Serializable
data class MemoryItem(
    val id: String,
    val text: String,
    val updatedAt: String
)

@Immutable
@Serializable
data class QuotaMetric(
    val label: String,
    val usedLabel: String,
    val totalLabel: String,
    val percent: Int,
    val accentKey: String // "cyan" | "violet" | "emerald" | "ember"
)

sealed interface GatewayEvent {
    data class RunStarted(val runId: String, val agentId: String) : GatewayEvent
    data class ThinkingStep(val step: String) : GatewayEvent
    data class ToolTrace(val trace: ToolCallTrace) : GatewayEvent
    data class ApprovalNeeded(val request: ApprovalRequest) : GatewayEvent
    data class ContentDelta(val delta: String) : GatewayEvent
    data class CodeReady(val artifact: CodeArtifact) : GatewayEvent
    data class RunCompleted(val elapsedSec: Float) : GatewayEvent
    data class Error(val message: String, val retryable: Boolean = true) : GatewayEvent
}

@Serializable
data class WireGatewayFrame(
    val type: String,
    @SerialName("runId") val runId: String? = null,
    val agentId: String? = null,
    val delta: String? = null,
    val step: String? = null,
    val toolCall: ToolCallTrace? = null,
    val approval: ApprovalRequest? = null,
    val artifact: CodeArtifact? = null,
    val message: String? = null,
    val elapsedSec: Float? = null
)
