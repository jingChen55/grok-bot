import SwiftUI

public struct GrokBotRootView: View {
    @ObservedObject var store: GrokBotStore

    public init(store: GrokBotStore) {
        self.store = store
    }

    public var body: some View {
        let p = store.palette
        ZStack(alignment: .top) {
            GrokAmbientBackground()

            VStack(spacing: 0) {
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
                .padding(.bottom, store.showBottomTabs ? 88 : 0)
            }

            if store.showBottomTabs {
                VStack {
                    Spacer()
                    floatingTabBar(p)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .animation(.spring(response: 0.38, dampingFraction: 0.84), value: store.showBottomTabs)
            }

            if let toast = store.bannerToast {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(p.emerald)
                    Text(toast)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(p.ctaFg)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .grokGlassCapsule(fill: p.ctaBg, border: p.specular, shadow: true)
                .padding(.top, 12)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: store.bannerToast)
        .environment(\.grokPalette, p)
        .preferredColorScheme(p.isDark ? .dark : .light)
        // 1. Approval Bottom Sheet
        .sheet(item: Binding(
            get: { store.activeApprovalSheetId.flatMap { id in store.approvals.first { $0.id == id } } },
            set: { if $0 == nil { store.activeApprovalSheetId = nil } }
        )) { req in
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 9) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.ember)
                        .grokIconTile(tint: p.ember, size: 28, radius: 8)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("PC 端工具执行授权")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(p.ink1)
                        Text("由本机环境发起的安全确认")
                            .font(.system(size: 11))
                            .foregroundColor(p.ink3)
                    }
                }
                ApprovalCardView(
                    request: req,
                    onApprove: { store.resolveApproval(approvalId: req.id, approve: true) },
                    onDeny: { store.resolveApproval(approvalId: req.id, approve: false) }
                )
            }
            .padding(20)
            .background(
                ZStack {
                    GrokAmbientBackground(accent: p.ember, secondary: p.ember)
                    p.surface1.opacity(0.72)
                }
            )
            .environment(\.grokPalette, p)
        }
        // 2. Full-Screen Code Canvas Sheet
        .sheet(item: $store.activeCodeCanvas) { art in
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 7) {
                            HStack(spacing: 4) {
                                Circle().fill(p.rose.opacity(0.85)).frame(width: 7, height: 7)
                                Circle().fill(p.ember.opacity(0.85)).frame(width: 7, height: 7)
                                Circle().fill(p.emerald.opacity(0.85)).frame(width: 7, height: 7)
                            }
                            Text(art.filename)
                                .font(.system(size: 14.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        Text("Code Canvas · \(art.language)")
                            .font(.system(size: 11))
                            .foregroundColor(Color(argb: 0xFF9CA3AF))
                            .padding(.leading, 34)
                    }
                    Spacer()
                    Button {
                        AppleClipboard.copy(art.code)
                        store.showToast("已复制全部源码")
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("复制源码")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.95))
                }

                ScrollView([.vertical, .horizontal]) {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(art.code.components(separatedBy: "\n").enumerated()), id: \.offset) { idx, line in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundColor(Color(argb: 0xFF4B5563))
                                    .frame(width: 26, alignment: .trailing)
                                Text(line)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundColor(Color(argb: 0xFFE5E7EB))
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .padding(14)
                }
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.045))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.04)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1
                                )
                        )
                )
            }
            .padding(20)
            .frame(minWidth: 360, minHeight: 360)
            .background(
                ZStack {
                    p.codeBg
                    RadialGradient(
                        colors: [p.cyan.opacity(0.10), .clear],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: 360
                    )
                }
            )
            .environment(\.grokPalette, p)
        }
        // 3. Share Card Sheet
        .sheet(item: $store.activeShareMessage) { msg in
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(p.cyan)
                        .grokIconTile(tint: p.cyan, size: 28, radius: 8)
                    Text("导出极简情报卡")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(p.ink1)
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Circle().fill(p.emerald).frame(width: 5, height: 5)
                        Text("\(msg.agentName.uppercased()) · \(msg.paneRef.isEmpty ? "HERDR" : msg.paneRef)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(Color(argb: 0xFF94A3B8))
                        Spacer()
                        Text("GROKBOT INTEL")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(argb: 0xFF64748B))
                            .tracking(0.6)
                    }
                    Text(String(msg.content.prefix(240)))
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .lineSpacing(4)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(argb: 0xFF0D1118), Color(argb: 0xFF06070B)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.24), Color.white.opacity(0.07)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: .black.opacity(0.28), radius: 12, y: 6)

                HStack(spacing: 10) {
                    ShareLink(item: msg.content) {
                        HStack(spacing: 5) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text("系统分享")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundColor(p.ink1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .grokGlassCapsule(fill: p.surface2)
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.97))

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
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(p.ctaBg)
                            )
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.97))
                }
            }
            .padding(20)
            .background(
                ZStack {
                    GrokAmbientBackground(accent: p.cyan, secondary: p.violet)
                    p.surface1.opacity(0.76)
                }
            )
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

    @ViewBuilder
    private func floatingTabBar(_ p: GrokPalette) -> some View {
        HStack(spacing: 2) {
            ForEach(AppTab.bottomTabs) { tab in
                let selected = store.activeTab == tab
                Button {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                        store.selectTab(tab)
                    }
                } label: {
                    VStack(spacing: 3.5) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: selected ? tab.activeIconName : tab.iconName)
                                .font(.system(size: 16.5, weight: selected ? .semibold : .regular))
                                .foregroundColor(selected ? p.cyan : p.ink3)
                                .frame(width: 26, height: 21)

                            if tab == .approvals && store.pendingApprovalCount > 0 {
                                Text("\(store.pendingApprovalCount)")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(p.ember))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6))
                                    .offset(x: 8, y: -4)
                            }
                        }
                        Text(tab.label)
                            .font(.system(size: 9.5, weight: selected ? .semibold : .regular))
                            .foregroundColor(selected ? p.ink1 : p.ink3)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Group {
                            if selected {
                                Capsule()
                                    .fill(p.cyan.opacity(p.isDark ? 0.13 : 0.09))
                                    .overlay(
                                        Capsule().strokeBorder(p.cyan.opacity(0.18), lineWidth: 0.75)
                                    )
                            }
                        }
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.93))
                .animation(.spring(response: 0.34, dampingFraction: 0.8), value: store.activeTab)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .grokFloatingBar()
    }
}
