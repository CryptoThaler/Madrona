import Foundation

// MARK: - Agent Provider Protocol
// Adapter pattern: any agent backend (Claude, Codex, OpenClaw) conforms to this.

protocol AgentProvider {
    var agentId: String { get }
    var agentName: String { get }
    var isConnected: Bool { get }

    func connect() async throws
    func disconnect() async

    /// Stream of incoming approval requests from the agent
    func approvalStream() -> AsyncStream<ApprovalRequest>

    /// Send user's approval/denial response back to the agent
    func respond(to requestId: UUID, decision: ApprovalDecision) async throws
}

// MARK: - Decision Payload

struct ApprovalDecision: Codable {
    let requestId: UUID
    let approved: Bool
    let message: String?
    let responseMode: String  // "tap", "text", "voice"
    let timestamp: Date

    init(
        requestId: UUID,
        approved: Bool,
        message: String? = nil,
        responseMode: ResponseMode = .tap,
        timestamp: Date = Date()
    ) {
        self.requestId = requestId
        self.approved = approved
        self.message = message
        self.responseMode = responseMode.rawValue
        self.timestamp = timestamp
    }
}

// MARK: - API Payloads (Codable for JSON transport)

struct ApprovalRequestPayload: Codable {
    let id: String
    let agentName: String
    let action: String
    let detail: String
    let urgency: String
    let category: String
    let emoji: String
    let timestamp: Date

    func toApprovalRequest() -> ApprovalRequest {
        ApprovalRequest(
            id: UUID(uuidString: id) ?? UUID(),
            agentName: agentName,
            action: action,
            detail: detail,
            urgency: Urgency(rawValue: urgency) ?? .standard,
            category: ActionCategory(rawValue: category) ?? .general,
            timestamp: timestamp,
            emoji: emoji
        )
    }
}

struct ApprovalResponsePayload: Codable {
    let requestId: String
    let approved: Bool
    let message: String?
    let responseMode: String
}
