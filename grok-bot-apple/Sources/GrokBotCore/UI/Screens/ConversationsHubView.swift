import SwiftUI

public struct ConversationsHubView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    @StateObject private var searchQuery = LocalValue("")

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

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                searchField
                projectRail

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
            HStack(spacing: 8) {
                Button {
                    store.selectTab(.voice)
                } label: {
                    Image(systemName: "waveform")
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(p.violet)
                        .frame(width: 38, height: 38)
                        .grokGlassCapsule(fill: p.surface2, shadow: true)
                }
                .buttonStyle(GrokPressStyle(scale: 0.93))

                Button {
                    store.startNewChatInProject(store.selectedProjectFilterId)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 13, weight: .semibold))
                        Text("新对话")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(p.ctaFg)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(p.ctaBg)
                            .overlay(
                                Capsule().strokeBorder(p.specular, lineWidth: 0.75)
                            )
                            .shadow(color: p.floatingShadow, radius: 12, y: 5)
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
        .padding(.bottom, 18)
    }

    private var projectRail: some View {
        VStack(alignment: .leading, spacing: 9) {
            GrokSectionHeader(title: "工作区项目", detail: "\(store.workspaces.count + 1)", icon: "folder.fill", tint: p.cyan)
                .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    let allSelected = store.selectedProjectFilterId == nil
                    Button { store.selectedProjectFilterId = nil } label: {
                        projectCard(
                            title: "全部",
                            subtitle: "\(store.sessions.count) 个会话",
                            icon: "square.stack.3d.up.fill",
                            selected: allSelected
                        )
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.97))

                    ForEach(store.workspaces) { ws in
                        let selected = store.selectedProjectFilterId == ws.id
                        let count = store.sessions.filter { $0.workspaceId == ws.id }.count
                        HStack(spacing: 10) {
                            Button {
                                store.selectedProjectFilterId = selected ? nil : ws.id
                            } label: {
                                projectCard(
                                    title: ws.name,
                                    subtitle: "\(ws.gitBranch)  ·  \(count)",
                                    icon: "folder.fill",
                                    selected: selected
                                )
                            }
                            .buttonStyle(GrokPressStyle(scale: 0.97))

                            Button {
                                store.startNewChatInProject(ws.id)
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(selected ? p.ctaFg : p.cyan)
                                    .frame(width: 26, height: 26)
                                    .background(Circle().fill(selected ? p.ctaFg.opacity(0.18) : p.cyan.opacity(0.12)))
                                    .overlay(Circle().strokeBorder(selected ? p.specular : p.cyan.opacity(0.22), lineWidth: 0.75))
                            }
                            .buttonStyle(GrokPressStyle(scale: 0.9))
                            .padding(.trailing, 12)
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(selected ? p.ctaBg : p.surface1)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(selected ? p.specular : p.hairline, lineWidth: 0.9)
                                )
                                .shadow(color: p.cardShadow, radius: selected ? 12 : 6, y: 4)
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
            .padding(.bottom, 16)
        }
    }

    private func projectCard(title: String, subtitle: String, icon: String, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(selected ? p.ctaFg : p.cyan)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(selected ? p.ctaFg : p.ink1)
                    .lineLimit(1)
            }
            Text(subtitle)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(selected ? p.ctaFg.opacity(0.75) : p.ink3)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 24, weight: .medium))
                .foregroundColor(p.cyan)
                .grokIconTile(tint: p.cyan, size: 50, radius: 16)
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
        VStack(spacing: 10) {
            ForEach(sessions) { sess in
                sessionRow(sess)
            }
        }
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private func sessionRow(_ sess: ChatSessionSummary) -> some View {
        let accent = p.agentAccent(for: sess.agentKind)
        Button {
            store.selectSession(sess)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                GrokAgentAvatar(kind: sess.agentKind, size: 38)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 5) {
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

                    HStack(spacing: 7) {
                        HStack(spacing: 4) {
                            Image(systemName: "folder")
                                .font(.system(size: 9, weight: .semibold))
                            Text(sess.workspaceName)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .lineLimit(1)
                        }
                        .foregroundColor(p.ink3)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(p.surface2.opacity(p.isDark ? 0.7 : 0.9)))

                        Text(sess.paneRef)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(accent.opacity(0.10)))

                        if sess.pendingApprovals > 0 {
                            GrokPill(text: "\(sess.pendingApprovals) 待授权", tint: p.ember, icon: "lock.fill")
                        }
                        Spacer(minLength: 2)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(p.ink3.opacity(0.75))
                    }
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .grokPanel(cornerRadius: 17, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.94), shadow: 9)
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(GrokPressStyle(scale: 0.982))
    }
}
