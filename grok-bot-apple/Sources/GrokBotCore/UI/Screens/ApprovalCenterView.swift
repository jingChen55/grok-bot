import SwiftUI

public struct ApprovalCenterView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore
    @StateObject private var filter = LocalValue("ALL")

    private var pendingApprovals: [ApprovalRequest] { store.approvals.filter { $0.status == .PENDING } }
    private var resolvedApprovals: [ApprovalRequest] { store.approvals.filter { $0.status != .PENDING } }
    private var activeRuns: [PcBackgroundRun] { store.backgroundRuns.filter { $0.status == "running" || $0.status == "waiting_approval" } }
    private var completedRuns: [PcBackgroundRun] { store.backgroundRuns.filter { $0.status != "running" && $0.status != "waiting_approval" } }

    public var body: some View {
        VStack(spacing: 0) {
            header
            filterBar
            GrokHairline()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if (filter.value == "ALL" || filter.value == "PENDING") && !pendingApprovals.isEmpty {
                        HStack(spacing: 7) {
                            GrokStatusDot(color: p.ember, size: 7)
                            Text("需你批准 · 高危工具拦截")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(p.ember)
                            Spacer()
                            Text("\(pendingApprovals.count)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundColor(p.ember)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(p.ember.opacity(0.14)))
                        }
                        .padding(.horizontal, 2)
                        ForEach(pendingApprovals) { req in
                            ApprovalCardView(
                                request: req,
                                onApprove: { store.resolveApproval(approvalId: req.id, approve: true) },
                                onDeny: { store.resolveApproval(approvalId: req.id, approve: false) }
                            )
                        }
                    } else if filter.value == "PENDING" {
                        emptyCard(icon: "checkmark.shield.fill", tint: p.emerald, title: "当前没有待处理的高危审批", detail: "PC 端执行安全，无需额外确认")
                    }

                    if filter.value == "ALL" || filter.value == "RUNNING" {
                        GrokSectionHeader(
                            title: "PC 后台运行任务",
                            detail: "\(activeRuns.count) 项活跃",
                            icon: "bolt.fill",
                            tint: p.cyan
                        )
                        .padding(.top, 4)
                        if activeRuns.isEmpty {
                            emptyCard(icon: "pause.circle", tint: p.ink3, title: "当前没有正在运行的后台任务", detail: "任务开始后会实时同步进度与日志尾部")
                        } else {
                            ForEach(activeRuns) { run in
                                BackgroundRunCardView(run: run) { store.cancelBackgroundRun(run.id) }
                            }
                        }
                    }

                    if filter.value == "ALL" || filter.value == "AUDIT" {
                        GrokSectionHeader(
                            title: "执行与审批审计日志",
                            detail: "\(completedRuns.count + resolvedApprovals.count) 条记录",
                            icon: "list.bullet.rectangle",
                            tint: p.violet
                        )
                        .padding(.top, 4)
                        ForEach(completedRuns) { run in
                            BackgroundRunCardView(run: run, onCancel: nil)
                        }
                        ForEach(resolvedApprovals) { req in
                            ApprovalCardView(request: req, onApprove: {}, onDeny: {})
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(Color.clear)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("PC 任务与审批")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(p.ink1)
                        .tracking(-0.4)
                    HStack(spacing: 5) {
                        GrokStatusDot(color: store.pcOnline ? p.emerald : p.rose, size: 5.5)
                        Text("待审 \(pendingApprovals.count) · 运行中 \(activeRuns.count) · 实时同步")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(p.ink2)
                    }
                }
                Spacer(minLength: 6)
                Button {
                    store.triggerRemoteTestApproval()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("发锁屏通知")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(p.cyan)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .grokGlassCapsule(fill: p.cyan.opacity(0.12), border: p.cyan.opacity(0.30))
                }
                .buttonStyle(GrokPressStyle(scale: 0.94))
            }

            HStack(spacing: 8) {
                statTile(icon: "lock.shield.fill", label: "待审批", value: "\(pendingApprovals.count)", tint: p.ember)
                statTile(icon: "bolt.fill", label: "运行中", value: "\(activeRuns.count)", tint: p.cyan)
                statTile(icon: "checkmark.seal.fill", label: "已完成", value: "\(completedRuns.count)", tint: p.emerald)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private func statTile(icon: String, label: String, value: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(tint)
                .grokIconTile(tint: tint, size: 26, radius: 8)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundColor(p.ink1)
                Text(label)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(p.ink3)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .grokPanel(cornerRadius: 13, fill: p.surface1.opacity(p.isDark ? 0.84 : 0.92), shadow: 6)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                let pills = [
                    ("ALL", "全部"),
                    ("PENDING", "待审批 (\(pendingApprovals.count))"),
                    ("RUNNING", "运行中 (\(activeRuns.count))"),
                    ("AUDIT", "审计日志")
                ]
                ForEach(pills, id: \.0) { key, label in
                    let on = filter.value == key
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                            filter.value = key
                        }
                    } label: {
                        Text(label)
                            .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                            .foregroundColor(on ? p.ctaFg : p.ink2)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(on ? p.ctaBg : p.surface1.opacity(p.isDark ? 0.55 : 0.75))
                                    .overlay(
                                        Capsule().strokeBorder(on ? p.specular : p.hairline, lineWidth: 0.8)
                                    )
                            )
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.95))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 11)
        }
    }

    private func emptyCard(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(tint)
                .grokIconTile(tint: tint, size: 34, radius: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(p.ink1)
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundColor(p.ink3)
            }
            Spacer()
        }
        .padding(14)
        .grokPanel(cornerRadius: 16, fill: p.surface1.opacity(0.78), shadow: 7)
    }
}

