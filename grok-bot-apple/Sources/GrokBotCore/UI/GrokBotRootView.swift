import SwiftUI

public struct GrokBotRootView: View {
    @ObservedObject var store: GrokBotStore

    public init(store: GrokBotStore) {
        self.store = store
    }

    public var body: some View {
        let p = store.palette
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                // Active Content Area
                Group {
                    switch store.activeTab {
                    case .chat:
                        if store.inChatDetail {
                            ChatDetailView(store: store)
                        } else {
                            ConversationsHubView(store: store)
                        }
                    case .pulse:
                        PulseView(store: store)
                    case .approvals:
                        ApprovalCenterView(store: store)
                    case .aurora:
                        AuroraView(store: store)
                    case .settings:
                        SettingsView(store: store)
                    case .voice:
                        VoiceCallView(store: store)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Golden 5 Level-1 Bottom Tabs (automatically hidden on Level-2 detail views)
                if store.showBottomTabs {
                    Divider().background(p.hairline)
                    HStack(spacing: 0) {
                        ForEach(AppTab.bottomTabs) { tab in
                            let selected = store.activeTab == tab
                            Button { store.selectTab(tab) } label: {
                                VStack(spacing: 4) {
                                    ZStack(alignment: .topTrailing) {
                                        Image(systemName: selected ? tab.activeIconName : tab.iconName)
                                            .font(.system(size: 18, weight: selected ? .semibold : .regular))
                                            .foregroundColor(selected ? p.cyan : p.ink3)
                                            .frame(width: 26, height: 22)

                                        if tab == .approvals && store.pendingApprovalCount > 0 {
                                            Text("\(store.pendingApprovalCount)")
                                                .font(.system(size: 9.5, weight: .bold))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 4.5)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(p.ember))
                                                .offset(x: 8, y: -4)
                                        }
                                    }
                                    Text(tab.label)
                                        .font(.system(size: 10, weight: selected ? .semibold : .regular))
                                        .foregroundColor(selected ? p.ink1 : p.ink3)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 6)
                    .background(p.surface1)
                }
            }
            .background(p.bg.ignoresSafeArea())

            // Floating Toast Pill
            if let toast = store.bannerToast {
                Text(toast)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(p.ctaFg)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(p.ctaBg))
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.bannerToast)
        .environment(\.grokPalette, p)
        .preferredColorScheme(p.isDark ? .dark : .light)
        // 1. Approval Bottom Sheet
        .sheet(item: Binding(
            get: { store.activeApprovalSheetId.flatMap { id in store.approvals.first { $0.id == id } } },
            set: { if $0 == nil { store.activeApprovalSheetId = nil } }
        )) { req in
            VStack(alignment: .leading, spacing: 14) {
                Text("PC 端工具执行授权")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(p.ink1)
                ApprovalCardView(
                    request: req,
                    onApprove: { store.resolveApproval(approvalId: req.id, approve: true) },
                    onDeny: { store.resolveApproval(approvalId: req.id, approve: false) }
                )
            }
            .padding(20)
            .background(p.surface1)
            .environment(\.grokPalette, p)
        }
        // 2. Full-Screen Code Canvas Sheet
        .sheet(item: $store.activeCodeCanvas) { art in
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(art.filename).font(.system(size: 14.5, weight: .bold, design: .monospaced)).foregroundColor(.white)
                        Text("Code Canvas · \(art.language)").font(.system(size: 11)).foregroundColor(Color(argb: 0xFF9CA3AF))
                    }
                    Spacer()
                    Button {
                        AppleClipboard.copy(art.code)
                        store.showToast("已复制全部源码")
                    } label: {
                        Text("复制源码")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(.plain)
                }

                ScrollView([.vertical, .horizontal]) {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(art.code.components(separatedBy: "\n").enumerated()), id: \.offset) { idx, line in
                            Text(String(format: "%2d  %@", idx + 1, line))
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(Color(argb: 0xFFE5E7EB))
                                .textSelection(.enabled)
                        }
                    }
                    .padding(12)
                }
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.05)))
            }
            .padding(20)
            .frame(minWidth: 360, minHeight: 360)
            .background(p.codeBg)
            .environment(\.grokPalette, p)
        }
        // 3. Share Card Sheet
        .sheet(item: $store.activeShareMessage) { msg in
            VStack(alignment: .leading, spacing: 14) {
                Text("导出极简情报卡").font(.system(size: 16, weight: .bold)).foregroundColor(p.ink1)
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(msg.agentName.uppercased()) · \(msg.paneRef.isEmpty ? "HERDR" : msg.paneRef)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(Color(argb: 0xFF94A3B8))
                    Text(String(msg.content.prefix(240)))
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .lineSpacing(4)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(argb: 0xFF090B10)))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.16), lineWidth: 1))

                HStack(spacing: 10) {
                    ShareLink(item: msg.content) {
                        Text("系统分享")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(p.ink1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.hairlineStrong, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        AppleClipboard.copy(msg.content)
                        store.activeShareMessage = nil
                        store.showToast("已复制情报卡正文")
                    } label: {
                        Text("复制全文")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(p.ctaFg)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(p.ctaBg))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
            .background(p.surface1)
            .environment(\.grokPalette, p)
        }
        // 4. Aurora Lightbox Sheet
        .sheet(item: $store.activeLightboxArtwork) { art in
            AuroraLightboxSheet(
                artwork: art,
                onSendToChat: { store.sendArtworkToChat($0) },
                onGenerateVariant: { store.generateAuroraArtwork() },
                onClose: { store.activeLightboxArtwork = nil }
            )
            .environment(\.grokPalette, p)
        }
    }
}
