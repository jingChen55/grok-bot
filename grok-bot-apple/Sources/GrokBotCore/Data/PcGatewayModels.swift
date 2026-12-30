import Foundation

public enum PcAgentKind: String, Codable, CaseIterable, Sendable {
    case OMP
    case PI
    case CLAUDE
    case CODEX
    case CUSTOM

    public var shortTag: String {
        switch self {
        case .OMP: return "omp"
        case .PI: return "pi"
        case .CLAUDE: return "Claude"
        case .CODEX: return "Codex"
        case .CUSTOM: return "Custom"
        }
    }

    public var monogram: String {
        switch self {
        case .OMP: return "omp"
        case .PI: return "pi"
        case .CLAUDE: return "CL"
        case .CODEX: return "CX"
        case .CUSTOM: return "AI"
        }
    }
}

public enum PcTransportMode: String, Codable, CaseIterable, Sendable {
    case HERDR
    case PLUGIN_WS

    public var label: String {
        switch self {
        case .HERDR: return "Herdr 桥接"
        case .PLUGIN_WS: return "pi/omp 插件直连"
        }
    }
}

public enum RiskLevel: String, Codable, Sendable {
    case LOW
    case MEDIUM
    case HIGH
}

public enum ApprovalStatus: String, Codable, Sendable {
    case PENDING
    case APPROVED
    case DENIED
    case EXPIRED
}

public struct PcComputerNode: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var os: String
    public var online: Bool
    public var latencyMs: Int

    public init(id: String, name: String, os: String, online: Bool = true, latencyMs: Int = 12) {
        self.id = id
        self.name = name
        self.os = os
        self.online = online
        self.latencyMs = latencyMs
    }
}

public struct PcAgentDescriptor: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var kind: PcAgentKind
    public var displayName: String
    public var model: String
    public var cliVersion: String
    public var runtime: String
    public var online: Bool
    public var capabilities: [String]

    public init(
        id: String,
        kind: PcAgentKind,
        displayName: String,
        model: String,
        cliVersion: String,
        runtime: String = "herdr-pane",
        online: Bool = true,
        capabilities: [String] = []
    ) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.model = model
        self.cliVersion = cliVersion
        self.runtime = runtime
        self.online = online
        self.capabilities = capabilities
    }
}

public struct PcWorkspace: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var computerId: String
    public var name: String
    public var path: String
    public var gitBranch: String
    public var paneRef: String
    public var isCustom: Bool?

    public init(
        id: String,
        computerId: String = "mac-local",
        name: String,
        path: String,
        gitBranch: String = "main",
        paneRef: String = "herdr:p_84a1",
        isCustom: Bool? = nil
    ) {
        self.id = id
        self.computerId = computerId
        self.name = name
        self.path = path
        self.gitBranch = gitBranch
        self.paneRef = paneRef
        self.isCustom = isCustom
    }
}

public struct PcWorkspaceListResponse: Codable, Sendable {
    public var codeRoot: String?
    public var workspaces: [PcWorkspace]
}

public struct PcWorkspaceMutationResponse: Codable, Sendable {
    public var ok: Bool?
    public var workspace: PcWorkspace?
    public var workspaces: [PcWorkspace]?
}

public struct GatewayHealthResponse: Codable, Sendable {
    public var status: String
    public var transportMode: PcTransportMode?
    public var hostname: String
    public var os: String
    public var gatewayVersion: String
    public var lanIp: String?
    public var port: Int?
    public var computers: [PcComputerNode]?
    public var agents: [PcAgentDescriptor]?
    public var workspaces: [PcWorkspace]?
}

public struct ConnectionConfig: Codable, Equatable, Sendable {
    public var baseUrl: String
    public var pairingToken: String
    public var transportMode: PcTransportMode
    public var useMockGateway: Bool

    public init(
        baseUrl: String = "http://192.168.13.76:8787",
        pairingToken: String = "herdr_lan_token_k7",
        transportMode: PcTransportMode = .HERDR,
        useMockGateway: Bool = false
    ) {
        self.baseUrl = baseUrl
        self.pairingToken = pairingToken
        self.transportMode = transportMode
        self.useMockGateway = useMockGateway
    }
}

public struct OutputStyle: Codable, Equatable, Sendable {
    public var directness: Double
    public var depth: Double

    public init(directness: Double = 0.68, depth: Double = 0.76) {
        self.directness = directness
        self.depth = depth
    }
}

