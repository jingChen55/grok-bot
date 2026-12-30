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
                // 1. Editorial Display Header
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("对话")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(p.ink1)
                        HStack(spacing: 6) {
                            Circle()
                                .fill(store.pcOnline ? p.emerald : p.rose)
                                .frame(width: 6, height: 6)
                            Text("\(store.selectedComputer.name.replacingOccurrences(of: ".local", with: ""))  \(store.selectedComputer.latencyMs)ms")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(p.ink3)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        Button {
                            store.selectTab(.voice)
                        } label: {
                            Image(systemName: "waveform")
                                .font(.system(size: 19, weight: .medium))
                                .foregroundColor(p.ink2)
                                .frame(width: 36, height: 36)
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.startNewChatInProject(store.selectedProjectFilterId)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.pencil")
                                    .font(.system(size: 13.5, weight: .semibold))
                                Text("新对话")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundColor(p.ctaFg)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(p.ctaBg))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 12)

                // 2. Borderless Spotlight Search Field
                HStack(spacing: 8) {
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
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.surface2))
                .padding(.horizontal, 20)
                .padding(.bottom, 16)

                // 3. Compact Project Rail
                Text("工作区项目")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(p.ink3)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        let allSelected = store.selectedProjectFilterId == nil
                        Button { store.selectedProjectFilterId = nil } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("全部")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(allSelected ? p.ctaFg : p.ink1)
                                Text("\(store.sessions.count) 个会话")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(allSelected ? p.ctaFg.opacity(0.75) : p.ink3)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(allSelected ? p.ctaBg : p.surface1))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(allSelected ? Color.clear : p.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        ForEach(store.workspaces) { ws in
                            let selected = store.selectedProjectFilterId == ws.id
                            let count = store.sessions.filter { $0.workspaceId == ws.id }.count
                            HStack(spacing: 10) {
                                Button {
                                    store.selectedProjectFilterId = selected ? nil : ws.id
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(spacing: 5) {
                                            Image(systemName: "folder")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(selected ? p.ctaFg : p.cyan)
                                            Text(ws.name)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundColor(selected ? p.ctaFg : p.ink1)
                                                .lineLimit(1)
                                        }
                                        Text("\(ws.gitBranch)  ·  \(count)")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundColor(selected ? p.ctaFg.opacity(0.75) : p.ink3)
                                    }
                                }
                                .buttonStyle(.plain)

                                Button {
                                    store.startNewChatInProject(ws.id)
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(selected ? p.ctaFg : p.ink2)
                                        .frame(width: 24, height: 24)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 13)
                            .padding(.vertical, 11)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(selected ? p.ctaBg : p.surface1))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(selected ? Color.clear : p.hairline, lineWidth: 1))
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 18)

                // 4. Pinned Sessions
                if !pinnedSessions.isEmpty {
                    Text("置顶")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(p.ink3)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 4)

                    ForEach(Array(pinnedSessions.enumerated()), id: \.element.id) { idx, sess in
                        sessionRow(sess, showDivider: idx > 0)
                    }
                    Spacer().frame(height: 14)
                }

                // 5. Recent Sessions
                if !recentSessions.isEmpty || filteredSessions.isEmpty {
                    Text(store.selectedProjectFilterId == nil ? "最近" : "项目会话")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(p.ink3)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 4)

                    if filteredSessions.isEmpty {
                        VStack(spacing: 10) {
                            Text("当前筛选下还没有对话")
                                .font(.system(size: 13))
                                .foregroundColor(p.ink3)
                            Button {
                                store.startNewChatInProject(store.selectedProjectFilterId)
                            } label: {
                                Text("新建一条对话")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(p.ctaFg)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(p.ctaBg))
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                    } else {
                        ForEach(Array(recentSessions.enumerated()), id: \.element.id) { idx, sess in
                            sessionRow(sess, showDivider: idx > 0)
                        }
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .background(p.bg)
    }

    @ViewBuilder
    private func sessionRow(_ sess: ChatSessionSummary, showDivider: Bool) -> some View {
        let accent = p.agentAccent(for: sess.agentKind)
        VStack(spacing: 0) {
            if showDivider {
                Divider()
                    .background(p.hairline)
                    .padding(.leading, 70)
                    .padding(.trailing, 20)
            }
            Button {
                store.selectSession(sess)
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle().fill(accent.opacity(0.14)).frame(width: 38, height: 38)
                        Text(sess.agentKind.monogram)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundColor(accent)
                    }
                    .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(sess.title)
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundColor(p.ink1)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            HStack(spacing: 4) {
                                if sess.pinned {
                                    Image(systemName: "pin.fill")
                                        .font(.system(size: 10))
                                        .foregroundColor(p.ink3)
                                }
                                Text(sess.updatedAt)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(p.ink3)
                            }
                        }

                        Text(sess.lastMessagePreview)
                            .font(.system(size: 12.5))
                            .foregroundColor(p.ink2)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            Text(sess.workspaceName)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(p.ink3)
                            Text(sess.paneRef)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(p.ink3.opacity(0.8))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}
