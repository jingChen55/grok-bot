import Foundation
import SwiftUI

public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case chat
    case pulse
    case approvals
    case aurora
    case settings
    case voice

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .chat: return "对话"
        case .pulse: return "热脉"
        case .approvals: return "任务"
        case .aurora: return "生图"
        case .settings: return "设置"
        case .voice: return "语音"
        }
    }

    public var iconName: String {
        switch self {
        case .chat: return "bubble.left"
        case .pulse: return "waveform.path.ecg"
        case .approvals: return "terminal"
        case .aurora: return "sparkles"
        case .settings: return "slider.horizontal.3"
        case .voice: return "waveform"
        }
    }

    public var activeIconName: String {
        switch self {
        case .chat: return "bubble.left.fill"
        case .pulse: return "waveform.path.ecg"
        case .approvals: return "terminal.fill"
        case .aurora: return "sparkles"
        case .settings: return "slider.horizontal.3"
        case .voice: return "waveform"
        }
    }

    public static let bottomTabs: [AppTab] = [.chat, .pulse, .approvals, .aurora, .settings]
}

public enum SettingsSubpage: String, CaseIterable, Identifiable, Sendable {
    case appearance
    case nodes
    case gateway
    case quotas
    case memory
    case security
    case about

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .appearance: return "配色方案"
        case .nodes: return "PC 节点与智能体矩阵"
        case .gateway: return "PC 网关与接入方式"
        case .quotas: return "能力配额与用量"
        case .memory: return "长期个人记忆"
        case .security: return "安全与审批策略"
        case .about: return "协议与版本信息"
        }
    }

    public var subtitle: String {
        switch self {
        case .appearance: return "共 12 套精选主题 · 实时生效并自动记住"
        case .nodes: return "多电脑节点 · omp / pi / Claude / Codex"
        case .gateway: return "LAN / Tailscale · Herdr / pi·omp 插件直连"
        case .quotas: return "实时环形仪表 · 本机调用统计"
        case .memory: return "公开透明 · 支持单条立即擦除"
        case .security: return "高危命令拦截 · 锁屏一键批准/拒绝"
        case .about: return "Grok Bot Apple · SwiftUI Universal"
        }
    }
}

public enum VoiceStage: String, Sendable {
    case listening = "正在聆听 · 可随时打断"
    case thinking = "正在调度 PC 智能体..."
    case speaking = "语音实时播报中"
    case muted = "麦克风已静音"
}

@MainActor
public final class GrokBotStore: ObservableObject {
    @Published public var activeTab: AppTab = .chat
    @Published public var inChatDetail: Bool = false
    @Published public var settingsSubpage: SettingsSubpage? = nil
    @Published public var selectedProjectFilterId: String? = nil
    @Published public var themeMode: AppThemeMode = .OLED
    @Published public var connectionConfig: ConnectionConfig = ConnectionConfig()
    @Published public var computers: [PcComputerNode] = GrokBotStore.defaultComputers()
    @Published public var selectedComputerId: String = "mac-local"
    @Published public var pcOnline: Bool = false
    @Published public var agents: [PcAgentDescriptor] = GrokBotStore.defaultAgents()
    @Published public var selectedAgentId: String = "omp-main"
    @Published public var workspaces: [PcWorkspace] = GrokBotStore.defaultWorkspaces()
    @Published public var selectedWorkspaceId: String = "ws-1"
    @Published public var pinnedWorkspaceIds: [String] = []
    @Published public var recentWorkspaceIds: [String] = []
    @Published public var thinkingEnabled: Bool = true
    @Published public var deepSearchEnabled: Bool = true
    @Published public var ghostMode: Bool = false
    @Published public var requireApprovalForHighRisk: Bool = true
    @Published public var autoApproveReadOnly: Bool = true
    @Published public var memoryEnabled: Bool = true
    @Published public var directnessX: Double = 0.68
    @Published public var depthY: Double = 0.76

    @Published public var inputText: String = ""
    @Published public var attachments: [String] = []
    @Published public var isStreaming: Bool = false
    @Published public var speakingMessageId: String? = nil

    @Published public var activeSessionId: String = "s1"
    @Published public var sessions: [ChatSessionSummary] = GrokBotStore.defaultSessions()
    @Published public var sessionMessages: [String: [ChatMessage]] = GrokBotStore.defaultSessionMessages()
    @Published public var messages: [ChatMessage] = GrokBotStore.defaultMessages()

    @Published public var approvals: [ApprovalRequest] = []
    @Published public var backgroundRuns: [PcBackgroundRun] = []

    // Sheets / Modals
    @Published public var activeApprovalSheetId: String? = nil
    @Published public var activeCodeCanvas: CodeArtifact? = nil
    @Published public var activeShareMessage: ChatMessage? = nil
    @Published public var activeLightboxArtwork: AuroraArtwork? = nil

    // Pulse
    @Published public var pulseCategory: String = "全部"
    @Published public var pulseSyncedLabel: String = "待同步"
    @Published public var pulseStories: [PulseStory] = GrokBotStore.defaultPulseStories()

    // Aurora
    @Published public var auroraPrompt: String = "黑曜石工业质感星际控制台，冷青全息光轨切过暗色钛金属表面，85mm 浅景深电影摄影"
    @Published public var auroraStyle: String = "电影摄影"
    @Published public var auroraRatio: String = "1:1"
    @Published public var auroraQuality: String = "2K"
    @Published public var auroraGenerating: Bool = false
    @Published public var auroraArtworks: [AuroraArtwork] = GrokBotStore.defaultArtworks()

    // Voice
    @Published public var voiceStage: VoiceStage = .muted
    @Published public var voiceVisionEnabled: Bool = false
    @Published public var voiceTranscript: [(Bool, String)] = [
        (true, "让 PC 上的 omp 检查一下当前分支的状态"),
        (false, "进入语音模式后自动开启收音，说完停顿 1.5 秒自动转写并调度本机智能体。")
    ]

    // Settings: Memory & Quotas
    @Published public var memories: [MemoryItem] = GrokBotStore.defaultMemories()
    @Published public var quotas: [QuotaMetric] = GrokBotStore.defaultQuotas()
    @Published public var updateState: AppUpdateState = .idle
    @Published public var bannerToast: String? = nil