public struct RunOptions: Codable, Sendable {
    public var thinkingEnabled: Bool
    public var deepSearchEnabled: Bool
    public var approvalPolicy: String
    public var style: OutputStyle

    public init(
        thinkingEnabled: Bool = true,
        deepSearchEnabled: Bool = false,
        approvalPolicy: String = "ask_write_and_shell",
        style: OutputStyle = OutputStyle()
    ) {
        self.thinkingEnabled = thinkingEnabled
        self.deepSearchEnabled = deepSearchEnabled
        self.approvalPolicy = approvalPolicy
        self.style = style
    }
}

public struct SendMessageRequest: Codable, Sendable {
    public var agentId: String
    public var computerId: String
    public var workspaceId: String
    public var paneRef: String
    public var prompt: String
    public var attachments: [String]
    public var options: RunOptions

    public init(
        agentId: String,
        computerId: String,
        workspaceId: String,
        paneRef: String,
        prompt: String,
        attachments: [String] = [],
        options: RunOptions = RunOptions()
    ) {
        self.agentId = agentId
        self.computerId = computerId
        self.workspaceId = workspaceId
        self.paneRef = paneRef
        self.prompt = prompt
        self.attachments = attachments
        self.options = options
    }
}

public struct ApprovalRequest: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var runId: String
    public var agentId: String
    public var agentName: String
    public var paneRef: String
    public var workspacePath: String
    public var toolName: String
    public var title: String
    public var commandPreview: String
    public var riskLevel: RiskLevel
    public var scopes: [String]
    public var expiresInSec: Int
    public var requireBiometric: Bool
    public var status: ApprovalStatus

    public init(
        id: String,
        runId: String,
        agentId: String,
        agentName: String,
        paneRef: String = "herdr:p_84a1",
        workspacePath: String,
        toolName: String,
        title: String,
        commandPreview: String,
        riskLevel: RiskLevel = .HIGH,
        scopes: [String] = [],
        expiresInSec: Int = 180,
        requireBiometric: Bool = false,
        status: ApprovalStatus = .PENDING
    ) {
        self.id = id
        self.runId = runId
        self.agentId = agentId
        self.agentName = agentName
        self.paneRef = paneRef
        self.workspacePath = workspacePath
        self.toolName = toolName
        self.title = title
        self.commandPreview = commandPreview
        self.riskLevel = riskLevel
        self.scopes = scopes
        self.expiresInSec = expiresInSec
        self.requireBiometric = requireBiometric
        self.status = status
    }
}

public struct PcBackgroundRun: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var agentName: String
    public var agentKind: PcAgentKind
    public var computerName: String
    public var workspaceName: String
    public var paneRef: String
    public var command: String
    public var status: String
    public var progress: Double
    public var elapsedLabel: String
    public var logTail: String
}

public struct ApprovalDecisionPayload: Codable, Sendable {
    public var decision: String
    public var scope: String
    public var biometricVerified: Bool
    public var deviceId: String
    public var decidedAtEpochMs: Int64

    public init(
        decision: String,
        scope: String = "once",
        biometricVerified: Bool = false,
        deviceId: String,
        decidedAtEpochMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.decision = decision
        self.scope = scope
        self.biometricVerified = biometricVerified
        self.deviceId = deviceId
        self.decidedAtEpochMs = decidedAtEpochMs
    }
}

public struct ToolCallTrace: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var toolName: String
    public var summary: String
    public var status: String
    public var durationMs: Int

    public init(id: String, toolName: String, summary: String, status: String, durationMs: Int = 0) {
        self.id = id
        self.toolName = toolName
        self.summary = summary
        self.status = status
        self.durationMs = durationMs
    }
}

public struct CodeArtifact: Identifiable, Codable, Equatable, Sendable {
    public var id: String { "\(filename)_\(code.hashValue)" }
    public var filename: String
    public var language: String
    public var code: String

    public init(filename: String, language: String, code: String) {
        self.filename = filename
        self.language = language
        self.code = code
    }
}

public struct CitationCard: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var handle: String
    public var authorName: String
    public var initials: String
    public var timeAgo: String
    public var sentimentTag: String
    public var likes: String
    public var reposts: String
    public var text: String
}

