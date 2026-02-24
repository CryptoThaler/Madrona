import Foundation

// MARK: - Madrona API Client
// Connects to the Madrona middleware server via REST + WebSocket

actor MadronaAPIClient {

    // MARK: - Configuration

    struct Config {
        let baseURL: URL
        let wsURL: URL
        let apiKey: String

        static let local = Config(
            baseURL: URL(string: "http://localhost:3141/api")!,
            wsURL: URL(string: "ws://localhost:3141/ws")!,
            apiKey: "dev-key"
        )
    }

    private let config: Config
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    private var webSocketTask: URLSessionWebSocketTask?
    private var approvalContinuation: AsyncStream<ApprovalRequest>.Continuation?

    init(config: Config = .local) {
        self.config = config
        self.session = URLSession(configuration: .default)

        self.decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        self.encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
    }

    // MARK: - REST Endpoints

    /// Fetch all pending approval requests
    func fetchPending() async throws -> [ApprovalRequest] {
        let url = config.baseURL.appendingPathComponent("approvals")
        var request = URLRequest(url: url)
        request.setValue(config.apiKey, forHTTPHeaderField: "X-API-Key")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.serverError
        }

        let payloads = try decoder.decode([ApprovalRequestPayload].self, from: data)
        return payloads.map { $0.toApprovalRequest() }
    }

    /// Submit approval/denial response
    func respond(decision: ApprovalDecision) async throws {
        let url = config.baseURL
            .appendingPathComponent("approvals")
            .appendingPathComponent(decision.requestId.uuidString)
            .appendingPathComponent("respond")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.apiKey, forHTTPHeaderField: "X-API-Key")

        let payload = ApprovalResponsePayload(
            requestId: decision.requestId.uuidString,
            approved: decision.approved,
            message: decision.message,
            responseMode: decision.responseMode
        )
        request.httpBody = try encoder.encode(payload)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.serverError
        }
    }

    // MARK: - WebSocket (Real-time approval stream)

    /// Connect to WebSocket for live approval push
    func connectWebSocket() -> AsyncStream<ApprovalRequest> {
        let stream = AsyncStream<ApprovalRequest> { continuation in
            self.approvalContinuation = continuation

            continuation.onTermination = { @Sendable _ in
                Task { await self.disconnectWebSocket() }
            }
        }

        Task {
            var wsRequest = URLRequest(url: config.wsURL)
            wsRequest.setValue(config.apiKey, forHTTPHeaderField: "X-API-Key")

            let task = session.webSocketTask(with: wsRequest)
            self.webSocketTask = task
            task.resume()

            await listenForMessages()
        }

        return stream
    }

    func disconnectWebSocket() {
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        approvalContinuation?.finish()
        approvalContinuation = nil
    }

    private func listenForMessages() async {
        guard let task = webSocketTask else { return }

        do {
            while task.state == .running {
                let message = try await task.receive()

                switch message {
                case .string(let text):
                    if let data = text.data(using: .utf8),
                       let payload = try? decoder.decode(ApprovalRequestPayload.self, from: data) {
                        approvalContinuation?.yield(payload.toApprovalRequest())
                    }
                case .data(let data):
                    if let payload = try? decoder.decode(ApprovalRequestPayload.self, from: data) {
                        approvalContinuation?.yield(payload.toApprovalRequest())
                    }
                @unknown default:
                    break
                }
            }
        } catch {
            approvalContinuation?.finish()
        }
    }

    // MARK: - Errors

    enum APIError: Error, LocalizedError {
        case serverError
        case invalidResponse
        case unauthorized

        var errorDescription: String? {
            switch self {
            case .serverError:     return "Server error"
            case .invalidResponse: return "Invalid response"
            case .unauthorized:    return "Unauthorized"
            }
        }
    }
}
