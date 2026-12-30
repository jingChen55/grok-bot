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
        auroraArtworks: [AuroraArtwork] = []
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