    public let client = LivePcGatewayClient()
    public let voiceController = AppleVoiceController()
    private let storage: GrokLocalStorage
    private var streamTask: Task<Void, Never>?
    private var voiceTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var activeRunId: String?
    private var notifiedApprovalIds = Set<String>()

    public init(storage: GrokLocalStorage = GrokLocalStorage(), autoStart: Bool = true) {
        self.storage = storage
        restoreFromStorage()
        wireSystemCallbacks()
        if autoStart {
            AppleApprovalNotificationManager.shared.configure()
            Task {
                await testConnection(silent: true)
                await refreshPulse(silent: true)
                await checkForUpdates(silent: true)
            }
            startLiveSyncLoop()
        }
    }

    public var palette: GrokPalette { GrokPalette.palette(for: themeMode) }
    public var selectedComputer: PcComputerNode { computers.first { $0.id == selectedComputerId } ?? computers[0] }
    public var selectedAgent: PcAgentDescriptor { agents.first { $0.id == selectedAgentId } ?? agents[0] }
    public var selectedWorkspace: PcWorkspace { workspaces.first { $0.id == selectedWorkspaceId } ?? workspaces[0] }
    public var orderedWorkspaces: [PcWorkspace] {
        var byId: [String: PcWorkspace] = [:]
        for ws in workspaces where byId[ws.id] == nil {
            byId[ws.id] = ws
        }
        var seen = Set<String>()
        var ordered: [PcWorkspace] = []
        for id in pinnedWorkspaceIds {
            if let ws = byId[id], seen.insert(id).inserted {
                ordered.append(ws)
            }
        }
        for id in recentWorkspaceIds {
            if let ws = byId[id], seen.insert(id).inserted {
                ordered.append(ws)
            }
        }
        for ws in workspaces {
            if seen.insert(ws.id).inserted {
                ordered.append(ws)
            }
        }
        return ordered
    }
    public var pendingApprovalCount: Int { approvals.filter { $0.status == .PENDING }.count }
    public var activeRunningCount: Int { backgroundRuns.filter { $0.status == "running" || $0.status == "waiting_approval" }.count }
    public var showBottomTabs: Bool { !inChatDetail && settingsSubpage == nil && activeTab != .voice }

    private func wireSystemCallbacks() {
        voiceController.onSpeakingChanged = { [weak self] msgId in
            Task { @MainActor in
                guard let self else { return }
                self.speakingMessageId = msgId
                if msgId == nil && self.voiceStage == .speaking {
                    self.voiceStage = .muted
                }
            }
        }
        voiceController.onListeningChanged = { [weak self] listening in
            Task { @MainActor in
                guard let self else { return }
                if listening {
                    self.voiceStage = .listening
                } else if self.voiceStage == .listening {
                    self.voiceStage = .muted
                }
            }
        }
        voiceController.onAudioCaptured = { [weak self] data in
            Task { @MainActor in
                self?.transcribeAndSendVoiceAudio(data)
            }
        }
        voiceController.onError = { [weak self] msg in
            Task { @MainActor in
                self?.showToast(msg)
            }
        }
        AppleApprovalNotificationManager.shared.onDecision = { [weak self] id, approve in
            Task { @MainActor in
                self?.resolveApproval(approvalId: id, approve: approve)
            }
        }
        AppleApprovalNotificationManager.shared.onOpenApproval = { [weak self] id in
            Task { @MainActor in
                self?.activeTab = .approvals
                self?.activeApprovalSheetId = id
            }
        }
    }

    private func restoreFromStorage() {
        guard let saved = storage.load() else { return }
        if let mode = AppThemeMode(rawValue: saved.themeModeRaw) {
            themeMode = mode
        }
        connectionConfig = saved.connectionConfig
        selectedComputerId = saved.selectedComputerId
        selectedAgentId = saved.selectedAgentId
        selectedWorkspaceId = saved.selectedWorkspaceId
        thinkingEnabled = saved.thinkingEnabled
        deepSearchEnabled = saved.deepSearchEnabled
        requireApprovalForHighRisk = saved.requireApprovalForHighRisk
        autoApproveReadOnly = saved.autoApproveReadOnly
        memoryEnabled = saved.memoryEnabled
        directnessX = saved.directnessX
        depthY = saved.depthY
        sessions = saved.sessions
        sessionMessages = saved.sessionMessages
        activeSessionId = sessions.contains(where: { $0.id == saved.activeSessionId }) ? saved.activeSessionId : (sessions.first?.id ?? "s1")
        if sessions.isEmpty {
            messages = []
        } else {
            messages = sessionMessages[activeSessionId] ?? Self.defaultMessages()
        }
        memories = saved.memories
        auroraArtworks = saved.auroraArtworks
        pinnedWorkspaceIds = saved.pinnedWorkspaceIds
        recentWorkspaceIds = saved.recentWorkspaceIds
    }

