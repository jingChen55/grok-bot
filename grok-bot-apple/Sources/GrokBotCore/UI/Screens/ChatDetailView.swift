import SwiftUI
import UniformTypeIdentifiers

public struct ChatDetailView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    @StateObject private var showAgentSheet = LocalValue(false)
    @StateObject private var showFileImporter = LocalValue(false)

    public var body: some View {
        VStack(spacing: 0) {
            // 1. Clean 4-element Top Header
            HStack {
                Button {
                    store.inChatDetail = false
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(p.ink1)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    showAgentSheet.value = true
                } label: {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(store.pcOnline ? p.emerald : p.rose)
                            .frame(width: 7, height: 7)
                        Text(store.selectedAgent.displayName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(p.ink1)
                            .lineLimit(1)
                        Text("\(store.selectedComputer.latencyMs)ms")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(p.cyan)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(p.ink3)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(p.surface2))
                    .overlay(Capsule().stroke(p.hairlineStrong, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 4) {
                    Button {
                        store.ghostMode.toggle()
                        store.showToast(store.ghostMode ? "已开启无痕临时会话" : "已关闭无痕模式")
                    } label: {
                        Image(systemName: "eye.slash")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(store.ghostMode ? p.violet : p.ink2)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.startNewChatInProject(nil)
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(p.ink1)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(p.bg)

            Divider().background(p.hairline)

            // 2. Subtle PC Context Micro-Strip
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: "laptopcomputer")
                        .font(.system(size: 11))
                        .foregroundColor(p.ink3)
                    Text("\(store.selectedComputer.name) · \(store.selectedWorkspace.name) · \(store.selectedWorkspace.paneRef)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(p.ink3)
                        .lineLimit(1)
                }
                Spacer()
                Text(store.connectionConfig.transportMode.label)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(p.cyan)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)

            // 3. Messages or Cold Start
            if store.messages.isEmpty {
                coldStartView
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            ForEach(store.messages) { msg in
                                ChatMessageRow(
                                    message: msg,
                                    linkedApproval: msg.pendingApprovalId.flatMap { id in
                                        store.approvals.first { $0.id == id }
                                    },
                                    isSpeaking: store.speakingMessageId == msg.id,
                                    onOpenApproval: { store.activeApprovalSheetId = $0 },
                                    onExpandCanvas: { store.activeCodeCanvas = $0 },
                                    onToggleTTS: { store.toggleReadAloud(message: msg) },
                                    onFork: { store.sendMessage(overridePrompt: "基于上一条回复继续深入分析并给出落地步骤") },
                                    onShare: { store.activeShareMessage = msg },
                                    onToast: { store.showToast($0) }
                                )
                                .id(msg.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }
                    .onChange(of: store.messages.count) { _, _ in
                        if let lastId = store.messages.last?.id {
                            withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                        }
                    }
                }
            }

            // 4. Slash Command Popup
            if store.inputText.hasPrefix("/") {
                slashPopup
            }

            // 5. Composer Dock
            composerDock
        }
        .background(p.bg)
        .sheet(isPresented: $showAgentSheet.value) {
            AgentWorkspacePickerSheet(store: store) { showAgentSheet.value = false }
                .environment(\.grokPalette, p)
        }
        .fileImporter(
            isPresented: $showFileImporter.value,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let name = url.lastPathComponent
                if let text = try? String(contentsOf: url, encoding: .utf8), !text.isEmpty {
                    let snippet = String(text.prefix(1200))
                    store.attachments.append("\(name)\n```\n\(snippet)\n```")
                } else {
                    store.attachments.append(name)
                }
                store.showToast("已挂载文件：\(name)")
            }
        }
    }

    private var coldStartView: some View {
        ScrollView {
            VStack(spacing: 14) {
                Spacer().frame(height: 28)
                Image(systemName: "terminal")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundColor(p.ink1)
                Text("直连 PC 端智能体 · Herdr / 插件")
                    .font(.system(size: 17.5, weight: .bold))
                    .foregroundColor(p.ink1)
                Text("\(store.selectedAgent.displayName) · \(store.selectedWorkspace.paneRef)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(p.ink2)

                let quickCards: [(String, String, String)] = [
                    ("oh-my-pi (omp)", "用 omp 审查当前仓库并跑单测（推送前发手机审批）", "omp-main"),
                    ("Claude Code", "用 Claude Code 总结当前仓库架构与关键文件", "claude-code"),
                    ("Codex CLI", "用 Codex 检查 Git diff 并给出最小修复建议", "codex-cli")
                ]

                VStack(spacing: 10) {
                    ForEach(quickCards, id: \.0) { title, prompt, agentId in
                        Button {
                            store.selectAgent(agentId)
                            store.sendMessage(overridePrompt: prompt)
                        } label: {
                            ObsidianCard(cornerRadius: 16) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(title)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(p.cyan)
                                    Text(prompt)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(p.ink1)
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var slashPopup: some View {
        let commands: [(String, String)] = [
            ("/omp", "切换到 PC 端 oh-my-pi (omp)"),
            ("/claude", "切换到 PC 端 Claude Code"),
            ("/codex", "切换到 PC 端 Codex CLI"),
            ("/pi", "切换到 PC 端 pi Coding Agent"),
            ("/approve-test", "触发高风险 Shell 审批与通知")
        ]
        return ObsidianCard(cornerRadius: 16, borderColor: p.hairlineStrong) {
            VStack(spacing: 4) {
                ForEach(commands, id: \.0) { cmd, desc in
                    Button {
                        switch cmd {
                        case "/omp": store.selectAgent("omp-main"); store.inputText = ""
                        case "/claude": store.selectAgent("claude-code"); store.inputText = ""
                        case "/codex": store.selectAgent("codex-cli"); store.inputText = ""
                        case "/pi": store.selectAgent("pi-core"); store.inputText = ""
                        default: store.sendMessage(overridePrompt: "请用当前 Agent 构建工程并 git push，执行前发审批给我")
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Text(cmd)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(p.cyan)
                            Text(desc)
                                .font(.system(size: 12))
                                .foregroundColor(p.ink2)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 10).fill(p.surface2))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private var composerDock: some View {
        let hasText = !store.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: 8) {
            if !store.attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(store.attachments.enumerated()), id: \.offset) { idx, item in
                            HStack(spacing: 6) {
                                Text(item.components(separatedBy: "\n").first ?? item)
                                    .font(.system(size: 11))
                                    .foregroundColor(p.ink1)
                                    .lineLimit(1)
                                Button { store.attachments.remove(at: idx) } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(p.ink3)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 8).fill(p.surface2))
                        }
                    }
                }
            }

            TextField("发指令给 \(store.selectedAgent.displayName)，或输入 / 切 omp·claude·codex...", text: $store.inputText, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .font(.system(size: 14))
                .foregroundColor(p.ink1)
                .onSubmit {
                    if hasText && !store.isStreaming { store.sendMessage() }
                }

            HStack {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Button { showFileImporter.value = true } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(p.ink2)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)

                        capabilityChip(icon: "terminal", label: "指令", active: store.inputText.hasPrefix("/"), color: p.cyan) {
                            store.inputText = store.inputText.hasPrefix("/") ? "" : "/"
                        }
                        capabilityChip(icon: "sparkles", label: "Think", active: store.thinkingEnabled, color: p.violet) {
                            store.thinkingEnabled.toggle()
                            store.scheduleSave()
                        }
                        capabilityChip(icon: "globe", label: "DeepSearch", active: store.deepSearchEnabled, color: p.cyan) {
                            store.deepSearchEnabled.toggle()
                            store.scheduleSave()
                        }
                    }
                }

                Button {
                    if store.isStreaming {
                        store.stopStreaming()
                    } else if hasText {
                        store.sendMessage()
                    } else {
                        store.selectTab(.voice)
                    }
                } label: {
                    Image(systemName: store.isStreaming ? "stop.fill" : (hasText ? "arrow.up" : "waveform"))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(p.ctaFg)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(p.ctaBg))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(p.surface1))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(p.hairlineStrong, lineWidth: 1))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func capabilityChip(icon: String, label: String, active: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                Text(label)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundColor(active ? color : p.ink2)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(active ? color.opacity(0.14) : Color.clear))
            .overlay(Capsule().stroke(active ? color.opacity(0.42) : p.hairline, lineWidth: 0.75))
        }
        .buttonStyle(.plain)
    }
}

private struct ChatMessageRow: View {
    @Environment(\.grokPalette) private var p
    let message: ChatMessage
    let linkedApproval: ApprovalRequest?
    let isSpeaking: Bool
    let onOpenApproval: (String) -> Void
    let onExpandCanvas: (CodeArtifact) -> Void
    let onToggleTTS: () -> Void
    let onFork: () -> Void
    let onShare: () -> Void
    let onToast: (String) -> Void

    @StateObject private var copied = LocalValue(false)
    @StateObject private var vote = LocalValue(0)

    var body: some View {
        if message.isUser {
            VStack(alignment: .trailing, spacing: 4) {
                HStack {
                    Spacer(minLength: 48)
                    Text(message.content)
                        .font(.system(size: 14.5))
                        .foregroundColor(p.ink1)
                        .lineSpacing(4)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(p.userBubble))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(p.hairline, lineWidth: 0.75))
                }
                Text(message.timestamp)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(p.ink3)
            }
        } else {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(p.agentAccent(for: message.agentKind))
                            .frame(width: 7, height: 7)
                        Text(message.agentName)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(p.ink1)
                        if !message.paneRef.isEmpty {
                            Text("· \(message.paneRef)")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(p.ink3)
                        }
                    }
                    Spacer()
                    Text(message.timestamp)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(p.ink3)
                }

                ThinkingAccordionView(steps: message.thinkingTrace, durationSec: message.thinkingSeconds, isStreaming: message.isStreaming)
                ToolCallsTrayView(traces: message.toolCalls)

                if let apr = linkedApproval {
                    let tint: Color = apr.status == .PENDING ? p.ember : (apr.status == .APPROVED ? p.emerald : p.rose)
                    Button { onOpenApproval(apr.id) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(apr.status == .PENDING ? "PC 端已暂停 · 等待审批放行" : (apr.status == .APPROVED ? "已授权执行" : "已拒绝拦截"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(tint)
                                Text(apr.commandPreview)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(p.ink1)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if apr.status == .PENDING {
                                Text("去审批")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(p.ctaFg)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(RoundedRectangle(cornerRadius: 9).fill(p.ctaBg))
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(tint.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(tint.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                if !message.content.isEmpty {
                    RichMarkdownView(text: message.content)
                } else if message.isStreaming {
                    ProgressView().scaleEffect(0.75)
                }

                if let art = message.codeArtifact {
                    CodeArtifactCardView(artifact: art, onExpandCanvas: onExpandCanvas) {
                        onToast("已复制源码")
                    }
                }

                // Minimal 7-Icon Outline Action Bar
                if !message.isStreaming {
                    HStack(spacing: 14) {
                        actionBtn(icon: copied.value ? "checkmark" : "doc.on.doc", tint: copied.value ? p.emerald : p.ink2) {
                            AppleClipboard.copy(message.content)
                            copied.value = true
                            onToast("已复制全文")
                        }
                        actionBtn(icon: "hand.thumbsup", tint: vote.value == 1 ? p.cyan : p.ink2) {
                            vote.value = vote.value == 1 ? 0 : 1
                            if vote.value == 1 { onToast("已反馈有帮助") }
                        }
                        actionBtn(icon: "hand.thumbsdown", tint: vote.value == -1 ? p.rose : p.ink2) {
                            vote.value = vote.value == -1 ? 0 : -1
                            if vote.value == -1 { onToast("已记录反馈") }
                        }
                        actionBtn(icon: "speaker.wave.2", tint: isSpeaking ? p.cyan : p.ink2, action: onToggleTTS)
                        actionBtn(icon: "arrow.triangle.branch", tint: p.ink2, action: onFork)
                        actionBtn(icon: "arrowshape.turn.up.right", tint: p.ink2, action: onShare)
                        Menu {
                            Button("导出极简情报卡", action: onShare)
                            Button("复制 Markdown 原文") {
                                AppleClipboard.copy(message.content)
                                onToast("已复制 Markdown 原文")
                            }
                            Button("从此分支追问", action: onFork)
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(p.ink2)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    @ViewBuilder
    private func actionBtn(icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(tint.opacity(0.9))
        }
        .buttonStyle(.plain)
    }
}

private struct AgentWorkspacePickerSheet: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    let onDismiss: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("选择 PC 端智能体与工作区")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(p.ink1)
                    Spacer()
                    Button("完成", action: onDismiss).foregroundColor(p.cyan)
                }
                ForEach(store.agents) { ag in
                    let sel = ag.id == store.selectedAgentId
                    Button {
                        store.selectAgent(ag.id)
                        onDismiss()
                    } label: {
                        ObsidianCard(cornerRadius: 16, borderColor: sel ? p.ink1 : p.hairline, backgroundColor: sel ? p.surface2 : p.surface1) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(ag.displayName)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(p.ink1)
                                        AgentKindBadge(kind: ag.kind)
                                    }
                                    Text("\(ag.runtime) · \(ag.model) · \(ag.cliVersion)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(p.ink2)
                                }
                                Spacer()
                                if sel {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(p.emerald)
                                }
                            }
                            .padding(14)
                        }
                    }
                    .buttonStyle(.plain)
                }

                Text("PC 工作区")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(p.ink2)
                    .padding(.top, 6)

                ForEach(store.workspaces) { ws in
                    let sel = ws.id == store.selectedWorkspaceId
                    Button {
                        store.selectWorkspace(ws.id)
                        onDismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(ws.name) (\(ws.gitBranch)) · \(ws.paneRef)")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(p.ink1)
                                Text(ws.path)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(p.ink3)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if sel { Image(systemName: "checkmark").foregroundColor(p.cyan) }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(sel ? p.surface2 : p.surface1))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(sel ? p.cyan : p.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .background(p.bg)
    }
}