public struct ApprovalCardView: View {
    @Environment(\.grokPalette) private var p
    let request: ApprovalRequest
    let onApprove: () -> Void
    let onDeny: () -> Void

    public var body: some View {
        let riskColor: Color = request.riskLevel == .HIGH ? p.ember : (request.riskLevel == .MEDIUM ? p.violet : p.emerald)
        let pending = request.status == .PENDING
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 9) {
                Image(systemName: request.riskLevel == .HIGH ? "exclamationmark.shield.fill" : "shield.lefthalf.filled")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(riskColor)
                    .grokIconTile(tint: riskColor, size: 32, radius: 10)
                VStack(alignment: .leading, spacing: 1.5) {
                    HStack(spacing: 6) {
                        Text(request.agentName)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(p.ink1)
                        Text(request.riskLevel.rawValue)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(riskColor)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(riskColor.opacity(0.14)))
                    }
                    Text("\(request.toolName) · \(request.paneRef)")
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink3)
                }
                Spacer()
                HStack(spacing: 4) {
                    Circle().fill(statusColor).frame(width: 5, height: 5)
                    Text(statusText)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(statusColor)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Capsule().fill(statusColor.opacity(0.11)))
                .overlay(Capsule().strokeBorder(statusColor.opacity(0.22), lineWidth: 0.75))
            }

            Text(request.title)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundColor(p.ink1)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text("$")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(p.emerald.opacity(0.75))
                    Text(request.commandPreview)
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.emerald)
                        .lineLimit(2)
                        .textSelection(.enabled)
                }
                GrokHairline()
                    .opacity(0.4)
                HStack(spacing: 5) {
                    Image(systemName: "folder")
                        .font(.system(size: 9))
                        .foregroundColor(Color(argb: 0xFF6B7280))
                    Text(request.workspacePath)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(argb: 0xFF8B949E))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [p.codeBg, p.codeBg.opacity(0.92)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.16), p.hairlineStrong],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )

            HStack(spacing: 6) {
                if !request.scopes.isEmpty {
                    GrokPill(text: request.scopes.joined(separator: " · "), tint: p.cyan, icon: "scope")
                }
                if request.expiresInSec > 0 && pending {
                    GrokPill(text: "\(request.expiresInSec)s 过期", tint: p.ember, icon: "timer")
                }
                if request.requireBiometric {
                    GrokPill(text: "需生物识别", tint: p.violet, icon: "faceid")
                }
                Spacer(minLength: 0)
            }

            if pending {
                HStack(spacing: 10) {
                    Button(action: onDeny) {
                        HStack(spacing: 5) {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .bold))
                            Text("拒绝拦截")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundColor(p.rose)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.rose.opacity(0.09)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(p.rose.opacity(0.38), lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.97))

                    Button(action: onApprove) {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                            Text("批准执行")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundColor(p.ctaFg)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(p.ctaBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(p.specular, lineWidth: 0.75)
                                )
                                .shadow(color: p.floatingShadow, radius: 10, y: 4)
                        )
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.97))
                }
            }
        }
        .padding(14)
        .grokPanel(
            cornerRadius: 19,
            fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96),
            border: pending ? riskColor.opacity(0.42) : nil,
            shadow: pending ? 15 : 8
        )
    }

    private var statusText: String {
        switch request.status {
        case .PENDING: return "待审批"
        case .APPROVED: return "已放行"
        case .DENIED: return "已拒绝"
        case .EXPIRED: return "已超时"
        }
    }

    private var statusColor: Color {
        switch request.status {
        case .PENDING: return p.ember
        case .APPROVED: return p.emerald
        case .DENIED: return p.rose
        case .EXPIRED: return p.ink3
        }
    }
}

