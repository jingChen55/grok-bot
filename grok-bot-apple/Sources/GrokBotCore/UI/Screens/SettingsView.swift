import SwiftUI

public struct SettingsView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore

    public var body: some View {
        if let sub = store.settingsSubpage {
            SettingsSubpageView(store: store, subpage: sub)
        } else {
            SettingsListHubView(store: store)
        }
    }
}

private struct SettingsListHubView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore

    var body: some View {
        let preview = GrokPalette.palette(for: store.themeMode)
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("设置")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(p.ink1)
                        .tracking(-0.4)
                    Text("节点、网关、配色与安全偏好")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(p.ink2)
                }
                Spacer()
                HStack(spacing: 5) {
                    GrokStatusDot(color: store.pcOnline ? p.emerald : p.rose, size: 5.5)
                    Text(store.pcOnline ? "\(store.selectedComputer.latencyMs)ms 在线" : "离线")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(store.pcOnline ? p.emerald : p.rose)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .grokGlassCapsule(
                    fill: store.pcOnline ? p.emerald.opacity(0.10) : p.rose.opacity(0.10),
                    border: store.pcOnline ? p.emerald.opacity(0.28) : p.rose.opacity(0.28)
                )
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 12)

            ScrollView {
                VStack(spacing: 18) {
                    hostCard

                    groupSection(title: "外观与体验") {
                        settingsRow(icon: "paintpalette.fill", tint: p.ember, title: "配色方案", divider: false) {
                            HStack(spacing: 6) {
                                HStack(spacing: 3) {
                                    Circle().fill(preview.cyan).frame(width: 9, height: 9)
                                    Circle().fill(preview.ctaBg).frame(width: 9, height: 9)
                                }
                                Text(store.themeMode.label)
                                    .font(.system(size: 12))
                                    .foregroundColor(p.ink2)
                                    .lineLimit(1)
                            }
                        } action: { store.settingsSubpage = .appearance }
                    }

                    groupSection(title: "PC 节点与连接") {
                        settingsRow(icon: "cpu", tint: p.cyan, title: "PC 节点与智能体矩阵", divider: false) {
                            Text("\(store.computers.count) 台在线 · \(store.selectedAgent.kind.shortTag)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(p.cyan)
                                .lineLimit(1)
                        } action: { store.settingsSubpage = .nodes }

                        settingsRow(icon: "network", tint: p.emerald, title: "PC 网关与接入方式", divider: true) {
                            Text(store.connectionConfig.useMockGateway ? "Mock 演示" : "真实直连")
                                .font(.system(size: 12))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .gateway }

                        settingsRow(icon: "chart.pie.fill", tint: p.violet, title: "能力配额与用量", divider: true) {
                            Text("\(store.quotas.count) 项统计")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .quotas }
                    }

                    groupSection(title: "记忆与安全") {
                        settingsRow(icon: "brain.head.profile", tint: p.violet, title: "长期个人记忆", divider: false) {
                            Text(store.memoryEnabled ? "已开启 · \(store.memories.count) 条" : "已关闭")
                                .font(.system(size: 12))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .memory }

                        settingsRow(icon: "checkmark.shield.fill", tint: p.ember, title: "安全与审批策略", divider: true) {
                            Text(store.requireApprovalForHighRisk ? "高危拦截确认" : "全部直通")
                                .font(.system(size: 12))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .security }
                    }

                    groupSection(title: "系统") {
                        settingsRow(icon: "info.circle.fill", tint: p.ink2, title: "协议与版本信息", divider: false) {
                            if let newer = store.updateState.availableRelease {
                                GrokPill(text: "发现 \(newer.tag)", tint: p.emerald, icon: "arrow.down.circle.fill", monospaced: true)
                            } else {
                                Text("v\(AppVersion.current) · GitHub")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundColor(p.ink3)
                            }
                        } action: { store.settingsSubpage = .about }
                    }
                }
                .padding(16)
            }
        }
        .background(Color.clear)
    }

    private var hostCard: some View {
        Button { store.settingsSubpage = .gateway } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [p.cyan, p.violet.opacity(0.86)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Text("K7")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                }
                .frame(width: 46, height: 46)
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                )
                .shadow(color: p.cyan.opacity(0.28), radius: 10, y: 5)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(store.selectedComputer.name)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(p.ink1)
                        GrokPill(text: store.pcOnline ? "ONLINE" : "OFFLINE", tint: store.pcOnline ? p.emerald : p.rose, monospaced: true)
                    }
                    HStack(spacing: 6) {
                        Text(store.connectionConfig.transportMode.label)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(p.ink2)
                        Text("·")
                            .foregroundColor(p.ink3)
                        Text("\(store.computers.count) 台节点")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(p.ink3)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(p.ink3)
            }
            .padding(14)
            .grokPanel(cornerRadius: 20, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 12)
        }
        .buttonStyle(GrokPressStyle(scale: 0.985))
    }

    @ViewBuilder
    private func groupSection<C: View>(title: String, @ViewBuilder content: @escaping () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(p.ink3)
                .tracking(0.5)
                .padding(.horizontal, 8)
            VStack(spacing: 0) { content() }
                .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.89 : 0.96), shadow: 10)
        }
    }

    @ViewBuilder
    private func settingsRow<T: View>(icon: String, tint: Color, title: String, divider: Bool, @ViewBuilder trailing: () -> T, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            if divider {
                GrokHairline()
                    .padding(.leading, 50)
            }
            Button(action: action) {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(tint)
                        .frame(width: 24, alignment: .center)
                    Text(title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(p.ink1)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    trailing()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(p.ink3.opacity(0.65))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(GrokPressStyle(scale: 0.99, opacity: 0.72))
        }
    }
}