    public func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled, let self else { return }
            var fullMap = self.sessionMessages
            if !self.ghostMode {
                fullMap[self.activeSessionId] = self.messages.map {
                    var copy = $0
                    copy.isStreaming = false
                    return copy
                }
            } else {
                fullMap.removeValue(forKey: self.activeSessionId)
            }
            let snapshot = PersistedAppState(
                themeModeRaw: self.themeMode.rawValue,
                connectionConfig: self.connectionConfig,
                selectedComputerId: self.selectedComputerId,
                selectedAgentId: self.selectedAgentId,
                selectedWorkspaceId: self.selectedWorkspaceId,
                thinkingEnabled: self.thinkingEnabled,
                deepSearchEnabled: self.deepSearchEnabled,
                requireApprovalForHighRisk: self.requireApprovalForHighRisk,
                autoApproveReadOnly: self.autoApproveReadOnly,
                memoryEnabled: self.memoryEnabled,
                directnessX: self.directnessX,
                depthY: self.depthY,
                activeSessionId: self.activeSessionId,
                sessions: Array(self.sessions.prefix(30)),
                sessionMessages: fullMap,
                memories: self.memories,
                auroraArtworks: Array(self.auroraArtworks.prefix(24)),
                pinnedWorkspaceIds: self.pinnedWorkspaceIds,
                recentWorkspaceIds: self.recentWorkspaceIds
            )
            let storageRef = self.storage
            Task.detached(priority: .utility) {
                storageRef.save(snapshot)
            }
        }
    }

    deinit {
        pollTask?.cancel()
        saveTask?.cancel()
        streamTask?.cancel()
        voiceTask?.cancel()
        toastTask?.cancel()
    }

    private func startLiveSyncLoop() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard let self else { break }
                if !self.connectionConfig.useMockGateway {
                    await self.syncRunsFromGateway(silent: true)
                }
            }
        }
    }

    public func showToast(_ msg: String) {
        bannerToast = msg
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            if !Task.isCancelled {
                bannerToast = nil
            }
        }
    }

    public func selectTab(_ tab: AppTab) {
        activeTab = tab
        if tab == .chat { inChatDetail = false }
        if tab == .settings { settingsSubpage = nil }
        if tab == .approvals && !connectionConfig.useMockGateway {
            Task { await syncRunsFromGateway(silent: true) }
        }
    }

    public func setThemeMode(_ mode: AppThemeMode) {
        themeMode = mode
        showToast("已切换配色：\(mode.label)")
        scheduleSave()
    }

    public func selectSession(_ session: ChatSessionSummary) {
        sessionMessages[activeSessionId] = messages
        activeSessionId = session.id
        messages = sessionMessages[session.id] ?? []
        switch session.agentKind {
        case .OMP: selectedAgentId = "omp-main"
        case .PI: selectedAgentId = "pi-core"
        case .CLAUDE: selectedAgentId = "claude-code"
        case .CODEX: selectedAgentId = "codex-cli"
        case .CUSTOM: break
        }
        if let ws = workspaces.first(where: { $0.id == session.workspaceId || $0.name == session.workspaceName }) {
            selectedWorkspaceId = ws.id
            markWorkspaceUsed(ws.id)
        }
        activeTab = .chat
        inChatDetail = true
        scheduleSave()
    }

    public func startNewChatInProject(_ workspaceId: String? = nil) {
        streamTask?.cancel()
        let ws = workspaceId.flatMap { id in workspaces.first { $0.id == id } } ?? selectedWorkspace
        let newId = "s_\(UUID().uuidString.prefix(6))"
        let summary = ChatSessionSummary(
            id: newId,
            title: "新会话 · \(ws.name)",
            agentKind: selectedAgent.kind,
            workspaceName: ws.name,
            paneRef: ws.paneRef,
            updatedAt: "刚刚",
            pinned: false,
            workspaceId: ws.id,
            lastMessagePreview: "等待发送指令给 \(selectedAgent.displayName)..."
        )
        sessionMessages[activeSessionId] = messages
        sessionMessages[newId] = []
        sessions.insert(summary, at: 0)
        activeSessionId = newId
        selectedWorkspaceId = ws.id
        selectedComputerId = ws.computerId
        markWorkspaceUsed(ws.id)
        messages = []
        attachments = []
        isStreaming = false
        activeTab = .chat
        inChatDetail = true
        showToast("已在 \(ws.name) 新建会话")
        scheduleSave()
    }

    public func selectAgent(_ id: String) {
        selectedAgentId = id
        let name = agents.first(where: { $0.id == id })?.displayName ?? id
        showToast("当前 PC 智能体：\(name)")
        scheduleSave()
    }

    public func selectWorkspace(_ id: String) {
        guard let ws = workspaces.first(where: { $0.id == id }) else { return }
        selectedWorkspaceId = ws.id
        selectedComputerId = ws.computerId
        markWorkspaceUsed(ws.id)
        showToast("已挂载 \(ws.name) (\(ws.paneRef))")
        scheduleSave()
    }

    public func togglePinWorkspace(_ id: String) {
        guard let ws = workspaces.first(where: { $0.id == id }) else { return }
        if let idx = pinnedWorkspaceIds.firstIndex(of: id) {
            pinnedWorkspaceIds.remove(at: idx)
            showToast("已取消置顶 \(ws.name)")
        } else {
            pinnedWorkspaceIds.insert(id, at: 0)
            showToast("已置顶 \(ws.name)")
        }
        scheduleSave()
    }

    public func markWorkspaceUsed(_ id: String) {
        guard workspaces.contains(where: { $0.id == id }) else { return }
        recentWorkspaceIds.removeAll { $0 == id }
        recentWorkspaceIds.insert(id, at: 0)
        if recentWorkspaceIds.count > 12 {
            recentWorkspaceIds = Array(recentWorkspaceIds.prefix(12))
        }
    }

    @discardableResult
    public func addCustomWorkspace(
        path: String,
        name: String? = nil,
        createIfMissing: Bool = false,
        initGit: Bool = false
    ) async -> PcWorkspace? {
        let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else {
            showToast("请输入文件夹名称或路径")
            return nil
        }
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = (trimmedName?.isEmpty == false) ? trimmedName : nil

        if connectionConfig.useMockGateway {
            let displayName = resolvedName ?? (trimmedPath as NSString).lastPathComponent
            let suffix = UUID().uuidString.prefix(8).lowercased()
            let fullPath = (trimmedPath.hasPrefix("/") || trimmedPath.hasPrefix("~"))
                ? trimmedPath
                : "~/code/\(trimmedPath)"
            let workspace = PcWorkspace(
                id: "ws-custom-mock-\(suffix)",
                computerId: selectedComputerId,
                name: displayName,
                path: fullPath,
                gitBranch: initGit ? "main" : "local",
                paneRef: "herdr:p_\(String(suffix.prefix(4)))",
                isCustom: true
            )
            workspaces.insert(workspace, at: 0)
            markWorkspaceUsed(workspace.id)
            showToast(createIfMissing ? "已新建工作区：\(displayName)" : "已添加自定义目录：\(displayName)")
            scheduleSave()
            return workspace
        }

        do {
            let response = try await client.addWorkspace(
                config: connectionConfig,
                path: trimmedPath,
                name: resolvedName,
                createIfMissing: createIfMissing,
                initGit: initGit
            )
            if let updated = response.workspaces {
                workspaces = updated
            } else if let workspace = response.workspace {
                if let idx = workspaces.firstIndex(where: { $0.id == workspace.id }) {
                    workspaces[idx] = workspace
                } else {
                    workspaces.insert(workspace, at: 0)
                }
            }
            if let created = response.workspace {
                markWorkspaceUsed(created.id)
            }
            let addedName = response.workspace?.name
                ?? resolvedName
                ?? (trimmedPath as NSString).lastPathComponent
            pcOnline = true
            showToast(createIfMissing ? "已新建工作区文件夹：\(addedName)" : "已添加自定义目录：\(addedName)")
            scheduleSave()
            return response.workspace
        } catch {
            showToast("\(createIfMissing ? "新建" : "添加")工作区失败：\(error.localizedDescription)")
            return nil
        }
    }

    public func removeCustomWorkspace(_ id: String) async {
        guard let target = workspaces.first(where: { $0.id == id }), target.isCustom == true else { return }
        if connectionConfig.useMockGateway {
            workspaces.removeAll { $0.id == id }
            cleanupAfterWorkspaceRemoval(id)
            showToast("已移除自定义目录：\(target.name)")
            scheduleSave()
            return
        }
        do {
            let response = try await client.removeWorkspace(config: connectionConfig, workspaceId: id)
            if let updated = response.workspaces {
                workspaces = updated
            } else {
                workspaces.removeAll { $0.id == id }
            }
            cleanupAfterWorkspaceRemoval(id)
            pcOnline = true
            showToast("已移除自定义目录：\(target.name)")
            scheduleSave()
        } catch {
            showToast("移除工作区失败：\(error.localizedDescription)")
        }
    }

    private func cleanupAfterWorkspaceRemoval(_ id: String) {
        pinnedWorkspaceIds.removeAll { $0 == id }
        recentWorkspaceIds.removeAll { $0 == id }
        if selectedProjectFilterId == id {
            selectedProjectFilterId = nil
        }
        if selectedWorkspaceId == id || !workspaces.contains(where: { $0.id == selectedWorkspaceId }) {
            if let fallback = orderedWorkspaces.first {
                selectedWorkspaceId = fallback.id
                selectedComputerId = fallback.computerId
            }
        }
    }

    public func selectComputer(_ id: String) {
        guard let comp = computers.first(where: { $0.id == id }) else { return }
        selectedComputerId = comp.id
        if let firstWs = workspaces.first(where: { $0.computerId == id }) {
            selectedWorkspaceId = firstWs.id
            markWorkspaceUsed(firstWs.id)
        }
        showToast("已切换 PC 节点：\(comp.name)")
        scheduleSave()
    }

    public func testConnection(silent: Bool = false) async {
        if connectionConfig.useMockGateway {
            pcOnline = true
            if !silent { showToast("当前为 Mock 演示模式") }
            return
        }
        let t0 = Date()
        do {
            let health = try await client.checkHealth(config: connectionConfig)
            let rtt = max(1, Int(Date().timeIntervalSince(t0) * 1000))
            pcOnline = true
            if let comps = health.computers, !comps.isEmpty {
                computers = comps.map {
                    var c = $0
                    c.latencyMs = rtt
                    return c
                }
                if !computers.contains(where: { $0.id == selectedComputerId }) {
                    selectedComputerId = computers[0].id
                }
            }
            if let ags = health.agents, !ags.isEmpty {
                agents = ags
                if !agents.contains(where: { $0.id == selectedAgentId }) {
                    selectedAgentId = agents[0].id
                }
            }
            if let wss = health.workspaces, !wss.isEmpty {
                workspaces = wss
                let validIds = Set(workspaces.map(\.id))
                pinnedWorkspaceIds = pinnedWorkspaceIds.filter { validIds.contains($0) }
                recentWorkspaceIds = recentWorkspaceIds.filter { validIds.contains($0) }
                if let filter = selectedProjectFilterId, !validIds.contains(filter) {
                    selectedProjectFilterId = nil
                }
                if !workspaces.contains(where: { $0.id == selectedWorkspaceId }) {
                    selectedWorkspaceId = workspaces[0].id
                }
            }
            if !silent {
                showToast("已连上 \(health.hostname) (\(rtt)ms)")
            }
            await syncRunsFromGateway(silent: true)
            scheduleSave()
        } catch {
            pcOnline = false
            if !silent {
                showToast("连接失败：\(error.localizedDescription)")
            }
        }
    }

    public func syncRunsFromGateway(silent: Bool = true) async {
        guard !connectionConfig.useMockGateway else { return }
        do {
            let synced = try await client.fetchRunsAndApprovals(config: connectionConfig)
            pcOnline = true
            for req in synced.approvals where req.status == .PENDING && !notifiedApprovalIds.contains(req.id) {
                notifiedApprovalIds.insert(req.id)
                AppleApprovalNotificationManager.shared.postApprovalNotification(req)
            }
            backgroundRuns = synced.runs
            approvals = synced.approvals
            if !synced.quotas.isEmpty { quotas = synced.quotas }
        } catch {
            if !silent { showToast("同步后台任务失败") }
        }
    }

    public func sendMessage(overridePrompt: String? = nil) {
        let raw = (overridePrompt ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, !isStreaming else { return }

        var effectivePrompt = raw
        let slashMap: [(String, String)] = [
            ("/omp", "omp-main"),
            ("/pi", "pi-core"),
            ("/claude", "claude-code"),
            ("/codex", "codex-cli")
        ]
        for (prefix, agentId) in slashMap {
            if raw.hasPrefix(prefix) {
                selectAgent(agentId)
                effectivePrompt = String(raw.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if effectivePrompt.isEmpty {
                    inputText = ""
                    return
                }
                break
            }
        }

        let now = Self.clockString()
        let userMsg = ChatMessage(id: "u_\(UUID().uuidString.prefix(8))", isUser: true, timestamp: now, content: effectivePrompt)
        let assistantId = "a_\(UUID().uuidString.prefix(8))"
        let placeholder = ChatMessage(
            id: assistantId,
            isUser: false,
            timestamp: now,
            agentName: selectedAgent.displayName,
            agentKind: selectedAgent.kind,
            paneRef: selectedWorkspace.paneRef,
            isStreaming: true
        )

        var outboundAttachments = attachments
        if memoryEnabled && !ghostMode {
            for mem in memories.prefix(3) {
                outboundAttachments.append("[长期记忆] \(mem.text)")
            }
        }

        activeTab = .chat
        inChatDetail = true
        inputText = ""
        attachments = []
        isStreaming = true
        messages.append(contentsOf: [userMsg, placeholder])
        if let idx = sessions.firstIndex(where: { $0.id == activeSessionId }) {
            if sessions[idx].title.hasPrefix("新会话") {
                sessions[idx].title = String(effectivePrompt.prefix(22))
            }
            sessions[idx].lastMessagePreview = effectivePrompt
            sessions[idx].updatedAt = "刚刚"
        }
        if !ghostMode {
            sessionMessages[activeSessionId] = messages
        }
        scheduleSave()

        let req = SendMessageRequest(
            agentId: selectedAgentId,
            computerId: selectedComputerId,
            workspaceId: selectedWorkspaceId,
            paneRef: selectedWorkspace.paneRef,
            prompt: effectivePrompt,
            attachments: outboundAttachments,
            options: RunOptions(
                thinkingEnabled: thinkingEnabled,
                deepSearchEnabled: deepSearchEnabled,
                approvalPolicy: requireApprovalForHighRisk ? "ask_write_and_shell" : "auto",
                style: OutputStyle(directness: directnessX, depth: depthY)
            )
        )

        streamTask?.cancel()
        activeRunId = nil
        streamTask = Task {
            let stream = await client.streamMessage(config: connectionConfig, sessionId: activeSessionId, request: req)
            for await event in stream {
                if Task.isCancelled { break }
                switch event {
                case .runStarted(let runId, _):
                    activeRunId = runId
                    pcOnline = true
                case .thinkingStep(let step):
                    mutateAssistant(assistantId) { $0.thinkingTrace.append(step) }
                case .toolTrace(let trace):
                    mutateAssistant(assistantId) { msg in
                        if let i = msg.toolCalls.firstIndex(where: { $0.id == trace.id }) {
                            let mergedSummary = (trace.summary == "执行完成" && !msg.toolCalls[i].summary.isEmpty)
                                ? msg.toolCalls[i].summary : trace.summary
                            msg.toolCalls[i] = ToolCallTrace(id: trace.id, toolName: trace.toolName, summary: mergedSummary, status: trace.status, durationMs: trace.durationMs)
                        } else {
                            msg.toolCalls.append(trace)
                        }
                    }
                case .approvalNeeded(let approval):
                    notifiedApprovalIds.insert(approval.id)
                    if !approvals.contains(where: { $0.id == approval.id }) {
                        approvals.insert(approval, at: 0)
                    }
                    activeApprovalSheetId = approval.id
                    mutateAssistant(assistantId) { $0.pendingApprovalId = approval.id }
                    AppleApprovalNotificationManager.shared.postApprovalNotification(approval)
                case .contentDelta(let delta):
                    mutateAssistant(assistantId) { $0.content += delta }
                case .codeReady(let art):
                    mutateAssistant(assistantId) { $0.codeArtifact = art }
                case .runCompleted(let sec):
                    activeRunId = nil
                    mutateAssistant(assistantId) {
                        $0.isStreaming = false
                        $0.thinkingSeconds = sec
                    }
                    isStreaming = false
                    updateSessionPreviewFromLastMessage()
                    scheduleSave()
                    await syncRunsFromGateway(silent: true)
                case .error(let msg):
                    activeRunId = nil
                    mutateAssistant(assistantId) {
                        $0.isStreaming = false
                        if $0.content.isEmpty {
                            $0.content = "连接 PC 网关失败：\(msg)\n\n请确认 Mac 端后台服务已运行（`grok-gateway status`），或在「设置 → PC 网关与接入方式」核对地址。"
                        } else {
                            $0.content += "\n\n[网关异常] \(msg)"
                        }
                    }
                    isStreaming = false
                    pcOnline = false
                    showToast(msg)
                    scheduleSave()
                }
            }
        }
    }

    public func stopStreaming() {
        let runToCancel = activeRunId
        activeRunId = nil
        streamTask?.cancel()
        isStreaming = false
        for i in messages.indices where messages[i].isStreaming {
            messages[i].isStreaming = false
        }
        showToast("已向 PC 端发送中止指令 (SIGINT)")
        scheduleSave()
        if let runToCancel, !runToCancel.isEmpty, !connectionConfig.useMockGateway {
            Task {
                try? await client.cancelRun(config: connectionConfig, runId: runToCancel)
                await syncRunsFromGateway(silent: true)
            }
        }
    }

    public func toggleReadAloud(message: ChatMessage) {
        let started = voiceController.toggleSpeak(messageId: message.id, rawMarkdown: message.content)
        showToast(started ? "正在语音朗读..." : "已停止朗读")
    }

    public func resolveApproval(approvalId: String, approve: Bool, scope: String = "once") {
        AppleApprovalNotificationManager.shared.cancel(approvalId: approvalId)
        let targetRunId = approvals.first(where: { $0.id == approvalId })?.runId
        for i in approvals.indices where approvals[i].id == approvalId {
            approvals[i].status = approve ? .APPROVED : .DENIED
        }
        if let runId = targetRunId {
            for i in backgroundRuns.indices where backgroundRuns[i].id == runId {
                backgroundRuns[i].status = approve ? "running" : "blocked"
                backgroundRuns[i].logTail = approve ? "▶ 已批准放行，正在 PC 端执行命令..." : "✕ 已拒绝拦截，PC 现场已安全保留"
            }
        }
        if activeApprovalSheetId == approvalId { activeApprovalSheetId = nil }
        showToast(approve ? "已批准执行（PC 端继续运行）" : "已拒绝拦截该 PC 操作")

        Task {
            let payload = ApprovalDecisionPayload(
                decision: approve ? "approve" : "deny",
                scope: scope,
                biometricVerified: false,
                deviceId: AppleClipboard.deviceIdentifier
            )
            do {
                try await client.submitApprovalDecision(config: connectionConfig, approvalId: approvalId, payload: payload)
                try? await Task.sleep(nanoseconds: 700_000_000)
                await syncRunsFromGateway(silent: true)
            } catch {
                // Roll back optimistic UI state if gateway rejected or unreachable
                for i in approvals.indices where approvals[i].id == approvalId {
                    approvals[i].status = .PENDING
                }
                if let runId = targetRunId {
                    for i in backgroundRuns.indices where backgroundRuns[i].id == runId {
                        backgroundRuns[i].status = "waiting_approval"
                        backgroundRuns[i].logTail = "等待重新批准..."
                    }
                }
                showToast("审批提交失败：\(error.localizedDescription)")
            }
        }
    }

    public func triggerRemoteTestApproval() {
        Task {
            do {
                let req = try await client.createRemoteTestApproval(
                    config: connectionConfig,
                    agentId: selectedAgentId,
                    workspaceId: selectedWorkspaceId
                )
                notifiedApprovalIds.insert(req.id)
                if !approvals.contains(where: { $0.id == req.id }) {
                    approvals.insert(req, at: 0)
                }
                AppleApprovalNotificationManager.shared.postApprovalNotification(req)
                await syncRunsFromGateway(silent: true)
                showToast("已触发 PC 高危测试审批与系统通知")
            } catch {
                showToast("创建测试审批失败：\(error.localizedDescription)")
            }
        }
    }

    public func cancelBackgroundRun(_ runId: String) {
        for i in backgroundRuns.indices where backgroundRuns[i].id == runId {
            backgroundRuns[i].status = "blocked"
            backgroundRuns[i].logTail = "✕ 已发送 SIGINT 终止该 PC 后台任务"
        }
        showToast("已向 PC 节点发送终止指令 (SIGINT)")
        Task {
            try? await client.cancelRun(config: connectionConfig, runId: runId)
            try? await Task.sleep(nanoseconds: 400_000_000)
            await syncRunsFromGateway(silent: true)
        }
    }

    // Pulse
    public func refreshPulse(silent: Bool = false) async {
        guard !connectionConfig.useMockGateway else { return }
        do {
            let list = try await client.fetchPulseStories(config: connectionConfig, forceRefresh: !silent)
            if !list.isEmpty {
                pulseStories = list
                pulseSyncedLabel = "刚刚"
                if !silent { showToast("已同步 \(list.count) 条最新多源热脉") }
            }
        } catch {
            if !silent { showToast("热脉拉取失败，保留本地缓存") }
        }
    }

    // Aurora
    public func enhanceAuroraPrompt() {
        Task {
            if let enhanced = try? await client.enhanceAuroraPrompt(config: connectionConfig, prompt: auroraPrompt, style: auroraStyle) {
                auroraPrompt = enhanced
            } else {
                auroraPrompt += "，anamorphic 85mm f/1.4 浅景深，冷青体积光与细腻胶片颗粒"
            }
            showToast("已润色为电影级提示词")
        }
    }

    public func generateAuroraArtwork() {
        guard !auroraGenerating else { return }
        auroraGenerating = true
        Task {
            defer { auroraGenerating = false }
            let created: AuroraArtwork
            if let remote = try? await client.generateAuroraArtwork(
                config: connectionConfig, prompt: auroraPrompt, style: auroraStyle, ratio: auroraRatio, quality: auroraQuality
            ) {
                created = remote
            } else {
                let kinds = ["obsidian", "rain", "monolith", "glass"]
                created = AuroraArtwork(
                    id: "art_\(UUID().uuidString.prefix(6))",
                    title: "Aurora 渲染 #\(auroraArtworks.count + 1)",
                    style: auroraStyle,
                    ratio: auroraRatio,
                    seed: Int64.random(in: 1_000_000...9_999_999),
                    cfg: 6.5,
                    steps: auroraQuality == "2K" ? 32 : 24,
                    prompt: auroraPrompt,
                    kind: kinds[auroraArtworks.count % kinds.count]
                )
            }
            auroraArtworks.insert(created, at: 0)
            showToast("Aurora \(auroraQuality) 渲染完成")
            scheduleSave()
        }
    }

    public func sendArtworkToChat(_ art: AuroraArtwork) {
        activeLightboxArtwork = nil
        activeTab = .chat
        inChatDetail = true
        attachments.append("\(art.title).png (Prompt: \(art.prompt.prefix(40)))")
        showToast("已携带作品回到对话，可直接自然语言修改")
    }

    // Voice
    public func startVoiceListening() {
        voiceController.startRecording()
    }

    public func toggleVoiceMic() {
        if voiceController.isRecording {
            voiceController.stopRecording(submit: true)
        } else {
            voiceController.startRecording()
        }
    }

    public func endVoiceCall() {
        voiceController.stopRecording(submit: false)
        voiceController.stopSpeaking()
        voiceStage = .muted
        activeTab = .chat
    }

    public func transcribeAndSendVoiceAudio(_ audioData: Data, ext: String? = nil) {
        voiceStage = .thinking
        let audioExt = ext ?? voiceController.lastCapturedRecordingExt
        Task { [weak self] in
            guard let self else { return }
            do {
                let text = try await self.client.transcribeVoiceAudio(config: self.connectionConfig, audioBytes: audioData, ext: audioExt)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty {
                    self.voiceStage = .muted
                    self.showToast("未识别到清晰人声，点麦克风重新说")
                } else {
                    self.sendVoicePrompt(text)
                }
            } catch {
                self.voiceStage = .muted
                self.showToast(error.localizedDescription)
            }
        }
    }

    public func sendVoicePrompt(_ utterance: String) {
        let text = utterance.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        voiceStage = .thinking
        voiceTranscript.append((true, text))
        if voiceTranscript.count > 12 { voiceTranscript.removeFirst() }

        let req = SendMessageRequest(
            agentId: selectedAgentId,
            computerId: selectedComputerId,
            workspaceId: selectedWorkspaceId,
            paneRef: selectedWorkspace.paneRef,
            prompt: "（语音模式，请用不超过 120 字的简洁口语回复）\(text)",
            options: RunOptions(
                thinkingEnabled: false,
                deepSearchEnabled: false,
                approvalPolicy: requireApprovalForHighRisk ? "ask_write_and_shell" : "auto",
                style: OutputStyle(directness: directnessX, depth: 0.35)
            )
        )

        voiceTask?.cancel()
        voiceTask = Task {
            var reply = ""
            let stream = await client.streamMessage(config: connectionConfig, sessionId: "voice-session", request: req)
            for await ev in stream {
                if case .contentDelta(let d) = ev { reply += d }
                if case .error(let err) = ev, reply.isEmpty { reply = "连接 PC 网关失败：\(err)" }
            }
            let finalReply = reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "已将指令转发给 \(selectedAgent.displayName)。" : reply.trimmingCharacters(in: .whitespacesAndNewlines)
            voiceTranscript.append((false, finalReply))
            if voiceTranscript.count > 12 { voiceTranscript.removeFirst() }
            voiceStage = .speaking
            voiceController.speak(utteranceId: "voice_reply", text: finalReply)
        }
    }

    public func deleteMemory(_ id: String) {
        memories.removeAll { $0.id == id }
        showToast("已擦除该条长期记忆")
        scheduleSave()
    }

    private func mutateAssistant(_ id: String, _ body: (inout ChatMessage) -> Void) {
        guard let idx = messages.firstIndex(where: { $0.id == id }) else { return }
        body(&messages[idx])
    }

    private func updateSessionPreviewFromLastMessage() {
        sessionMessages[activeSessionId] = messages
        guard let lastText = messages.last?.content,
              let idx = sessions.firstIndex(where: { $0.id == activeSessionId }) else { return }
        let clean = lastText.replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty {
            sessions[idx].lastMessagePreview = String(clean.prefix(46))
            sessions[idx].updatedAt = "刚刚"
        }
    }

    private static func clockString() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: Date())
    }

    // Defaults
    public static func defaultComputers() -> [PcComputerNode] {
        [PcComputerNode(id: "mac-local", name: "K7deMac-mini-7.local", os: "macOS · Apple Silicon", online: true, latencyMs: 8)]
    }

    public static func defaultAgents() -> [PcAgentDescriptor] {
        [
            PcAgentDescriptor(id: "omp-main", kind: .OMP, displayName: "oh-my-pi (omp)", model: "auto / smart-code-routing", cliVersion: "19.8.14", runtime: "local-pty", online: true, capabilities: ["JSON-Stream", "Bash", "Skills"]),
            PcAgentDescriptor(id: "claude-code", kind: .CLAUDE, displayName: "Claude Code", model: "claude-sonnet-4", cliVersion: "2.1.358", runtime: "local-pty", online: true, capabilities: ["Stream-JSON", "Edit", "MCP"]),
            PcAgentDescriptor(id: "codex-cli", kind: .CODEX, displayName: "Codex CLI", model: "gpt-5-codex", cliVersion: "0.180.0", runtime: "local-pty", online: true, capabilities: ["Exec-JSON", "Sandbox", "Patch"]),
            PcAgentDescriptor(id: "pi-core", kind: .PI, displayName: "pi Coding Agent", model: "omp-compat", cliVersion: "via omp", runtime: "omp-bridge", online: true, capabilities: ["Extension", "Bash", "Read/Write"])
        ]
    }

    public static func defaultWorkspaces() -> [PcWorkspace] {
        [
            PcWorkspace(id: "ws-1", computerId: "mac-local", name: "chrome-extension", path: "/Users/k7/code/chrome-extension", gitBranch: "main", paneRef: "herdr:p_84a1"),
            PcWorkspace(id: "ws-2", computerId: "mac-local", name: "codex", path: "/Users/k7/code/codex", gitBranch: "main", paneRef: "herdr:p_91c4")
        ]
    }

    public func checkForUpdates(silent: Bool = false) async {
        if case .checking = updateState { return }
        if case .installing = updateState { return }
        updateState = .checking
        do {
            guard let release = try await AppUpdateManager.fetchLatestRelease() else {
                updateState = .upToDate(current: AppVersion.current, latestTag: "v\(AppVersion.current)")
                if !silent { showToast("当前已是最新版本 v\(AppVersion.current)") }
                return
            }
            if AppUpdateManager.isNewerVersion(remote: release.version, current: AppVersion.current) {
                updateState = .available(release)
                if !silent { showToast("发现新版本 \(release.tag)") }
            } else {
                updateState = .upToDate(current: AppVersion.current, latestTag: release.tag)
                if !silent { showToast("已是最新版本 (\(release.tag))") }
            }
        } catch {
            if silent {
                updateState = .idle
            } else {
                updateState = .failed(error.localizedDescription)
                showToast("检查更新失败：\(error.localizedDescription)")
            }
        }
    }

    public func installLatestUpdate() {
        guard let release = updateState.availableRelease else {
            AppUpdateManager.openURL(AppVersion.releasesPageUrl)
            return
        }
        #if os(macOS)
        if let zipUrl = release.macOSZipUrl {
            updateState = .installing("正在从 GitHub 下载 \(release.tag)...", release)
            Task { [weak self] in
                guard let self else { return }
                do {
                    let msg = try await AppUpdateManager.downloadAndInstallMacOSUpdate(zipUrlString: zipUrl)
                    self.updateState = .installing(msg, release)
                    self.showToast(msg)
                } catch {
                    self.updateState = .failed(error.localizedDescription)
                    self.showToast("自动安装失败，已为你打开 GitHub Releases")
                    AppUpdateManager.openURL(release.htmlUrl)
                }
            }
            return
        }
        #elseif os(iOS)
        AppUpdateManager.openInSideStore(ipaUrl: release.iOSIpaUrl, fallbackUrl: release.htmlUrl)
        return
        #endif
        AppUpdateManager.openURL(release.htmlUrl)
    }

    public func addSideStoreSource() {
        #if os(iOS)
        AppUpdateManager.addSideStoreSource()
        #else
        AppleClipboard.copy(AppVersion.sideStoreSourceUrl)
        showToast("已复制 SideStore 更新源链接")
        #endif
    }

    public func openReleasesPage() {
        AppUpdateManager.openURL(updateState.availableRelease?.htmlUrl ?? AppVersion.releasesPageUrl)
    }

    public static func defaultMessages() -> [ChatMessage] {
        [
            ChatMessage(id: "m-init-1", isUser: true, timestamp: "12:00", content: "连上我电脑上的 omp，随时准备调度本地仓库任务。"),
            ChatMessage(
                id: "m-init-2",
                isUser: false,
                timestamp: "12:00",
                agentName: "oh-my-pi (omp)",
                agentKind: .OMP,
                paneRef: "herdr:p_84a1",
                content: "已准备好直连你的 Mac mini PC 智能体。直接输入任意问题即可流式调用本机 **oh-my-pi (`omp`)**、**Claude Code** 或 **Codex CLI**；输入 `/run <命令>` 或 `/approve-test` 可实测一键审批。",
                thinkingTrace: [
                    "已配置真实 PC 网关直连模式（Wi-Fi LAN + 本机回环自动切换）。",
                    "支持调度本机 omp / Claude Code / Codex CLI / pi。"
                ],
                thinkingSeconds: 1.1,
                toolCalls: [ToolCallTrace(id: "tc-1", toolName: "gateway:ready", summary: "PC Agent Gateway 协议已就绪", status: "success", durationMs: 24)]
            )
        ]
    }

    public static func defaultSessions() -> [ChatSessionSummary] {
        [
            ChatSessionSummary(id: "s1", title: "Apple 客户端直连 Mac mini · omp", agentKind: .OMP, workspaceName: "chrome-extension", paneRef: "herdr:p_84a1", updatedAt: "刚刚", pinned: true, workspaceId: "ws-1", lastMessagePreview: "直接发送指令即可流式调度本机 omp / Claude / Codex"),
            ChatSessionSummary(id: "s2", title: "Claude Code 仓库代码审查", agentKind: .CLAUDE, workspaceName: "chrome-extension", paneRef: "herdr:p_84a1", updatedAt: "今天", pinned: false, workspaceId: "ws-1", lastMessagePreview: "随时切换到 Claude Code 执行工程分析与重构"),
            ChatSessionSummary(id: "s3", title: "Codex CLI 沙箱补丁与测试", agentKind: .CODEX, workspaceName: "codex", paneRef: "herdr:p_91c4", updatedAt: "今天", pinned: false, workspaceId: "ws-2", lastMessagePreview: "在 codex 工作区运行 Codex CLI 沙箱分析")
        ]
    }

    public static func defaultSessionMessages() -> [String: [ChatMessage]] {
        ["s1": defaultMessages(), "s2": [], "s3": []]
    }

    public static func defaultPulseStories() -> [PulseStory] {
        [
            PulseStory(
                id: "p1", category: "AI & 科技", heat: "实时同步中", delta: "LIVE", credibility: "多源实时",
                title: "点击右上角「刷新」即可从 PC 网关拉取最新全球科技、财经与热议实时流",
                bullets: [
                    "聚合 HuggingFace Papers / GitHub / HN / 金十 7×24 / 东方财富 / Binance / V2EX",
                    "支持一键将任意热点交由本机 omp / Claude / Codex 深度拆解"
                ],
                timeline: [["实时", "通过 PC 网关 /v1/pulse 实时聚合多源资讯"]],
                posPct: 62, neuPct: 24, negPct: 14, sparkPoints: [0.82, 0.70, 0.58, 0.45, 0.36, 0.24, 0.16],
                prompt: "帮我总结今天 AI 与开源工程领域的重点技术动态"
            )
        ]
    }

    public static func defaultArtworks() -> [AuroraArtwork] {
        [
            AuroraArtwork(id: "a1", title: "Obsidian Console", style: "电影摄影", ratio: "1:1", seed: 4819204, cfg: 6.5, steps: 28, prompt: "黑曜石工业质感星际控制台，冷青全息光轨切过暗色钛金属表面", kind: "obsidian"),
            AuroraArtwork(id: "a2", title: "Shibuya Rain Signal", style: "胶片暗调", ratio: "9:16", seed: 9102341, cfg: 7.0, steps: 32, prompt: "雨夜涩谷玻璃幕墙倒影，霓虹琥珀色微光与极简行人剪影", kind: "rain"),
            AuroraArtwork(id: "a3", title: "Helios Monolith", style: "瑞士海报", ratio: "4:3", seed: 3328190, cfg: 5.5, steps: 24, prompt: "极简建筑光影切片，黑白高反差混凝土斜光与几何星轨排版", kind: "monolith"),
            AuroraArtwork(id: "a4", title: "Orbital Glass OS", style: "UI 概念", ratio: "16:9", seed: 7741290, cfg: 6.0, steps: 28, prompt: "悬浮磨砂玻璃空间界面，微弱青紫折射边缘与精密切割暗黑卡片", kind: "glass")
        ]
    }

    public static func defaultMemories() -> [MemoryItem] {
        [
            MemoryItem(id: "mem1", text: "回答默认简体中文，代码标识符与类型名保持英文", updatedAt: "默认"),
            MemoryItem(id: "mem2", text: "PC 端默认优先调度 oh-my-pi (omp)、Claude Code 与 Codex CLI", updatedAt: "默认"),
            MemoryItem(id: "mem3", text: "涉及删文件或外部推送需先通过手机端一键审批确认", updatedAt: "默认")
        ]
    }

    public static func defaultQuotas() -> [QuotaMetric] {
        [
            QuotaMetric(label: "PC Agent 调用", usedLabel: "0", totalLabel: "120/天", percent: 6, accentKey: "cyan"),
            QuotaMetric(label: "DeepSearch 热脉", usedLabel: "0", totalLabel: "80/天", percent: 8, accentKey: "violet"),
            QuotaMetric(label: "Aurora 生图", usedLabel: "0", totalLabel: "100/天", percent: 6, accentKey: "emerald"),
            QuotaMetric(label: "Shell 审批放行", usedLabel: "0", totalLabel: "60/天", percent: 5, accentKey: "ember")
        ]
    }
}