private struct BackgroundRunCardView: View {
    @Environment(\.grokPalette) private var p
    let run: PcBackgroundRun
    let onCancel: (() -> Void)?

    var body: some View {
        let (label, color): (String, Color) = {
            switch run.status {
            case "running": return ("运行中 \(Int(run.progress * 100))%", p.cyan)
            case "waiting_approval": return ("等待审批", p.ember)
            case "completed": return ("已完成", p.emerald)
            default: return ("已终止", p.rose)
            }
        }()

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                AgentKindBadge(kind: run.agentKind)
                Text(run.title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(p.ink1)
                    .lineLimit(1)
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Circle().fill(color).frame(width: 5, height: 5)
                    Text(label)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(color)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Capsule().fill(color.opacity(0.11)))
                .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.75))
            }

            HStack(spacing: 6) {
                Image(systemName: "folder")
                    .font(.system(size: 9))
                    .foregroundColor(p.ink3)
                Text("\(run.workspaceName) · \(run.paneRef)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(p.ink3)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "clock")
                    .font(.system(size: 9))
                    .foregroundColor(p.ink3)
                Text(run.elapsedLabel)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(p.ink3)
            }

            if run.status == "running" || run.status == "waiting_approval" {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(p.surface2.opacity(0.9))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [color.opacity(0.95), color.opacity(0.55)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, geo.size.width * CGFloat(min(max(run.progress, 0), 1))))
                            .shadow(color: color.opacity(0.45), radius: 4)
                    }
                }
                .frame(height: 5)
                .animation(.spring(response: 0.45, dampingFraction: 0.85), value: run.progress)
            }

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "terminal")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(color.opacity(0.8))
                    .padding(.top, 2)
                Text(run.logTail)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(run.status == "completed" ? p.emerald : (run.status == "blocked" ? p.rose : Color(argb: 0xFFD1D5DB)))
                    .lineSpacing(2)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(p.codeBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.07), lineWidth: 0.75)
            )

            if run.status == "running", let onCancel {
                HStack {
                    Spacer()
                    Button(action: onCancel) {
                        HStack(spacing: 4) {
                            Image(systemName: "stop.circle")
                                .font(.system(size: 11, weight: .semibold))
                            Text("终止任务")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(p.rose)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(p.rose.opacity(0.09)))
                        .overlay(Capsule().strokeBorder(p.rose.opacity(0.28), lineWidth: 0.75))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.94))
                }
            }
        }
        .padding(14)
        .grokPanel(cornerRadius: 17, fill: p.surface1.opacity(p.isDark ? 0.88 : 0.95), shadow: 9)
    }
}