public struct ChatMessage: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var isUser: Bool
    public var timestamp: String
    public var agentName: String
    public var agentKind: PcAgentKind
    public var paneRef: String
    public var content: String
    public var thinkingTrace: [String]
    public var thinkingSeconds: Double
    public var toolCalls: [ToolCallTrace]
    public var citations: [CitationCard]
    public var codeArtifact: CodeArtifact?
    public var pendingApprovalId: String?
    public var isStreaming: Bool

    public init(
        id: String,
        isUser: Bool,
        timestamp: String,
        agentName: String = "",
        agentKind: PcAgentKind = .OMP,
        paneRef: String = "",
        content: String = "",
        thinkingTrace: [String] = [],
        thinkingSeconds: Double = 0,
        toolCalls: [ToolCallTrace] = [],
        citations: [CitationCard] = [],
        codeArtifact: CodeArtifact? = nil,
        pendingApprovalId: String? = nil,
        isStreaming: Bool = false
    ) {
        self.id = id
        self.isUser = isUser
        self.timestamp = timestamp
        self.agentName = agentName
        self.agentKind = agentKind
        self.paneRef = paneRef
        self.content = content
        self.thinkingTrace = thinkingTrace
        self.thinkingSeconds = thinkingSeconds
        self.toolCalls = toolCalls
        self.citations = citations
        self.codeArtifact = codeArtifact
        self.pendingApprovalId = pendingApprovalId
        self.isStreaming = isStreaming
    }
}

public struct ChatSessionSummary: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var agentKind: PcAgentKind
    public var workspaceName: String
    public var paneRef: String
    public var updatedAt: String
    public var pinned: Bool
    public var workspaceId: String
    public var lastMessagePreview: String
    public var pendingApprovals: Int

    public init(
        id: String,
        title: String,
        agentKind: PcAgentKind,
        workspaceName: String,
        paneRef: String,
        updatedAt: String,
        pinned: Bool = false,
        workspaceId: String = "ws-1",
        lastMessagePreview: String = "",
        pendingApprovals: Int = 0
    ) {
        self.id = id
        self.title = title
        self.agentKind = agentKind
        self.workspaceName = workspaceName
        self.paneRef = paneRef
        self.updatedAt = updatedAt
        self.pinned = pinned
        self.workspaceId = workspaceId
        self.lastMessagePreview = lastMessagePreview
        self.pendingApprovals = pendingApprovals
    }
}

public struct PulseStory: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var category: String
    public var heat: String
    public var delta: String
    public var credibility: String
    public var title: String
    public var bullets: [String]
    public var timeline: [[String]]
    public var posPct: Int
    public var neuPct: Int
    public var negPct: Int
    public var sparkPoints: [Double]
    public var prompt: String
}

public struct PulseFeedResponse: Codable, Sendable {
    public var stories: [PulseStory]
    public var syncedAt: String?
}

public struct RunsSyncResponse: Codable, Sendable {
    public var runs: [PcBackgroundRun]
    public var approvals: [ApprovalRequest]
    public var quotas: [QuotaMetric]
}

public struct AuroraArtwork: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var style: String
    public var ratio: String
    public var seed: Int64
    public var cfg: Double
    public var steps: Int
    public var prompt: String
    public var kind: String
}

public struct MemoryItem: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var text: String
    public var updatedAt: String
}

public struct QuotaMetric: Identifiable, Codable, Equatable, Sendable {
    public var id: String { label }
    public var label: String
    public var usedLabel: String
    public var totalLabel: String
    public var percent: Int
    public var accentKey: String
}

public struct VoiceTranscribeResponse: Codable, Sendable {
    public var text: String
    public var language: String?
    public var provider: String?
}

public struct AuroraEnhanceResponse: Codable, Sendable {
    public var prompt: String
}

public struct WireGatewayFrame: Codable, Sendable {
    public var type: String
    public var runId: String?
    public var agentId: String?
    public var delta: String?
    public var step: String?
    public var toolCall: ToolCallTrace?
    public var approval: ApprovalRequest?
    public var artifact: CodeArtifact?
    public var message: String?
    public var elapsedSec: Double?
}

public enum GatewayEvent: Sendable {
    case runStarted(runId: String, agentId: String)
    case thinkingStep(String)
    case toolTrace(ToolCallTrace)
    case approvalNeeded(ApprovalRequest)
    case contentDelta(String)
    case codeReady(CodeArtifact)
    case runCompleted(elapsedSec: Double)
    case error(String)
}
