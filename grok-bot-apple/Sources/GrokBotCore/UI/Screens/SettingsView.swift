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
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("设置").font(.system(size: 20, weight: .bold)).foregroundColor(p.ink1)
                    Text("节点、网关、配色与安全偏好").font(.system(size: 12)).foregroundColor(p.ink2)
                }
                Spacer()
                HStack(spacing: 5) {
                    Circle().fill(store.pcOnline ? p.emerald : p.rose).frame(width: 6, height: 6)
                    Text(store.pcOnline ? "\(store.selectedComputer.latencyMs)ms 在线" : "离线")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(store.pcOnline ? p.emerald : p.rose)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(store.pcOnline ? p.emeraldSoft : p.roseSoft))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider().background(p.hairline)

            ScrollView {
                VStack(spacing: 16) {
                    // PC Host Card
                    Button { store.settingsSubpage = .gateway } label: {
                        ObsidianCard(cornerRadius: 20) {
                            HStack(spacing: 12) {
                                Text("K7")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(p.ctaFg)
                                    .frame(width: 42, height: 42)
                                    .background(RoundedRectangle(cornerRadius: 13).fill(p.ctaBg))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(store.selectedComputer.name)
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundColor(p.ink1)
                                    Text("\(store.connectionConfig.transportMode.label) · \(store.computers.count) 台节点在线")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(p.ink2)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 13)).foregroundColor(p.ink3)
                            }
                            .padding(14)
                        }
                    }
                    .buttonStyle(.plain)

                    // Group 1
                    groupSection(title: "外观与体验") {
                        settingsRow(icon: "paintpalette", tint: p.ember, title: "配色方案", divider: false) {
                            HStack(spacing: 6) {
                                HStack(spacing: 3) {
                                    Circle().fill(preview.cyan).frame(width: 9, height: 9)
                                    Circle().fill(preview.ctaBg).frame(width: 9, height: 9)
                                }
                                Text(store.themeMode.label).font(.system(size: 12.5)).foregroundColor(p.ink2)
                            }
                        } action: { store.settingsSubpage = .appearance }
                    }

                    // Group 2
                    groupSection(title: "PC 节点与连接") {
                        settingsRow(icon: "cpu", tint: p.cyan, title: "PC 节点与智能体矩阵", divider: false) {
                            Text("\(store.computers.count) 台在线 · \(store.selectedAgent.kind.shortTag)")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(p.cyan)
                        } action: { store.settingsSubpage = .nodes }

                        settingsRow(icon: "network", tint: p.emerald, title: "PC 网关与接入方式", divider: true) {
                            Text(store.connectionConfig.useMockGateway ? "Mock 演示" : "真实直连")
                                .font(.system(size: 12.5))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .gateway }

                        settingsRow(icon: "chart.pie", tint: p.violet, title: "能力配额与用量", divider: true) {
                            Text("\(store.quotas.count) 项统计")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .quotas }
                    }

                    // Group 3
                    groupSection(title: "记忆与安全") {
                        settingsRow(icon: "brain.head.profile", tint: p.violet, title: "长期个人记忆", divider: false) {
                            Text(store.memoryEnabled ? "已开启 · \(store.memories.count) 条" : "已关闭")
                                .font(.system(size: 12.5))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .memory }

                        settingsRow(icon: "checkmark.shield", tint: p.ember, title: "安全与审批策略", divider: true) {
                            Text(store.requireApprovalForHighRisk ? "高危拦截确认" : "全部直通")
                                .font(.system(size: 12.5))
                                .foregroundColor(p.ink2)
                        } action: { store.settingsSubpage = .security }
                    }

                    // Group 4
                    groupSection(title: "系统") {
                        settingsRow(icon: "info.circle", tint: p.ink2, title: "协议与版本信息", divider: false) {
                            Text("Apple v1.0 · v2")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(p.ink3)
                        } action: { store.settingsSubpage = .about }
                    }
                }
                .padding(16)
            }
        }
        .background(p.bg)
    }

    @ViewBuilder
    private func groupSection<C: View>(title: String, @ViewBuilder content: @escaping () -> C) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(p.ink3)
                .padding(.horizontal, 6)
            ObsidianCard(cornerRadius: 18) {
                VStack(spacing: 0) { content() }
            }
        }
    }

    @ViewBuilder
    private func settingsRow<T: View>(icon: String, tint: Color, title: String, divider: Bool, @ViewBuilder trailing: () -> T, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            if divider {
                Divider().background(p.hairline).padding(.leading, 46)
            }
            Button(action: action) {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(tint)
                        .frame(width: 22)
                    Text(title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(p.ink1)
                    Spacer()
                    trailing()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundColor(p.ink3)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

private struct SettingsSubpageView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    let subpage: SettingsSubpage

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { store.settingsSubpage = nil } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(p.ink1)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    Text(subpage.title).font(.system(size: 16, weight: .bold)).foregroundColor(p.ink1)
                    Text(subpage.subtitle).font(.system(size: 11.5)).foregroundColor(p.ink2).lineLimit(1)
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)

            Divider().background(p.hairline)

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
        .background(p.bg)
    }

    private var nodesMatrixContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            ObsidianCard(cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("PC 节点").font(.system(size: 13, weight: .semibold)).foregroundColor(p.ink2)
                    ForEach(store.computers) { c in
                        let sel = c.id == store.selectedComputerId
                        Button { store.selectComputer(c.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.name).font(.system(size: 13.5, weight: .semibold)).foregroundColor(p.ink1)
                                    Text(c.os).font(.system(size: 11)).foregroundColor(p.ink3)
                                }
                                Spacer()
                                Text("\(c.latencyMs)ms").font(.system(size: 11, design: .monospaced)).foregroundColor(p.emerald)
                                if sel { Image(systemName: "checkmark.circle.fill").foregroundColor(p.cyan) }
                            }
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12).fill(sel ? p.surface2 : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }

            ObsidianCard(cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("PC 智能体运行时").font(.system(size: 13, weight: .semibold)).foregroundColor(p.ink2)
                    ForEach(store.agents) { ag in
                        let sel = ag.id == store.selectedAgentId
                        Button { store.selectAgent(ag.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(ag.displayName).font(.system(size: 13.5, weight: .semibold)).foregroundColor(p.ink1)
                                        AgentKindBadge(kind: ag.kind)
                                    }
                                    Text("\(ag.model) · \(ag.cliVersion)").font(.system(size: 11, design: .monospaced)).foregroundColor(p.ink3)
                                }
                                Spacer()
                                if sel { Image(systemName: "checkmark.circle.fill").foregroundColor(p.emerald) }
                            }
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12).fill(sel ? p.surface2 : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }

            ObsidianCard(cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("回复风格矩阵").font(.system(size: 13, weight: .semibold)).foregroundColor(p.ink2)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("直给度").font(.system(size: 12)).foregroundColor(p.ink2)
                            Spacer()
                            Text("\(Int(store.directnessX * 100))%").font(.system(size: 11.5, design: .monospaced)).foregroundColor(p.cyan)
                        }
                        Slider(value: $store.directnessX, in: 0...1).tint(p.cyan)
                            .onChange(of: store.directnessX) { _, _ in store.scheduleSave() }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("技术深度").font(.system(size: 12)).foregroundColor(p.ink2)
                            Spacer()
                            Text("\(Int(store.depthY * 100))%").font(.system(size: 11.5, design: .monospaced)).foregroundColor(p.violet)
                        }
                        Slider(value: $store.depthY, in: 0...1).tint(p.violet)
                            .onChange(of: store.depthY) { _, _ in store.scheduleSave() }
                    }
                }
                .padding(14)
            }
        }
    }

    private var gatewayConfigContent: some View {
        ObsidianCard(cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("传输协议").font(.system(size: 14, weight: .semibold)).foregroundColor(p.ink1)
                    Spacer()
                    Text(store.connectionConfig.useMockGateway ? "Mock 演示" : "真实直连")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(p.cyan)
                }

                HStack(spacing: 8) {
                    ForEach(PcTransportMode.allCases, id: \.self) { mode in
                        let on = store.connectionConfig.transportMode == mode
                        Button {
                            store.connectionConfig.transportMode = mode
                            store.scheduleSave()
                        } label: {
                            Text(mode.label)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(on ? p.ctaFg : p.ink2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 11).fill(on ? p.ctaBg : p.surface2))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Toggle(isOn: Binding(
                    get: { store.connectionConfig.useMockGateway },
                    set: { store.connectionConfig.useMockGateway = $0; store.scheduleSave() }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("内置 Mock 网关演示").font(.system(size: 13)).foregroundColor(p.ink1)
                        Text("关闭后直连 LAN / Tailscale 真实 PC 节点").font(.system(size: 11)).foregroundColor(p.ink3)
                    }
                }
                .tint(p.cyan)

                VStack(alignment: .leading, spacing: 5) {
                    Text("PC 网关地址（LAN / Tailscale / 本机）").font(.system(size: 11.5)).foregroundColor(p.ink2)
                    TextField("http://192.168.13.76:8787", text: $store.connectionConfig.baseUrl)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(p.ink1)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(p.surface2))
                        .onChange(of: store.connectionConfig.baseUrl) { _, _ in store.scheduleSave() }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Pairing Bearer Token").font(.system(size: 11.5)).foregroundColor(p.ink2)
                    TextField("herdr_lan_token_k7", text: $store.connectionConfig.pairingToken)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(p.ink1)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(p.surface2))
                        .onChange(of: store.connectionConfig.pairingToken) { _, _ in store.scheduleSave() }
                }

                Button {
                    Task { await store.testConnection(silent: false) }
                } label: {
                    Text("测试连接并同步 PC 智能体")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(p.ctaFg)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 13).fill(p.ctaBg))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
    }

    private var quotasContent: some View {
        ObsidianCard(cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text("能力配额环形仪表").font(.system(size: 14, weight: .semibold)).foregroundColor(p.ink1)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(store.quotas) { q in
                        let accent = p.accent(forKey: q.accentKey)
                        VStack(spacing: 8) {
                            ZStack {
                                Circle().stroke(p.surface3, lineWidth: 6).frame(width: 56, height: 56)
                                Circle()
                                    .trim(from: 0, to: CGFloat(q.percent) / 100.0)
                                    .stroke(accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                    .frame(width: 56, height: 56)
                                Text("\(q.percent)%").font(.system(size: 11.5, weight: .bold, design: .monospaced)).foregroundColor(p.ink1)
                            }
                            Text(q.label).font(.system(size: 12, weight: .semibold)).foregroundColor(p.ink1)
                            Text("\(q.usedLabel) / \(q.totalLabel)").font(.system(size: 10.5, design: .monospaced)).foregroundColor(p.ink3)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(p.surface2))
                    }
                }
            }
            .padding(16)
        }
    }

    private var memoryContent: some View {
        VStack(spacing: 12) {
            ObsidianCard(cornerRadius: 18) {
                Toggle(isOn: $store.memoryEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用跨会话长期记忆").font(.system(size: 14, weight: .semibold)).foregroundColor(p.ink1)
                        Text("透明可见，支持单条立即擦除").font(.system(size: 11.5)).foregroundColor(p.ink3)
                    }
                }
                .tint(p.violet)
                .padding(16)
                .onChange(of: store.memoryEnabled) { _, _ in store.scheduleSave() }
            }

            ObsidianCard(cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("记忆台账 (\(store.memories.count))").font(.system(size: 12, weight: .semibold)).foregroundColor(p.ink2)
                    if store.memories.isEmpty {
                        Text("已清空所有长期记忆").font(.system(size: 12.5)).foregroundColor(p.ink3)
                    } else {
                        ForEach(store.memories) { mem in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mem.text).font(.system(size: 12.5)).foregroundColor(p.ink1)
                                    Text("更新于 \(mem.updatedAt)").font(.system(size: 10.5)).foregroundColor(p.ink3)
                                }
                                Spacer()
                                Button { store.deleteMemory(mem.id) } label: {
                                    Image(systemName: "trash").foregroundColor(p.rose)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12).fill(p.surface2))
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    private var securityContent: some View {
        ObsidianCard(cornerRadius: 20) {
            VStack(spacing: 14) {
                Toggle(isOn: $store.requireApprovalForHighRisk) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("高风险命令执行前拦截审批").font(.system(size: 13.5, weight: .medium)).foregroundColor(p.ink1)
                        Text("Shell / git push / 删除前推送一键批准或拒绝（无需生物识别）").font(.system(size: 11)).foregroundColor(p.ink3)
                    }
                }
                .tint(p.ember)
                .onChange(of: store.requireApprovalForHighRisk) { _, _ in store.scheduleSave() }

                Divider().background(p.hairline)

                Toggle(isOn: $store.autoApproveReadOnly) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("只读工具调用自动放行").font(.system(size: 13.5, weight: .medium)).foregroundColor(p.ink1)
                        Text("Read / Grep / GitStatus 无需审批打断").font(.system(size: 11)).foregroundColor(p.ink3)
                    }
                }
                .tint(p.emerald)
                .onChange(of: store.autoApproveReadOnly) { _, _ in store.scheduleSave() }
            }
            .padding(16)
        }
    }

    private var aboutContent: some View {
        ObsidianCard(cornerRadius: 20) {
            VStack(spacing: 12) {
                let rows: [(String, String)] = [
                    ("应用版本", "v1.0.0 (Apple SwiftUI Universal)"),
                    ("支持平台", "iPhone (iOS 17+) · iPad · macOS 14+"),
                    ("网关协议", "PC Gateway Protocol v2.2"),
                    ("在线主机", "\(store.selectedComputer.name) (\(store.selectedComputer.latencyMs)ms)"),
                    ("当前配色", "\(store.themeMode.label) (\(store.themeMode.subtitle))")
                ]
                ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                    if idx > 0 { Divider().background(p.hairline) }
                    HStack {
                        Text(row.0).font(.system(size: 13)).foregroundColor(p.ink2)
                        Spacer()
                        Text(row.1).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundColor(p.ink1)
                    }
                }
            }
            .padding(16)
        }
    }
}
