import Foundation

public struct PersistedAppState: Codable, Sendable {
    public var themeModeRaw: String
    public var connectionConfig: ConnectionConfig
    public var selectedComputerId: String
    public var selectedAgentId: String
    public var selectedWorkspaceId: String
    public var thinkingEnabled: Bool
    public var deepSearchEnabled: Bool
    public var requireApprovalForHighRisk: Bool
    public var autoApproveReadOnly: Bool
    public var memoryEnabled: Bool
    public var directnessX: Double
    public var depthY: Double
    public var activeSessionId: String
    public var sessions: [ChatSessionSummary]
    public var sessionMessages: [String: [ChatMessage]]
    public var memories: [MemoryItem]
    public var auroraArtworks: [AuroraArtwork]
    public var pinnedWorkspaceIds: [String]
    public var recentWorkspaceIds: [String]

    public init(
        themeModeRaw: String = "OLED",
        connectionConfig: ConnectionConfig = ConnectionConfig(),
        selectedComputerId: String = "mac-local",
        selectedAgentId: String = "omp-main",
        selectedWorkspaceId: String = "ws-1",
        thinkingEnabled: Bool = true,
        deepSearchEnabled: Bool = true,
        requireApprovalForHighRisk: Bool = true,
        autoApproveReadOnly: Bool = true,
        memoryEnabled: Bool = true,
        directnessX: Double = 0.68,
        depthY: Double = 0.76,
        activeSessionId: String = "s1",
        sessions: [ChatSessionSummary] = [],
        sessionMessages: [String: [ChatMessage]] = [:],
        memories: [MemoryItem] = [],
        auroraArtworks: [AuroraArtwork] = [],
        pinnedWorkspaceIds: [String] = [],
        recentWorkspaceIds: [String] = []
    ) {
        self.themeModeRaw = themeModeRaw
        self.connectionConfig = connectionConfig
        self.selectedComputerId = selectedComputerId
        self.selectedAgentId = selectedAgentId
        self.selectedWorkspaceId = selectedWorkspaceId
        self.thinkingEnabled = thinkingEnabled
        self.deepSearchEnabled = deepSearchEnabled
        self.requireApprovalForHighRisk = requireApprovalForHighRisk
        self.autoApproveReadOnly = autoApproveReadOnly
        self.memoryEnabled = memoryEnabled
        self.directnessX = directnessX
        self.depthY = depthY
        self.activeSessionId = activeSessionId
        self.sessions = sessions
        self.sessionMessages = sessionMessages
        self.memories = memories
        self.auroraArtworks = auroraArtworks
        self.pinnedWorkspaceIds = pinnedWorkspaceIds
        self.recentWorkspaceIds = recentWorkspaceIds
    }

    private enum CodingKeys: String, CodingKey {
        case themeModeRaw
        case connectionConfig
        case selectedComputerId
        case selectedAgentId
        case selectedWorkspaceId
        case thinkingEnabled
        case deepSearchEnabled
        case requireApprovalForHighRisk
        case autoApproveReadOnly
        case memoryEnabled
        case directnessX
        case depthY
        case activeSessionId
        case sessions
        case sessionMessages
        case memories
        case auroraArtworks
        case pinnedWorkspaceIds
        case recentWorkspaceIds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        themeModeRaw = try container.decodeIfPresent(String.self, forKey: .themeModeRaw) ?? "OLED"
        connectionConfig = try container.decodeIfPresent(ConnectionConfig.self, forKey: .connectionConfig) ?? ConnectionConfig()
        selectedComputerId = try container.decodeIfPresent(String.self, forKey: .selectedComputerId) ?? "mac-local"
        selectedAgentId = try container.decodeIfPresent(String.self, forKey: .selectedAgentId) ?? "omp-main"
        selectedWorkspaceId = try container.decodeIfPresent(String.self, forKey: .selectedWorkspaceId) ?? "ws-1"
        thinkingEnabled = try container.decodeIfPresent(Bool.self, forKey: .thinkingEnabled) ?? true
        deepSearchEnabled = try container.decodeIfPresent(Bool.self, forKey: .deepSearchEnabled) ?? true
        requireApprovalForHighRisk = try container.decodeIfPresent(Bool.self, forKey: .requireApprovalForHighRisk) ?? true
        autoApproveReadOnly = try container.decodeIfPresent(Bool.self, forKey: .autoApproveReadOnly) ?? true
        memoryEnabled = try container.decodeIfPresent(Bool.self, forKey: .memoryEnabled) ?? true
        directnessX = try container.decodeIfPresent(Double.self, forKey: .directnessX) ?? 0.68
        depthY = try container.decodeIfPresent(Double.self, forKey: .depthY) ?? 0.76
        activeSessionId = try container.decodeIfPresent(String.self, forKey: .activeSessionId) ?? "s1"
        sessions = try container.decodeIfPresent([ChatSessionSummary].self, forKey: .sessions) ?? []
        sessionMessages = try container.decodeIfPresent([String: [ChatMessage]].self, forKey: .sessionMessages) ?? [:]
        memories = try container.decodeIfPresent([MemoryItem].self, forKey: .memories) ?? []
        auroraArtworks = try container.decodeIfPresent([AuroraArtwork].self, forKey: .auroraArtworks) ?? []
        pinnedWorkspaceIds = try container.decodeIfPresent([String].self, forKey: .pinnedWorkspaceIds) ?? []
        recentWorkspaceIds = try container.decodeIfPresent([String].self, forKey: .recentWorkspaceIds) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(themeModeRaw, forKey: .themeModeRaw)
        try container.encode(connectionConfig, forKey: .connectionConfig)
        try container.encode(selectedComputerId, forKey: .selectedComputerId)
        try container.encode(selectedAgentId, forKey: .selectedAgentId)
        try container.encode(selectedWorkspaceId, forKey: .selectedWorkspaceId)
        try container.encode(thinkingEnabled, forKey: .thinkingEnabled)
        try container.encode(deepSearchEnabled, forKey: .deepSearchEnabled)
        try container.encode(requireApprovalForHighRisk, forKey: .requireApprovalForHighRisk)
        try container.encode(autoApproveReadOnly, forKey: .autoApproveReadOnly)
        try container.encode(memoryEnabled, forKey: .memoryEnabled)
        try container.encode(directnessX, forKey: .directnessX)
        try container.encode(depthY, forKey: .depthY)
        try container.encode(activeSessionId, forKey: .activeSessionId)
        try container.encode(sessions, forKey: .sessions)
        try container.encode(sessionMessages, forKey: .sessionMessages)
        try container.encode(memories, forKey: .memories)
        try container.encode(auroraArtworks, forKey: .auroraArtworks)
        try container.encode(pinnedWorkspaceIds, forKey: .pinnedWorkspaceIds)
        try container.encode(recentWorkspaceIds, forKey: .recentWorkspaceIds)
    }
}

public final class GrokLocalStorage: @unchecked Sendable {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(customDirectory: URL? = nil) {
        let baseDir: URL
        if let customDirectory {
            baseDir = customDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("GrokBotApple", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.fileURL = baseDir.appendingPathComponent("grok_bot_state_v1.json")
    }

    public func load() -> PersistedAppState? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? decoder.decode(PersistedAppState.self, from: data)
    }

    public func save(_ state: PersistedAppState) {
        guard let data = try? encoder.encode(state) else { return }
        let tmp = fileURL.appendingPathExtension("tmp")
        try? data.write(to: tmp, options: .atomic)
        _ = try? FileManager.default.replaceItemAt(fileURL, withItemAt: tmp)
    }
}