private struct SettingsSubpageView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    let subpage: SettingsSubpage

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { store.settingsSubpage = nil } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(p.ink1)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(GrokPressStyle(scale: 0.90))

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(subpage.title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(p.ink1)
                    Text(subpage.subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(p.ink2)
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.ultraThinMaterial.opacity(0.92))

            GrokHairline()

            ScrollView {
                VStack(spacing: 14) {
                    switch subpage {
                    case .appearance:
                        ThemePaletteGridView(selectedMode: store.themeMode) { store.setThemeMode($0) }

                    case .nodes:
                        nodesMatrixContent

                    case .gateway:
                        gatewayConfigContent

                    case .quotas:
                        quotasContent

                    case .memory:
                        memoryContent

                    case .security:
                        securityContent

                    case .about:
                        aboutContent
                    }
                }
                .padding(16)
            }
        }
        .background(Color.clear)
    }

    private var nodesMatrixContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                GrokSectionHeader(title: "PC 节点", detail: "\(store.computers.count)", icon: "cpu.fill", tint: p.cyan)
                VStack(spacing: 8) {
                    ForEach(store.computers) { c in
                        let sel = c.id == store.selectedComputerId
                        Button { store.selectComputer(c.id) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "desktopcomputer")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(sel ? p.cyan : p.ink3)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.name)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(p.ink1)
                                    Text(c.os)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundColor(p.ink3)
                                }
                                Spacer()
                                HStack(spacing: 4) {
                                    Circle().fill(p.emerald).frame(width: 5, height: 5)
                                    Text("\(c.latencyMs)ms")
                                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(p.emerald)
                                }
                                if sel {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundColor(p.cyan)
                                }
                            }
                            .padding(11)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(sel ? p.cyan.opacity(p.isDark ? 0.10 : 0.06) : p.surface2.opacity(0.55))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(sel ? p.cyan.opacity(0.38) : p.hairline, lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.985))
                    }
                }
                .padding(11)
                .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.88 : 0.96), shadow: 9)
            }

            VStack(alignment: .leading, spacing: 8) {
                GrokSectionHeader(title: "PC 智能体运行时", detail: "\(store.agents.count)", icon: "square.stack.3d.up.fill", tint: p.violet)
                VStack(spacing: 8) {
                    ForEach(store.agents) { ag in
                        let sel = ag.id == store.selectedAgentId
                        Button { store.selectAgent(ag.id) } label: {
                            HStack(spacing: 10) {
                                GrokAgentAvatar(kind: ag.kind, size: 32)
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(ag.displayName)
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundColor(p.ink1)
                                        AgentKindBadge(kind: ag.kind)
                                    }
                                    Text("\(ag.model) · \(ag.cliVersion)")
                                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                        .foregroundColor(p.ink3)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if sel {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundColor(p.emerald)
                                }
                            }
                            .padding(11)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(sel ? p.violet.opacity(p.isDark ? 0.10 : 0.06) : p.surface2.opacity(0.55))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(sel ? p.violet.opacity(0.38) : p.hairline, lineWidth: 0.8)
                            )
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.985))
                    }
                }
                .padding(11)
                .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.88 : 0.96), shadow: 9)
            }

            VStack(alignment: .leading, spacing: 10) {
                GrokSectionHeader(title: "回复风格矩阵", icon: "slider.horizontal.3", tint: p.ember)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("直给度")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(p.ink2)
                        Spacer()
                        Text("\(Int(store.directnessX * 100))%")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(p.cyan)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(p.cyan.opacity(0.12)))
                    }
                    Slider(value: $store.directnessX, in: 0...1).tint(p.cyan)
                        .onChange(of: store.directnessX) { _, _ in store.scheduleSave() }
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("技术深度")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(p.ink2)
                        Spacer()
                        Text("\(Int(store.depthY * 100))%")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(p.violet)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(p.violet.opacity(0.12)))
                    }
                    Slider(value: $store.depthY, in: 0...1).tint(p.violet)
                        .onChange(of: store.depthY) { _, _ in store.scheduleSave() }
                }
            }
            .padding(14)
            .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.88 : 0.96), shadow: 9)
        }
    }

    private var gatewayConfigContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "network")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(p.emerald)
                VStack(alignment: .leading, spacing: 2) {
                    Text("PC Gateway 接入")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(p.ink1)
                    Text(store.connectionConfig.useMockGateway ? "当前使用内置 Mock 演示网关" : "当前直连 LAN / Tailscale 真实节点")
                        .font(.system(size: 11))
                        .foregroundColor(p.ink3)
                }
                Spacer()
                GrokPill(
                    text: store.connectionConfig.useMockGateway ? "MOCK" : "LIVE",
                    tint: store.connectionConfig.useMockGateway ? p.violet : p.emerald,
                    monospaced: true
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("传输协议")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(p.ink2)
                HStack(spacing: 8) {
                    ForEach(PcTransportMode.allCases, id: \.self) { mode in
                        let on = store.connectionConfig.transportMode == mode
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                store.connectionConfig.transportMode = mode
                            }
                            store.scheduleSave()
                        } label: {
                            Text(mode.label)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(on ? p.ctaFg : p.ink2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(on ? p.ctaBg : p.surface2.opacity(0.65))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .strokeBorder(on ? p.specular : p.hairline, lineWidth: 0.8)
                                        )
                                )
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.96))
                    }
                }
            }

            toggleRow(
                icon: "shippingbox.fill",
                tint: p.violet,
                title: "内置 Mock 网关演示",
                subtitle: "关闭后直连 LAN / Tailscale 真实 PC 节点",
                isOn: Binding(
                    get: { store.connectionConfig.useMockGateway },
                    set: { store.connectionConfig.useMockGateway = $0; store.scheduleSave() }
                ),
                switchTint: p.cyan
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(p.surface2.opacity(0.50)))

            VStack(alignment: .leading, spacing: 5) {
                Text("PC 网关地址（LAN / Tailscale / 本机）")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(p.ink2)
                HStack(spacing: 7) {
                    Image(systemName: "link")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(p.ink3)
                    TextField("http://192.168.13.76:8787", text: $store.connectionConfig.baseUrl)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink1)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(p.surface2.opacity(0.72))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(p.hairline, lineWidth: 0.8)
                        )
                )
                .onChange(of: store.connectionConfig.baseUrl) { _, _ in store.scheduleSave() }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Pairing Bearer Token")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(p.ink2)
                HStack(spacing: 7) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(p.ink3)
                    TextField("herdr_lan_token_k7", text: $store.connectionConfig.pairingToken)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink1)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(p.surface2.opacity(0.72))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(p.hairline, lineWidth: 0.8)
                        )
                )
                .onChange(of: store.connectionConfig.pairingToken) { _, _ in store.scheduleSave() }
            }

            Button {
                Task { await store.testConnection(silent: false) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bolt.horizontal.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("测试连接并同步 PC 智能体")
                        .font(.system(size: 13.5, weight: .semibold))
                }
                .foregroundColor(p.ctaFg)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(p.ctaBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(p.specular, lineWidth: 0.75)
                        )
                        .shadow(color: p.floatingShadow, radius: 10, y: 4)
                )
            }
            .buttonStyle(GrokPressStyle(scale: 0.97))
        }
        .padding(16)
        .grokPanel(cornerRadius: 20, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 12)
    }

    private var quotasContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            GrokSectionHeader(title: "能力配额环形仪表", icon: "chart.pie.fill", tint: p.violet)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 11), GridItem(.flexible(), spacing: 11)], spacing: 11) {
                ForEach(store.quotas) { q in
                    let accent = p.accent(forKey: q.accentKey)
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .stroke(p.surface3.opacity(0.75), lineWidth: 6)
                                .frame(width: 58, height: 58)
                            Circle()
                                .trim(from: 0, to: CGFloat(q.percent) / 100.0)
                                .stroke(
                                    AngularGradient(
                                        colors: [accent.opacity(0.65), accent],
                                        center: .center
                                    ),
                                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .frame(width: 58, height: 58)
                                .shadow(color: accent.opacity(0.28), radius: 4)
                            Text("\(q.percent)%")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(p.ink1)
                        }
                        Text(q.label)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(p.ink1)
                            .lineLimit(1)
                        Text("\(q.usedLabel) / \(q.totalLabel)")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(p.ink3)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .padding(.horizontal, 8)
                    .grokPanel(cornerRadius: 16, fill: p.surface1.opacity(p.isDark ? 0.86 : 0.96), shadow: 8)
                }
            }
        }
    }

    private var memoryContent: some View {
        VStack(spacing: 14) {
            toggleRow(
                icon: "brain.head.profile",
                tint: p.violet,
                title: "启用跨会话长期记忆",
                subtitle: "透明可见，支持单条立即擦除",
                isOn: $store.memoryEnabled
            )
            .padding(14)
            .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 10)
            .onChange(of: store.memoryEnabled) { _, _ in store.scheduleSave() }

            VStack(alignment: .leading, spacing: 10) {
                GrokSectionHeader(title: "记忆台账", detail: "\(store.memories.count)", icon: "list.bullet", tint: p.cyan)
                if store.memories.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "tray")
                            .foregroundColor(p.ink3)
                        Text("已清空所有长期记忆")
                            .font(.system(size: 12.5))
                            .foregroundColor(p.ink3)
                        Spacer()
                    }
                    .padding(14)
                    .grokPanel(cornerRadius: 15, fill: p.surface1.opacity(0.78), shadow: 6)
                } else {
                    VStack(spacing: 8) {
                        ForEach(store.memories) { mem in
                            HStack(spacing: 9) {
                                Image(systemName: "quote.bubble")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(p.violet)
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mem.text)
                                        .font(.system(size: 12.5))
                                        .foregroundColor(p.ink1)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text("更新于 \(mem.updatedAt)")
                                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                        .foregroundColor(p.ink3)
                                }
                                Spacer(minLength: 4)
                                Button { store.deleteMemory(mem.id) } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(p.rose)
                                        .frame(width: 28, height: 28)
                                        .background(Circle().fill(p.rose.opacity(0.09)))
                                        .overlay(Circle().strokeBorder(p.rose.opacity(0.22), lineWidth: 0.75))
                                }
                                .buttonStyle(GrokPressStyle(scale: 0.9))
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(p.surface2.opacity(0.55))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(p.hairline, lineWidth: 0.75)
                            )
                        }
                    }
                    .padding(11)
                    .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.86 : 0.96), shadow: 9)
                }
            }
        }
    }

    private var securityContent: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                toggleRow(
                    icon: "exclamationmark.shield.fill",
                    tint: p.ember,
                    title: "高风险命令执行前拦截审批",
                    subtitle: "Shell / git push / 删除前推送一键批准或拒绝（无需生物识别）",
                    isOn: $store.requireApprovalForHighRisk
                )
                .onChange(of: store.requireApprovalForHighRisk) { _, _ in store.scheduleSave() }

                GrokHairline()
                    .padding(.leading, 36)

                toggleRow(
                    icon: "checkmark.shield.fill",
                    tint: p.emerald,
                    title: "只读工具调用自动放行",
                    subtitle: "Read / Grep / GitStatus 无需审批打断",
                    isOn: $store.autoApproveReadOnly
                )
                .onChange(of: store.autoApproveReadOnly) { _, _ in store.scheduleSave() }
            }
            .padding(15)
            .grokPanel(cornerRadius: 19, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 9)

            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(p.ink3)
                Text("所有高危工具调用都会生成审计记录并同步到审批中心。")
                    .font(.system(size: 10.5))
                    .foregroundColor(p.ink3)
                Spacer()
            }
            .padding(.horizontal, 8)
        }
    }

    private func toggleRow(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        switchTint: Color? = nil
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 24, alignment: .center)
            VStack(alignment: .leading, spacing: 2.5) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(p.ink1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(p.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(switchTint ?? tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var aboutContent: some View {
        VStack(spacing: 14) {
            VStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [p.cyan.opacity(0.22), p.violet.opacity(0.08), .clear],
                                center: .center,
                                startRadius: 4,
                                endRadius: 40
                            )
                        )
                        .frame(width: 74, height: 74)
                    Image(systemName: "sparkles")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(p.cyan)
                }
                Text("GrokBot")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(p.ink1)
                Text("Apple SwiftUI Universal")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(p.ink3)
            }
            .padding(.top, 6)

            let rows: [(String, String, String)] = [
                ("应用版本", "v\(AppVersion.current)", "shippingbox.fill"),
                ("更新源", "GitHub Releases (\(AppVersion.githubRepo))", "arrow.triangle.2.circlepath"),
                ("支持平台", "iPhone (iOS 17+) · iPad · macOS 14+", "apple.logo"),
                ("网关协议", "PC Gateway Protocol v2.2", "network"),
                ("在线主机", "\(store.selectedComputer.name) (\(store.selectedComputer.latencyMs)ms)", "desktopcomputer"),
                ("当前配色", "\(store.themeMode.label) (\(store.themeMode.subtitle))", "paintpalette.fill")
            ]
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                    if idx > 0 {
                        GrokHairline()
                            .padding(.leading, 48)
                    }
                    HStack(spacing: 10) {
                        Image(systemName: row.2)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(p.cyan)
                            .frame(width: 22)
                        Text(row.0)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(p.ink2)
                        Spacer(minLength: 8)
                        Text(row.1)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(p.ink1)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 12)
                }
            }
            .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 10)

            updateCard
        }
    }

    private var updateCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(store.updateState.availableRelease != nil ? p.emerald : p.cyan)
                VStack(alignment: .leading, spacing: 2) {
                    Text("应用版本更新")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(p.ink1)
                    Text(updateStatusText)
                        .font(.system(size: 11))
                        .foregroundColor(p.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if case .checking = store.updateState {
                    ProgressView().scaleEffect(0.75)
                }
            }

            if let rel = store.updateState.availableRelease, !rel.notes.isEmpty {
                Text(String(rel.notes.prefix(240)))
                    .font(.system(size: 11.5))
                    .foregroundColor(p.ink2)
                    .lineSpacing(3)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.surface2.opacity(0.65)))
            }

            HStack(spacing: 9) {
                if store.updateState.availableRelease != nil {
                    Button {
                        store.installLatestUpdate()
                    } label: {
                        HStack(spacing: 5) {
                            if store.updateState.isInstalling {
                                ProgressView().scaleEffect(0.7)
                                Text("正在更新...")
                                    .font(.system(size: 12.5, weight: .semibold))
                            } else {
                                Image(systemName: "arrow.down.to.line")
                                    .font(.system(size: 11.5, weight: .semibold))
                                #if os(macOS)
                                Text("下载并重启更新")
                                    .font(.system(size: 12.5, weight: .semibold))
                                #else
                                Text("前往下载新版")
                                    .font(.system(size: 12.5, weight: .semibold))
                                #endif
                            }
                        }
                        .foregroundColor(p.ctaFg)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.ctaBg))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.97))
                    .disabled(store.updateState.isInstalling)
                } else {
                    Button {
                        Task { await store.checkForUpdates(silent: false) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text("检查 GitHub 新版本")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundColor(p.ctaFg)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.ctaBg))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.97))
                }

                Button {
                    store.addSideStoreSource()
                } label: {
                    Text("SideStore 源")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(p.cyan)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.cyanSoft))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(p.cyan.opacity(0.28), lineWidth: 0.75))
                }
                .buttonStyle(GrokPressStyle(scale: 0.96))

                Button {
                    store.openReleasesPage()
                } label: {
                    Text("Releases")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(p.ink2)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.surface2.opacity(0.85)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(p.hairline, lineWidth: 0.75))
                }
                .buttonStyle(GrokPressStyle(scale: 0.96))
            }
        }
        .padding(14)
        .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 9)
    }

    private var updateStatusText: String {
        switch store.updateState {
        case .idle:
            return "当前 v\(AppVersion.current) · 从 GitHub Releases 检查更新"
        case .checking:
            return "正在连接 GitHub Releases 检查新版本..."
        case .upToDate(let current, let latest):
            return "当前已是最新版本 v\(current)（远端 \(latest)）"
        case .available(let rel):
            return "发现新版本 \(rel.tag)（发布于 \(rel.publishedAt.isEmpty ? "最近" : rel.publishedAt)）"
        case .installing(let msg, _):
            return msg
        case .failed(let err):
            return "检查失败：\(err)"
        }
    }
}
