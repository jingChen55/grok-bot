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
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("PC 任务与审批")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(p.ink1)
                    Text("待审 \(pendingApprovals.count) · 运行中 \(activeRuns.count) · 实时同步")
                        .font(.system(size: 12))
                        .foregroundColor(p.ink2)
                }
                Spacer()
                Button {
                    store.triggerRemoteTestApproval()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bell")
                            .font(.system(size: 12, weight: .semibold))
                        Text("发锁屏通知")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundColor(p.cyan)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(p.cyanSoft))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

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
                        Button { filter.value = key } label: {
                            Text(label)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(on ? p.ctaFg : p.ink2)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(on ? p.ctaBg : p.surface2))
                                .overlay(Capsule().stroke(on ? Color.clear : p.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }

            Divider().background(p.hairline)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if (filter.value == "ALL" || filter.value == "PENDING") && !pendingApprovals.isEmpty {
                        HStack(spacing: 6) {
                            Circle().fill(p.ember).frame(width: 7, height: 7)
                            Text("需你批准 · 高危工具拦截 (\(pendingApprovals.count))")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(p.ember)
                        }
                        ForEach(pendingApprovals) { req in
                            ApprovalCardView(
                                request: req,
                                onApprove: { store.resolveApproval(approvalId: req.id, approve: true) },
                                onDeny: { store.resolveApproval(approvalId: req.id, approve: false) }
                            )
                        }
                    } else if filter.value == "PENDING" {
                        ObsidianCard(cornerRadius: 16) {
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(p.emerald)
                                Text("当前没有待处理的高危审批").font(.system(size: 13)).foregroundColor(p.ink2)
                                Spacer()
                            }
                            .padding(16)
                        }
                    }

                    if filter.value == "ALL" || filter.value == "RUNNING" {
                        HStack {
                            Text("PC 后台运行任务").font(.system(size: 12, weight: .semibold)).foregroundColor(p.ink2)
                            Spacer()
                            Text("\(activeRuns.count) 项活跃").font(.system(size: 11, design: .monospaced)).foregroundColor(p.cyan)
                        }
                        if activeRuns.isEmpty {
                            ObsidianCard(cornerRadius: 16) {
                                Text("当前没有正在运行的后台任务")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(p.ink3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(16)
                            }
                        } else {
                            ForEach(activeRuns) { run in
                                BackgroundRunCardView(run: run) { store.cancelBackgroundRun(run.id) }
                            }
                        }
                    }

                    if filter.value == "ALL" || filter.value == "AUDIT" {
                        HStack {
                            Text("执行与审批审计日志").font(.system(size: 12, weight: .semibold)).foregroundColor(p.ink2)
                            Spacer()
                            Text("\(completedRuns.count + resolvedApprovals.count) 条记录").font(.system(size: 11, design: .monospaced)).foregroundColor(p.ink3)
                        }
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
        .background(p.bg)
    }
}

public struct ApprovalCardView: View {
    @Environment(\.grokPalette) private var p
    let request: ApprovalRequest
    let onApprove: () -> Void
    let onDeny: () -> Void

    public var body: some View {
        let riskColor: Color = request.riskLevel == .HIGH ? p.ember : (request.riskLevel == .MEDIUM ? p.violet : p.emerald)
        ObsidianCard(cornerRadius: 18, borderColor: request.status == .PENDING ? riskColor.opacity(0.55) : p.hairline) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    HStack(spacing: 7) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 13))
                            .foregroundColor(riskColor)
                        Text(request.agentName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(p.ink1)
                        Text(request.riskLevel.rawValue)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(riskColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(riskColor.opacity(0.14)))
                    }
                    Spacer()
                    Text(statusText)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(statusColor)
                }

                Text(request.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(p.ink1)

                VStack(alignment: .leading, spacing: 4) {
                    Text("$ \(request.commandPreview)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(p.emerald)
                    Text("cwd: \(request.workspacePath)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(p.ink3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12).fill(p.codeBg))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.hairlineStrong, lineWidth: 0.75))

                if request.status == .PENDING {
                    HStack(spacing: 10) {
                        Button(action: onDeny) {
                            Text("拒绝拦截")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(p.rose)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.rose.opacity(0.55), lineWidth: 1))
                        }
                        .buttonStyle(.plain)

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
                            .background(RoundedRectangle(cornerRadius: 12).fill(p.ctaBg))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
        }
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

        ObsidianCard(cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    AgentKindBadge(kind: run.agentKind)
                    Text(run.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.ink1)
                        .lineLimit(1)
                    Spacer()
                    Text(label)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(color)
                }

                HStack {
                    Text("\(run.workspaceName) · \(run.paneRef)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(p.ink3)
                    Spacer()
                    Text("耗时 \(run.elapsedLabel)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(p.ink3)
                }

                if run.status == "running" || run.status == "waiting_approval" {
                    ProgressView(value: run.progress)
                        .tint(color)
                }

                Text(run.logTail)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(run.status == "completed" ? p.emerald : (run.status == "blocked" ? p.rose : Color(argb: 0xFFD1D5DB)))
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 9).fill(p.codeBg))

                if run.status == "running", let onCancel {
                    HStack {
                        Spacer()
                        Button(action: onCancel) {
                            Text("终止任务 (SIGINT)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(p.rose)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
        }
    }
}
