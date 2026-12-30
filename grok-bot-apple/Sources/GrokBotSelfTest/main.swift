import Foundation
import GrokBotCore

@main
struct GrokBotSelfTest {
    static func assertCheck(_ cond: Bool, _ id: String, _ name: String, _ detail: String) throws {
        print("[\(cond ? "PASS" : "FAIL")] \(id) \(name) -> \(detail)")
        if !cond {
            throw NSError(domain: "GrokBotSelfTest", code: 1, userInfo: [NSLocalizedDescriptionKey: "\(id) failed: \(detail)"])
        }
    }

    static func main() async {
        do {
            // 1. All 12 themes (8 dark + 4 light)
            let darkCnt = AppThemeMode.allCases.filter(\.isDark).count
            let lightCnt = AppThemeMode.allCases.filter { !$0.isDark }.count
            let allMatch = AppThemeMode.allCases.allSatisfy { GrokPalette.palette(for: $0).isDark == $0.isDark }
            try assertCheck(
                AppThemeMode.allCases.count == 12 && darkCnt == 8 && lightCnt == 4 && allMatch,
                "AP-01", "12 套主题配色完整性校验",
                "total=\(AppThemeMode.allCases.count), dark=\(darkCnt), light=\(lightCnt)"
            )

            // 2. Local JSON persistence round-trip
            let tmpDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("GrokBotAppleTest_\(UUID().uuidString)", isDirectory: true)
            defer { try? FileManager.default.removeItem(at: tmpDir) }
            let storage = GrokLocalStorage(customDirectory: tmpDir)
            storage.save(PersistedAppState(
                themeModeRaw: AppThemeMode.MIDNIGHT.rawValue,
                connectionConfig: ConnectionConfig(baseUrl: "http://127.0.0.1:8787", pairingToken: "tok_apple", transportMode: .HERDR, useMockGateway: false),
                selectedAgentId: "claude-code",
                directnessX: 0.82,
                depthY: 0.91
            ))
            let loaded = storage.load()
            try assertCheck(
                loaded?.themeModeRaw == "MIDNIGHT" && loaded?.selectedAgentId == "claude-code" && loaded?.connectionConfig.pairingToken == "tok_apple",
                "AP-02", "本地 JSON 持久化写入与冷读校验",
                "theme=\(loaded?.themeModeRaw ?? "nil"), agent=\(loaded?.selectedAgentId ?? "nil")"
            )

            // 3. Live PC Gateway Health & Dynamic Discovery
            let client = LivePcGatewayClient()
            let config = ConnectionConfig(baseUrl: "http://127.0.0.1:8787", pairingToken: "herdr_lan_token_k7", transportMode: .HERDR, useMockGateway: false)
            let health = try await client.checkHealth(config: config)
            let onlineAgents = (health.agents ?? []).filter(\.online).map(\.id)
            try assertCheck(
                health.status == "ok" && !onlineAgents.isEmpty && !(health.workspaces ?? []).isEmpty,
                "AP-03", "PC 网关健康检查与节点/工作区动态同步",
                "host=\(health.hostname), agents=\(onlineAgents.joined(separator: ",")), ws=\(health.workspaces?.count ?? 0)"
            )

            // 4. Multi-Source Live Pulse
            let stories = try await client.fetchPulseStories(config: config, forceRefresh: false)
            let cats = Set(stories.map(\.category))
            try assertCheck(
                stories.count >= 3 && cats.count >= 2,
                "AP-04", "实时热脉多源拉取 (/v1/pulse)",
                "stories=\(stories.count), categories=\(cats.sorted().joined(separator: ","))"
            )

            // 5. Aurora Enhance + Generate
            let enhanced = try await client.enhanceAuroraPrompt(config: config, prompt: "钛金属控制台", style: "电影摄影")
            let art = try await client.generateAuroraArtwork(config: config, prompt: enhanced, style: "电影摄影", ratio: "1:1", quality: "2K")
            try assertCheck(
                enhanced.count > 10 && art.steps == 32,
                "AP-05", "Aurora 提示词润色与 2K 渲染生成",
                "enhancedLen=\(enhanced.count), artId=\(art.id), seed=\(art.seed)"
            )

            // 6. Real SSE Streaming + High-Risk /run Blocking Approval -> Approve -> Real Mac Execution
            let req = SendMessageRequest(
                agentId: "omp-main",
                computerId: "mac-local",
                workspaceId: "ws-1",
                paneRef: "herdr:p_84a1",
                prompt: "/run echo APPLE_SWIFT_E2E_OK && uname -s",
                options: RunOptions(thinkingEnabled: false, approvalPolicy: "ask_write_and_shell")
            )

            var sawApproval = false
            var approvalId = ""
            var streamedText = ""
            var sawArtifact = false
            var completed = false

            let stream = await client.streamMessage(config: config, sessionId: "apple-selftest", request: req)
            for await ev in stream {
                switch ev {
                case .approvalNeeded(let apr):
                    sawApproval = true
                    approvalId = apr.id
                    try await client.submitApprovalDecision(
                        config: config,
                        approvalId: apr.id,
                        payload: ApprovalDecisionPayload(decision: "approve", scope: "once", biometricVerified: false, deviceId: "AppleSelfTest")
                    )
                case .contentDelta(let d):
                    streamedText += d
                case .codeReady(let a):
                    if a.code.contains("APPLE_SWIFT_E2E_OK") && a.code.contains("Darwin") {
                        sawArtifact = true
                    }
                case .runCompleted:
                    completed = true
                case .error(let err):
                    throw NSError(domain: "SSE", code: 2, userInfo: [NSLocalizedDescriptionKey: err])
                default:
                    break
                }
            }

            try assertCheck(
                sawApproval && sawArtifact && completed && streamedText.contains("执行完成"),
                "AP-06", "原生 URLSession SSE + /run 阻塞审批 → 一键批准 → Mac 真实执行",
                "approvalId=\(approvalId), stdoutMatched=\(sawArtifact), completed=\(completed)"
            )

            // 7. Live Runs & Quotas Sync
            let synced = try await client.fetchRunsAndApprovals(config: config)
            try assertCheck(
                !synced.runs.isEmpty && synced.quotas.count == 4,
                "AP-07", "PC 后台运行任务、审批审计与配额同步 (/v1/runs)",
                "runs=\(synced.runs.count), approvals=\(synced.approvals.count), quotas=\(synced.quotas.count)"
            )

            // 8. SemVer Comparison & GitHub Releases Checker
            let semverOk = AppUpdateManager.isNewerVersion(remote: "v1.1.0", current: "1.0.0")
                && AppUpdateManager.isNewerVersion(remote: "1.0.1", current: "1.0.0")
                && !AppUpdateManager.isNewerVersion(remote: "v1.0.0", current: "1.0.0")
                && !AppUpdateManager.isNewerVersion(remote: "0.9.9", current: "1.0.0")
            try assertCheck(
                semverOk,
                "AP-08", "GitHub Releases SemVer 版本比较校验",
                "current=\(AppVersion.current), repo=\(AppVersion.githubRepo)"
            )

            print("\nAPPLE E2E SUMMARY: 8/8 PASSED")
        } catch {
            fputs("SELF-TEST FAILED: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }
}
