import SwiftUI
import UniformTypeIdentifiers

public struct ChatDetailView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    @StateObject private var showAgentSheet = LocalValue(false)
    @StateObject private var showWorkspaceSwitcher = LocalValue(false)
    @StateObject private var showFileImporter = LocalValue(false)

    public var body: some View {
        VStack(spacing: 0) {
            chatHeader
            contextStrip

            if store.messages.isEmpty {
                coldStartView
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 24) {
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
                        .padding(.horizontal, 18)
                        .padding(.vertical, 18)
                    }
                    .onChange(of: store.messages.count) { _, _ in
                        if let lastId = store.messages.last?.id {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.88)) {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                }
            }

            if store.inputText.hasPrefix("/") {
                slashPopup
            }

            composerDock
        }
        .background(Color.clear)
        .sheet(isPresented: $showAgentSheet.value) {
            AgentWorkspacePickerSheet(
                store: store,
                onDismiss: { showAgentSheet.value = false },
                onManageWorkspaces: {
                    showAgentSheet.value = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 420_000_000)
                        showWorkspaceSwitcher.value = true
                    }
                }
            )
            .environment(\.grokPalette, p)
        }
        .sheet(isPresented: $showWorkspaceSwitcher.value) {
            WorkspaceSwitcherSheet(store: store, mode: .chatActive) {
                showWorkspaceSwitcher.value = false
            }
                .environment(\.grokPalette, p)
        }
        .fileImporter(
            isPresented: $showFileImporter.value,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let accessed = url.startAccessingSecurityScopedResource()
                let name = url.lastPathComponent
                DispatchQueue.global(qos: .userInitiated).async {
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    var snippet: String? = nil
                    if let fh = try? FileHandle(forReadingFrom: url) {
                        defer { try? fh.close() }
                        if let data = try? fh.read(upToCount: 48 * 1024), !data.isEmpty,
                           let text = String(data: data, encoding: .utf8), !text.isEmpty {
                            snippet = String(text.prefix(1200))
                        }
                    }
                    DispatchQueue.main.async {
                        if let snippet {
                            store.attachments.append("\(name)\n```\n\(snippet)\n```")
                        } else {
                            store.attachments.append(name)
                        }
                        store.showToast("已挂载文件：\(name)")
                    }
                }
            }
        }
    }

    private var chatHeader: some View {
        HStack(spacing: 10) {
            Button {
                store.inChatDetail = false
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(p.ink1)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(GrokPressStyle(scale: 0.90))

            Spacer()

            Button {
                showAgentSheet.value = true
            } label: {
                HStack(spacing: 7) {
                    GrokAgentAvatar(kind: store.selectedAgent.kind, size: 22)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(store.selectedAgent.displayName)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(p.ink1)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Circle()
                                .fill(store.pcOnline ? p.emerald : p.rose)
                                .frame(width: 4.5, height: 4.5)
                            Text("\(store.selectedComputer.latencyMs)ms")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(p.ink3)
                        }
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(p.ink3)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .grokGlassCapsule(fill: p.surface1)
            }
            .buttonStyle(GrokPressStyle(scale: 0.96))

            Spacer()

            HStack(spacing: 6) {
                Button {
                    store.ghostMode.toggle()
                    store.showToast(store.ghostMode ? "已开启无痕临时会话" : "已关闭无痕模式")
                } label: {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(store.ghostMode ? p.violet : p.ink2)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.90))

                Button {
                    store.startNewChatInProject(nil)
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(p.ink1)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.90))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial.opacity(0.92))
    }

    private var contextStrip: some View {
        HStack(spacing: 8) {
            Button {
                showWorkspaceSwitcher.value = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "laptopcomputer")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(p.ink3)
                    Text("\(store.selectedComputer.name) · \(store.selectedWorkspace.name) (\(store.selectedWorkspace.gitBranch)) · \(store.selectedWorkspace.paneRef)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink3)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(p.cyan)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(GrokPressStyle(scale: 0.98, opacity: 0.80))
            .accessibilityLabel("切换工作区")
            Spacer(minLength: 6)
            Text(store.connectionConfig.transportMode.label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(p.cyan)
                .padding(.horizontal, 6)
                .padding(.vertical, 2.5)
                .background(Capsule().fill(p.cyan.opacity(0.11)))
                .overlay(Capsule().strokeBorder(p.cyan.opacity(0.20), lineWidth: 0.75))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(p.surface1.opacity(p.isDark ? 0.46 : 0.62))
        .overlay(alignment: .bottom) { GrokHairline() }
    }

    private var coldStartView: some View {
        ScrollView {
            VStack(spacing: 14) {
                Spacer().frame(height: 20)
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [p.cyan.opacity(0.20), p.violet.opacity(0.08), .clear],
                                center: .center,
                                startRadius: 4,
                                endRadius: 44
                            )
                        )
                        .frame(width: 84, height: 84)
                    Image(systemName: "terminal")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(p.cyan)
                }
                VStack(spacing: 4) {
                    Text("直连 PC 端智能体 · Herdr / 插件")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(p.ink1)
                    Text("\(store.selectedAgent.displayName) · \(store.selectedWorkspace.paneRef)")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink2)
                }

                let quickCards: [(String, String, String, String)] = [
                    ("oh-my-pi (omp)", "用 omp 审查当前仓库并跑单测（推送前发手机审批）", "omp-main", "terminal.fill"),
                    ("Claude Code", "用 Claude Code 总结当前仓库架构与关键文件", "claude-code", "sparkles"),
                    ("Codex CLI", "用 Codex 检查 Git diff 并给出最小修复建议", "codex-cli", "chevron.left.forwardslash.chevron.right")
                ]

                VStack(spacing: 10) {
                    ForEach(quickCards, id: \.0) { title, prompt, agentId, icon in
                        Button {
                            store.selectAgent(agentId)
                            store.sendMessage(overridePrompt: prompt)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: icon)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(p.cyan)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(p.cyan)
                                    Text(prompt)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(p.ink1)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(p.ink3)
                            }
                            .padding(13)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .grokPanel(cornerRadius: 16, fill: p.surface1.opacity(0.92), shadow: 9)
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.98))
                    }
                }
                .padding(.top, 8)
                .padding(.horizontal, 20)
            }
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
        return VStack(spacing: 3) {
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
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(p.cyan)
                            .frame(width: 90, alignment: .leading)
                        Text(desc)
                            .font(.system(size: 12))
                            .foregroundColor(p.ink2)
                        Spacer()
                        Image(systemName: "return")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(p.ink3)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(p.surface2.opacity(0.72))
                    )
                }
                .buttonStyle(GrokPressStyle(scale: 0.98))
            }
        }
        .padding(7)
        .grokPanel(cornerRadius: 16, fill: p.surface1.opacity(0.96), shadow: 12)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private var composerDock: some View {
        let hasText = !store.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: 9) {
            if !store.attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(store.attachments.enumerated()), id: \.offset) { idx, item in
                            HStack(spacing: 6) {
                                Image(systemName: "paperclip")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(p.cyan)
                                Text(item.components(separatedBy: "\n").first ?? item)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(p.ink1)
                                    .lineLimit(1)
                                Button { store.attachments.remove(at: idx) } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(p.ink3)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(p.surface2))
                            .overlay(Capsule().strokeBorder(p.hairline, lineWidth: 0.75))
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

            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Button { showFileImporter.value = true } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(p.ink2)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(p.surface2))
                                .overlay(Circle().strokeBorder(p.hairline, lineWidth: 0.75))
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.9))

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
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(hasText || store.isStreaming ? p.ctaFg : p.ink1)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle()
                                .fill(
                                    hasText || store.isStreaming
                                        ? AnyShapeStyle(p.ctaBg)
                                        : AnyShapeStyle(p.cyan.opacity(0.16))
                                )
                        )
                        .overlay(
                            Circle().strokeBorder(
                                hasText || store.isStreaming ? p.specular : p.cyan.opacity(0.32),
                                lineWidth: 0.9
                            )
                        )
                        .shadow(
                            color: hasText || store.isStreaming ? p.floatingShadow : p.cyan.opacity(0.14),
                            radius: 10,
                            y: 4
                        )
                }
                .buttonStyle(GrokPressStyle(scale: 0.9))
                .animation(.spring(response: 0.3, dampingFraction: 0.78), value: hasText)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(p.surface1.opacity(p.isDark ? 0.86 : 0.94))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [p.specular, p.hairlineStrong, p.hairline.opacity(0.65)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.85
                        )
                )
                .shadow(color: p.floatingShadow, radius: 10, y: 4)
        )
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func capabilityChip(icon: String, label: String, active: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(label)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundColor(active ? color : p.ink2)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Capsule().fill(active ? color.opacity(0.14) : p.surface2.opacity(0.66)))
            .overlay(Capsule().strokeBorder(active ? color.opacity(0.42) : p.hairline, lineWidth: 0.75))
        }
        .buttonStyle(GrokPressStyle(scale: 0.94))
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
            userBubble
        } else {
            assistantBubble
        }
    }

    private var userBubble: some View {
        VStack(alignment: .trailing, spacing: 5) {
            HStack {
                Spacer(minLength: 46)
                Text(message.content)
                    .font(.system(size: 14.5))
                    .foregroundColor(p.ink1)
                    .lineSpacing(4)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .background(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 20,
                            bottomLeadingRadius: 20,
                            bottomTrailingRadius: 6,
                            topTrailingRadius: 20,
                            style: .continuous
                        )
                        .fill(
                            LinearGradient(
                                colors: [p.userBubble, p.userBubble.opacity(0.86)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    )
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 20,
                            bottomLeadingRadius: 20,
                            bottomTrailingRadius: 6,
                            topTrailingRadius: 20,
                            style: .continuous
                        )
                        .strokeBorder(
                            LinearGradient(
                                colors: [p.specular, p.hairlineStrong],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                    )
                    .shadow(color: p.cardShadow, radius: 8, y: 4)
            }
            Text(message.timestamp)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundColor(p.ink3)
                .padding(.trailing, 4)
        }
    }

    private var assistantBubble: some View {
        let accent = p.agentAccent(for: message.agentKind)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                GrokAgentAvatar(kind: message.agentKind, size: 26)
                VStack(alignment: .leading, spacing: 0) {
                    Text(message.agentName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(p.ink1)
                    if !message.paneRef.isEmpty {
                        Text(message.paneRef)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(p.ink3)
                    }
                }
                Spacer()
                if message.isStreaming {
                    HStack(spacing: 4) {
                        Circle().fill(accent).frame(width: 5, height: 5)
                        Text("生成中")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(accent)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(accent.opacity(0.12)))
                } else {
                    Text(message.timestamp)
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink3)
                }
            }

            ThinkingAccordionView(steps: message.thinkingTrace, durationSec: message.thinkingSeconds, isStreaming: message.isStreaming)
            ToolCallsTrayView(traces: message.toolCalls)

            if let apr = linkedApproval {
                approvalStrip(apr)
            }

            if !message.content.isEmpty {
                RichMarkdownView(text: message.content)
                    .padding(.vertical, 1)
            } else if message.isStreaming {
                HStack(spacing: 7) {
                    ProgressView().scaleEffect(0.7)
                    Text("正在从 PC 端流式接收...")
                        .font(.system(size: 11.5))
                        .foregroundColor(p.ink3)
                }
                .padding(.vertical, 2)
            }

            if let art = message.codeArtifact {
                CodeArtifactCardView(artifact: art, onExpandCanvas: onExpandCanvas) {
                    onToast("已复制源码")
                }
            }

            if !message.isStreaming {
                HStack(spacing: 16) {
                    actionBtn(icon: copied.value ? "checkmark" : "doc.on.doc", tint: copied.value ? p.emerald : p.ink3, label: copied.value ? "已复制" : nil) {
                        AppleClipboard.copy(message.content)
                        copied.value = true
                        onToast("已复制全文")
                    }
                    actionBtn(icon: "hand.thumbsup", tint: vote.value == 1 ? p.cyan : p.ink3) {
                        vote.value = vote.value == 1 ? 0 : 1
                        if vote.value == 1 { onToast("已反馈有帮助") }
                    }
                    actionBtn(icon: "hand.thumbsdown", tint: vote.value == -1 ? p.rose : p.ink3) {
                        vote.value = vote.value == -1 ? 0 : -1
                        if vote.value == -1 { onToast("已记录反馈") }
                    }
                    actionBtn(icon: "speaker.wave.2", tint: isSpeaking ? p.cyan : p.ink3, action: onToggleTTS)
                    actionBtn(icon: "arrow.triangle.branch", tint: p.ink3, action: onFork)
                    actionBtn(icon: "arrowshape.turn.up.right", tint: p.ink3, action: onShare)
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
                            .foregroundColor(p.ink3)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func approvalStrip(_ apr: ApprovalRequest) -> some View {
        let tint: Color = apr.status == .PENDING ? p.ember : (apr.status == .APPROVED ? p.emerald : p.rose)
        Button { onOpenApproval(apr.id) } label: {
            HStack(spacing: 10) {
                Image(systemName: apr.status == .PENDING ? "lock.shield.fill" : (apr.status == .APPROVED ? "checkmark.shield.fill" : "xmark.shield.fill"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(apr.status == .PENDING ? "PC 端已暂停 · 等待审批放行" : (apr.status == .APPROVED ? "已授权执行" : "已拒绝拦截"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(tint)
                    Text(apr.commandPreview)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink1)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if apr.status == .PENDING {
                    Text("去审批")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(p.ctaFg)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(p.ctaBg))
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(tint.opacity(0.7))
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(p.isDark ? 0.10 : 0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(tint.opacity(0.38), lineWidth: 0.9)
            )
        }
        .buttonStyle(GrokPressStyle(scale: 0.98))
    }

    @ViewBuilder
    private func actionBtn(icon: String, tint: Color, label: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3.5) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                if let label {
                    Text(label)
                        .font(.system(size: 10.5, weight: .semibold))
                }
            }
            .foregroundColor(tint)
        }
        .buttonStyle(GrokPressStyle(scale: 0.9))
    }
}

private struct AgentWorkspacePickerSheet: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    let onDismiss: () -> Void
    let onManageWorkspaces: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("选择 PC 端智能体")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(p.ink1)
                        Text("切换当前会话使用的智能体运行时")
                            .font(.system(size: 11.5))
                            .foregroundColor(p.ink3)
                    }
                    Spacer()
                    Button("完成", action: onDismiss)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.cyan)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .grokGlassCapsule(fill: p.surface2)
                }
                .padding(.bottom, 2)

                ForEach(store.agents) { ag in
                    let sel = ag.id == store.selectedAgentId
                    Button {
                        store.selectAgent(ag.id)
                        onDismiss()
                    } label: {
                        HStack(spacing: 11) {
                            GrokAgentAvatar(kind: ag.kind, size: 34)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 7) {
                                    Text(ag.displayName)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(p.ink1)
                                    AgentKindBadge(kind: ag.kind)
                                }
                                Text("\(ag.runtime) · \(ag.model) · \(ag.cliVersion)")
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(p.ink2)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: sel ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 17))
                                .foregroundColor(sel ? p.cyan : p.hairlineStrong)
                        }
                        .padding(13)
                        .grokPanel(
                            cornerRadius: 16,
                            fill: sel ? p.cyan.opacity(p.isDark ? 0.10 : 0.06) : p.surface1,
                            border: sel ? p.cyan.opacity(0.45) : nil,
                            shadow: sel ? 9 : 5
                        )
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.98))
                }

                Button(action: onManageWorkspaces) {
                    HStack(spacing: 10) {
                        Image(systemName: "folder")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(p.cyan)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("管理或切换工作区...")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(p.ink1)
                            Text("\(store.selectedWorkspace.name) · \(abbreviatedWorkspacePath(store.selectedWorkspace.path)) · 共 \(store.workspaces.count) 个")
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(p.ink3)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(p.ink3)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(p.surface1.opacity(p.isDark ? 0.50 : 0.64))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(p.hairline, lineWidth: 0.8)
                            )
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.98))
                .padding(.top, 6)
            }
            .padding(20)
        }
        .background(
            ZStack {
                GrokAmbientBackground(accent: p.cyan, secondary: p.violet)
                p.bg.opacity(0.55)
            }
        )
    }
}
