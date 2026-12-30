import Foundation

public enum GatewayClientError: LocalizedError {
    case invalidURL(String)
    case httpStatus(Int, String)
    case unreachable(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let s): return "无效网关地址: \(s)"
        case .httpStatus(let code, let msg): return "HTTP \(code): \(msg)"
        case .unreachable(let detail): return "无法连接 PC 网关: \(detail)"
        }
    }
}

public actor LivePcGatewayClient {
    private let shortSession: URLSession
    private let streamSession: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    private var lastReachableBaseUrl: String?

    public static let localhostBridgeUrl = "http://127.0.0.1:8787"

    public init() {
        let shortCfg = URLSessionConfiguration.default
        shortCfg.timeoutIntervalForRequest = 8
        shortCfg.timeoutIntervalForResource = 16
        self.shortSession = URLSession(configuration: shortCfg)

        let streamCfg = URLSessionConfiguration.default
        streamCfg.timeoutIntervalForRequest = 300
        streamCfg.timeoutIntervalForResource = 600
        self.streamSession = URLSession(configuration: streamCfg)

        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
    }

    private func candidateBaseUrls(for config: ConnectionConfig) -> [String] {
        let primary = config.baseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        var list: [String] = []
        if let cached = lastReachableBaseUrl, cached == primary || cached == Self.localhostBridgeUrl {
            list.append(cached)
        }
        if !primary.isEmpty, !list.contains(primary) {
            list.append(primary)
        }
        if !list.contains(Self.localhostBridgeUrl) {
            list.append(Self.localhostBridgeUrl)
        }
        return list
    }

    private func makeRequest(
        baseUrl: String,
        path: String,
        method: String,
        config: ConnectionConfig,
        body: Data? = nil,
        contentType: String = "application/json; charset=utf-8",
        accept: String? = nil
    ) throws -> URLRequest {
        guard let url = URL(string: "\(baseUrl)\(path)") else {
            throw GatewayClientError.invalidURL("\(baseUrl)\(path)")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(config.pairingToken)", forHTTPHeaderField: "Authorization")
        req.setValue(config.transportMode.rawValue, forHTTPHeaderField: "X-Transport-Mode")
        if let accept {
            req.setValue(accept, forHTTPHeaderField: "Accept")
        }
        if let body {
            req.httpBody = body
            req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    private func requestJSON<T: Decodable>(
        path: String,
        method: String = "GET",
        config: ConnectionConfig,
        body: Data? = nil,
        contentType: String = "application/json; charset=utf-8"
    ) async throws -> T {
        var lastErr: Error = GatewayClientError.unreachable(config.baseUrl)
        for base in candidateBaseUrls(for: config) {
            do {
                let req = try makeRequest(baseUrl: base, path: path, method: method, config: config, body: body, contentType: contentType)
                let (data, response) = try await shortSession.data(for: req)
                guard let http = response as? HTTPURLResponse else {
                    throw GatewayClientError.unreachable("非 HTTP 响应")
                }
                guard (200...299).contains(http.statusCode) else {
                    let msg = serverErrorMessage(from: data, response: http)
                    throw GatewayClientError.httpStatus(http.statusCode, msg)
                }
                lastReachableBaseUrl = base
                return try decoder.decode(T.self, from: data)
            } catch let err as GatewayClientError {
                if case .httpStatus = err { throw err }
                lastErr = err
            } catch {
                lastErr = error
            }
        }
        throw lastErr
    }

    private func requestVoid(
        path: String,
        method: String = "POST",
        config: ConnectionConfig,
        body: Data? = nil
    ) async throws {
        var lastErr: Error = GatewayClientError.unreachable(config.baseUrl)
        for base in candidateBaseUrls(for: config) {
            do {
                let req = try makeRequest(baseUrl: base, path: path, method: method, config: config, body: body)
                let (data, response) = try await shortSession.data(for: req)
                guard let http = response as? HTTPURLResponse else {
                    throw GatewayClientError.unreachable("非 HTTP 响应")
                }
                guard (200...299).contains(http.statusCode) else {
                    let msg = serverErrorMessage(from: data, response: http)
                    throw GatewayClientError.httpStatus(http.statusCode, msg)
                }
                lastReachableBaseUrl = base
                return
            } catch let err as GatewayClientError {
                if case .httpStatus = err { throw err }
                lastErr = err
            } catch {
                lastErr = error
            }
        }
        throw lastErr
    }

    private func serverErrorMessage(from data: Data, response: HTTPURLResponse) -> String {
        struct ErrorEnvelope: Decodable {
            let error: String?
        }
        if let envelope = try? decoder.decode(ErrorEnvelope.self, from: data),
           let message = envelope.error?.trimmingCharacters(in: .whitespacesAndNewlines),
           !message.isEmpty {
            return message
        }
        let raw = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !raw.isEmpty { return raw }
        return HTTPURLResponse.localizedString(forStatusCode: response.statusCode)
    }

    public func checkHealth(config: ConnectionConfig) async throws -> GatewayHealthResponse {
        try await requestJSON(path: "/v1/health", method: "GET", config: config)
    }

    public func fetchWorkspaces(config: ConnectionConfig) async throws -> [PcWorkspace] {
        let response: PcWorkspaceListResponse = try await requestJSON(
            path: "/v1/workspaces",
            method: "GET",
            config: config
        )
        return response.workspaces
    }

    public func addWorkspace(
        config: ConnectionConfig,
        path: String,
        name: String? = nil,
        createIfMissing: Bool = false,
        initGit: Bool = false
    ) async throws -> PcWorkspaceMutationResponse {
        struct Payload: Encodable {
            let path: String
            let name: String?
            let createIfMissing: Bool
            let initGit: Bool
        }
        let data = try encoder.encode(
            Payload(path: path, name: name, createIfMissing: createIfMissing, initGit: initGit)
        )
        return try await requestJSON(path: "/v1/workspaces", method: "POST", config: config, body: data)
    }

    public func removeWorkspace(
        config: ConnectionConfig,
        workspaceId: String
    ) async throws -> PcWorkspaceMutationResponse {
        let encodedId = workspaceId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? workspaceId
        return try await requestJSON(
            path: "/v1/workspaces/\(encodedId)",
            method: "DELETE",
            config: config
        )
    }

    public func fetchRunsAndApprovals(config: ConnectionConfig) async throws -> RunsSyncResponse {
        try await requestJSON(path: "/v1/runs", method: "GET", config: config)
    }

    public func cancelRun(config: ConnectionConfig, runId: String) async throws {
        try await requestVoid(path: "/v1/runs/\(runId)/cancel", method: "POST", config: config, body: Data("{}".utf8))
    }

    public func submitApprovalDecision(
        config: ConnectionConfig,
        approvalId: String,
        payload: ApprovalDecisionPayload
    ) async throws {
        let data = try encoder.encode(payload)
        try await requestVoid(path: "/v1/approvals/\(approvalId)/decision", method: "POST", config: config, body: data)
    }

    public func createRemoteTestApproval(
        config: ConnectionConfig,
        agentId: String,
        workspaceId: String
    ) async throws -> ApprovalRequest {
        struct Payload: Encodable { let agentId: String; let workspaceId: String }
        let data = try encoder.encode(Payload(agentId: agentId, workspaceId: workspaceId))
        return try await requestJSON(path: "/v1/approvals/test", method: "POST", config: config, body: data)
    }

    public func fetchPulseStories(config: ConnectionConfig, forceRefresh: Bool = false) async throws -> [PulseStory] {
        let suffix = forceRefresh ? "?refresh=1" : ""
        let feed: PulseFeedResponse = try await requestJSON(path: "/v1/pulse\(suffix)", method: "GET", config: config)
        return feed.stories
    }

    public func enhanceAuroraPrompt(config: ConnectionConfig, prompt: String, style: String) async throws -> String {
        struct Payload: Encodable { let prompt: String; let style: String }
        let data = try encoder.encode(Payload(prompt: prompt, style: style))
        let res: AuroraEnhanceResponse = try await requestJSON(path: "/v1/aurora/enhance", method: "POST", config: config, body: data)
        return res.prompt
    }

    public func generateAuroraArtwork(
        config: ConnectionConfig,
        prompt: String,
        style: String,
        ratio: String,
        quality: String
    ) async throws -> AuroraArtwork {
        struct Payload: Encodable { let prompt: String; let style: String; let ratio: String; let quality: String }
        let data = try encoder.encode(Payload(prompt: prompt, style: style, ratio: ratio, quality: quality))
        return try await requestJSON(path: "/v1/aurora/generate", method: "POST", config: config, body: data)
    }

    public func transcribeVoiceAudio(
        config: ConnectionConfig,
        audioBytes: Data,
        ext: String = "m4a"
    ) async throws -> String {
        let res: VoiceTranscribeResponse = try await requestJSON(
            path: "/v1/voice/transcribe?ext=\(ext)",
            method: "POST",
            config: config,
            body: audioBytes,
            contentType: "application/octet-stream"
        )
        return res.text
    }

    public func streamMessage(
        config: ConnectionConfig,
        sessionId: String,
        request: SendMessageRequest
    ) -> AsyncStream<GatewayEvent> {
        let candidates = candidateBaseUrls(for: config)
        let encodedBody = try? encoder.encode(request)
        let decoder = self.decoder
        let streamSession = self.streamSession

        return AsyncStream { continuation in
            let task = Task {
                guard let body = encodedBody else {
                    continuation.yield(.error("请求序列化失败"))
                    continuation.finish()
                    return
                }

                var opened = false
                var lastErrMsg = "无法连接 PC 网关"

                for base in candidates {
                    if Task.isCancelled { break }
                    do {
                        let req = try self.makeRequest(
                            baseUrl: base,
                            path: "/v1/sessions/\(sessionId)/messages:stream",
                            method: "POST",
                            config: config,
                            body: body,
                            accept: "text/event-stream"
                        )
                        let (bytes, response) = try await streamSession.bytes(for: req)
                        guard let http = response as? HTTPURLResponse else {
                            lastErrMsg = "非 HTTP 响应"
                            continue
                        }
                        guard (200...299).contains(http.statusCode) else {
                            continuation.yield(.error("PC 网关拒绝连接 (HTTP \(http.statusCode))"))
                            continuation.finish()
                            return
                        }

                        opened = true
                        self.setLastReachable(base)
                        var completedNormally = false

                        for try await line in bytes.lines {
                            if Task.isCancelled { break }
                            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard trimmed.hasPrefix("data: ") else { continue }
                            let jsonStr = String(trimmed.dropFirst(6))
                            guard let data = jsonStr.data(using: .utf8),
                                  let frame = try? decoder.decode(WireGatewayFrame.self, from: data) else {
                                continue
                            }
                            switch frame.type {
                            case "run_started":
                                continuation.yield(.runStarted(runId: frame.runId ?? "", agentId: frame.agentId ?? request.agentId))
                            case "thinking_delta":
                                if let step = frame.step { continuation.yield(.thinkingStep(step)) }
                            case "tool_call":
                                if let tc = frame.toolCall { continuation.yield(.toolTrace(tc)) }
                            case "approval_required":
                                if let apr = frame.approval { continuation.yield(.approvalNeeded(apr)) }
                            case "content_delta":
                                if let delta = frame.delta { continuation.yield(.contentDelta(delta)) }
                            case "code_artifact":
                                if let art = frame.artifact { continuation.yield(.codeReady(art)) }
                            case "run_completed":
                                completedNormally = true
                                continuation.yield(.runCompleted(elapsedSec: frame.elapsedSec ?? 0))
                                continuation.finish()
                                return
                            case "error":
                                completedNormally = true
                                continuation.yield(.error(frame.message ?? "PC Gateway Error"))
                                continuation.finish()
                                return
                            default:
                                break
                            }
                        }

                        if !completedNormally && !Task.isCancelled {
                            continuation.yield(.runCompleted(elapsedSec: 0))
                        }
                        continuation.finish()
                        return
                    } catch {
                        lastErrMsg = error.localizedDescription
                    }
                }

                if !opened && !Task.isCancelled {
                    continuation.yield(.error(lastErrMsg))
                }
                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func setLastReachable(_ url: String) {
        lastReachableBaseUrl = url
    }
}
