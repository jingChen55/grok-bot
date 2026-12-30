import SwiftUI

public struct ConversationsHubView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    @StateObject private var searchQuery = LocalValue("")
    @StateObject private var showWorkspaceSwitcher = LocalValue(false)

    private var filteredSessions: [ChatSessionSummary] {
        let q = searchQuery.value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.sessions.filter { sess in
            let matchProject = store.selectedProjectFilterId == nil || sess.workspaceId == store.selectedProjectFilterId
            let matchQuery = q.isEmpty
                || sess.title.lowercased().contains(q)
                || sess.lastMessagePreview.lowercased().contains(q)
                || sess.workspaceName.lowercased().contains(q)
                || sess.paneRef.lowercased().contains(q)
            return matchProject && matchQuery
        }
    }

    private var pinnedSessions: [ChatSessionSummary] { filteredSessions.filter { $0.pinned } }
    private var recentSessions: [ChatSessionSummary] { filteredSessions.filter { !$0.pinned } }
    private var activeWorkspace: PcWorkspace? {
        guard let id = store.selectedProjectFilterId else { return nil }
        return store.workspaces.first { $0.id == id }
    }
    private var quickWorkspaces: [PcWorkspace] {
        Array(store.orderedWorkspaces.prefix(4))
    }

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                searchField
                workspaceSwitcherBar

                if !pinnedSessions.isEmpty {
                    GrokSectionHeader(title: "置顶", detail: "\(pinnedSessions.count)", icon: "pin.fill", tint: p.ember)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)

                    sessionList(pinnedSessions)
                    Spacer().frame(height: 18)
                }

                if !recentSessions.isEmpty || filteredSessions.isEmpty {
                    GrokSectionHeader(
                        title: store.selectedProjectFilterId == nil ? "最近" : "项目会话",
                        detail: "\(filteredSessions.count)",
                        icon: "clock",
                        tint: p.cyan
                    )
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)

                    if filteredSessions.isEmpty {
                        emptyState
                    } else {
                        sessionList(recentSessions)
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .background(Color.clear)
        .sheet(isPresented: $showWorkspaceSwitcher.value) {
            WorkspaceSwitcherSheet(store: store, mode: .hubFilter) {
                showWorkspaceSwitcher.value = false
            }
            .environment(\.grokPalette, p)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("对话")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(p.ink1)
                    .tracking(-0.5)
                HStack(spacing: 6) {
                    GrokStatusDot(color: store.pcOnline ? p.emerald : p.rose, size: 6)
                    Text(store.selectedComputer.name.replacingOccurrences(of: ".local", with: ""))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(p.ink2)
                        .lineLimit(1)
                    Text("\(store.selectedComputer.latencyMs)ms")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(p.ink3)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(p.surface2.opacity(0.85)))
                        .overlay(Capsule().strokeBorder(p.hairline, lineWidth: 0.75))
                }
            }
            Spacer()
            HStack(spacing: 12) {
                Button {
                    store.selectTab(.voice)
                } label: {
                    Image(systemName: "waveform")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(p.violet)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.90))

                Button {
                    store.startNewChatInProject(store.selectedProjectFilterId)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text("新对话")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundColor(p.ctaFg)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8.5)
                    .background(
                        Capsule()
                            .fill(p.ctaBg)
                            .shadow(color: p.floatingShadow.opacity(0.55), radius: 8, y: 3)
                    )
                }
                .buttonStyle(GrokPressStyle(scale: 0.95))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 14)
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(p.ink3)
            TextField("搜索项目或历史对话", text: $searchQuery.value)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .foregroundColor(p.ink1)
            if !searchQuery.value.isEmpty {
                Button { searchQuery.value = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(p.ink3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.surface1.opacity(p.isDark ? 0.62 : 0.76)))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [p.specular, p.hairline, p.hairline.opacity(0.6)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                )
                .shadow(color: p.cardShadow, radius: 10, y: 4)
        )
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    private var workspaceSwitcherBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                showWorkspaceSwitcher.value = true
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: activeWorkspace == nil ? "square.stack.3d.up.fill" : "folder.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(p.cyan)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 7) {
                            Text(activeWorkspace?.name ?? "全部工作区")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(p.ink1)
                                .lineLimit(1)
                            if let ws = activeWorkspace {
                                Text(ws.gitBranch)
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(p.ink2)
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(p.surface2.opacity(p.isDark ? 0.85 : 0.72)))
                                    .overlay(Capsule().strokeBorder(p.hairline, lineWidth: 0.7))
                                    .lineLimit(1)
                            }
                        }
                        Text(activeWorkspaceSubtitle)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(p.ink3)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 5) {
                        Text("切换工作区")
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundColor(p.ink2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .grokGlassCapsule(fill: p.surface2, border: p.hairlineStrong)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(p.surface1.opacity(p.isDark ? 0.84 : 0.94))
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(p.hairline, lineWidth: 0.85)
                        )
                        .shadow(color: p.cardShadow, radius: 8, y: 3)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(GrokPressStyle(scale: 0.995, opacity: 0.88))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    quickWorkspaceChip(title: "全部", selected: store.selectedProjectFilterId == nil) {
                        store.selectedProjectFilterId = nil
                    }
                    ForEach(quickWorkspaces) { ws in
                        let selected = store.selectedProjectFilterId == ws.id
                        quickWorkspaceChip(title: ws.name, selected: selected) {
                            store.selectedProjectFilterId = selected ? nil : ws.id
                            store.markWorkspaceUsed(ws.id)
                            store.scheduleSave()
                        }
                    }
                    Button {
                        showWorkspaceSwitcher.value = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("管理")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundColor(p.cyan)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .grokGlassCapsule(fill: p.cyanSoft, border: p.cyan.opacity(0.25))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.94))
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(.bottom, 16)
    }

    private var activeWorkspaceSubtitle: String {
        if let ws = activeWorkspace {
            return "\(abbreviatedWorkspacePath(ws.path)) · \(filteredSessions.count) 个会话"
        }
        return "\(store.sessions.count) 个会话 · \(store.workspaces.count) 个工作区"
    }

    private func quickWorkspaceChip(
        title: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(selected ? p.ctaFg : p.ink2)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(selected ? p.ctaBg : p.surface1.opacity(p.isDark ? 0.72 : 0.92)))
                .overlay(Capsule().strokeBorder(selected ? p.specular.opacity(0.35) : p.hairline, lineWidth: 0.75))
        }
        .buttonStyle(GrokPressStyle(scale: 0.95))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 28, weight: .medium))
                .foregroundColor(p.ink3)
            VStack(spacing: 3) {
                Text("当前筛选下还没有对话")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(p.ink1)
                Text("从任意工作区项目开始新会话")
                    .font(.system(size: 12))
                    .foregroundColor(p.ink3)
            }
            Button {
                store.startNewChatInProject(store.selectedProjectFilterId)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11.5, weight: .bold))
                    Text("新建一条对话")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(p.ctaFg)
                .padding(.horizontal, 15)
                .padding(.vertical, 9)
                .background(Capsule().fill(p.ctaBg))
            }
            .buttonStyle(GrokPressStyle(scale: 0.95))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .grokPanel(cornerRadius: 20, fill: p.surface1.opacity(0.75), shadow: 10)
        .padding(.horizontal, 20)
    }

    private func sessionList(_ sessions: [ChatSessionSummary]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(sessions.enumerated()), id: \.element.id) { idx, sess in
                if idx > 0 {
                    GrokHairline()
                        .padding(.leading, 68)
                }
                sessionRow(sess)
            }
        }
    }

    @ViewBuilder
    private func sessionRow(_ sess: ChatSessionSummary) -> some View {
        let accent = p.agentAccent(for: sess.agentKind)
        Button {
            store.selectSession(sess)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                GrokAgentAvatar(kind: sess.agentKind, size: 36)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(sess.title)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(p.ink1)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        HStack(spacing: 4) {
                            if sess.pinned {
                                Image(systemName: "pin.fill")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(p.ember)
                            }
                            Text(sess.updatedAt)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(p.ink3)
                        }
                    }

                    Text(sess.lastMessagePreview)
                        .font(.system(size: 12.5))
                        .foregroundColor(p.ink2)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(sess.workspaceName)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(p.ink3)
                            .lineLimit(1)
                        Text("·")
                            .font(.system(size: 10))
                            .foregroundColor(p.ink3.opacity(0.6))
                        Text(sess.paneRef)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(accent)
                            .lineLimit(1)

                        if sess.pendingApprovals > 0 {
                            GrokPill(text: "\(sess.pendingApprovals) 待授权", tint: p.ember, icon: "lock.fill")
                        }
                        Spacer(minLength: 2)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(p.ink3.opacity(0.55))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(GrokPressStyle(scale: 0.99, opacity: 0.72))
    }
}
