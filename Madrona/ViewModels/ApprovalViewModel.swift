import Foundation
import SwiftUI
import Combine
import WatchKit

@MainActor
class ApprovalViewModel: ObservableObject {

    // MARK: - Published State

    @Published var pendingRequests: [ApprovalRequest] = []
    @Published var recentHistory: [ApprovalRequest] = []
    @Published var agentMessages: [AgentMessage] = []
    @Published var isAgentActive: Bool = true
    @Published var selectedResponseMode: ResponseMode = .tap
    @Published var voiceTranscription: String = ""
    @Published var textResponse: String = ""
    @Published var showApprovalConfirmation: Bool = false
    @Published var lastApprovedAction: String = ""

    // MARK: - Agent Personality

    let agentName = "Madrona"
    let agentEmoji = "🌲"

    // MARK: - Init

    init() {
        loadDemoData()
    }

    // MARK: - Actions

    func approve(request: ApprovalRequest, withMessage: String? = nil) {
        WKInterfaceDevice.current().play(.success)

        if let idx = pendingRequests.firstIndex(where: { $0.id == request.id }) {
            var updated = pendingRequests.remove(at: idx)
            updated.status = .approved
            recentHistory.insert(updated, at: 0)

            lastApprovedAction = request.action
            showApprovalConfirmation = true

            // Agent acknowledgement
            let ack = AgentMessage(
                content: "Got it! \(request.action) approved. Executing now.",
                tone: .friendly
            )
            agentMessages.insert(ack, at: 0)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.showApprovalConfirmation = false
        }
    }

    func deny(request: ApprovalRequest, withMessage: String? = nil) {
        WKInterfaceDevice.current().play(.retry)

        if let idx = pendingRequests.firstIndex(where: { $0.id == request.id }) {
            var updated = pendingRequests.remove(at: idx)
            updated.status = .denied
            recentHistory.insert(updated, at: 0)

            let reason = withMessage ?? "No reason provided"
            let ack = AgentMessage(
                content: "Understood. \(request.action) denied. Reason: \(reason)",
                tone: .professional
            )
            agentMessages.insert(ack, at: 0)
        }
    }

    func quickApproveAll() {
        WKInterfaceDevice.current().play(.success)

        for var request in pendingRequests {
            request.status = .approved
            recentHistory.insert(request, at: 0)
        }
        pendingRequests.removeAll()

        let ack = AgentMessage(
            content: "All pending actions approved. Executing batch.",
            tone: .friendly
        )
        agentMessages.insert(ack, at: 0)
    }

    // MARK: - Simulate Incoming

    func simulateIncomingRequest() {
        let samples: [(String, String, Urgency, ActionCategory)] = [
            ("Send quarterly report", "Email to stakeholders with Q4 metrics", .standard, .communication),
            ("Deploy v2.3.1", "Push staging build to production", .high, .deployment),
            ("Access analytics DB", "Query user engagement data for dashboard", .low, .data),
            ("Process invoice #4821", "Approve vendor payment of $2,400", .standard, .financial),
            ("Update API keys", "Rotate expired service credentials", .critical, .system),
            ("Schedule team sync", "Calendar invite for sprint review", .low, .communication),
        ]

        let sample = samples.randomElement()!
        let request = ApprovalRequest(
            action: sample.0,
            detail: sample.1,
            urgency: sample.2,
            category: sample.3,
            emoji: sample.3 == .financial ? "💰" : agentEmoji
        )

        WKInterfaceDevice.current().play(request.urgency.hapticType)

        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
            pendingRequests.insert(request, at: 0)
        }

        let msg = AgentMessage(
            content: "\(request.urgency == .critical ? "⚡ " : "")Requesting approval: \(request.action)",
            tone: request.urgency == .critical ? .urgent : .neutral,
            attachedRequest: request
        )
        agentMessages.insert(msg, at: 0)
    }

    // MARK: - Demo Data

    private func loadDemoData() {
        pendingRequests = [
            ApprovalRequest(
                action: "Send campaign email",
                detail: "Blast to 12,400 subscribers with new product announcement",
                urgency: .high,
                category: .communication,
                emoji: "📧"
            ),
            ApprovalRequest(
                action: "Deploy hotfix v1.9.2",
                detail: "Critical patch for authentication timeout bug",
                urgency: .critical,
                category: .deployment,
                emoji: "🚀"
            ),
            ApprovalRequest(
                action: "Export user data",
                detail: "CSV export of anonymized usage analytics",
                urgency: .standard,
                category: .data,
                emoji: "📊"
            ),
        ]

        agentMessages = [
            AgentMessage(
                content: "Good morning! You have 3 actions awaiting approval.",
                tone: .friendly
            ),
            AgentMessage(
                content: "The hotfix deployment is time-sensitive. Auth timeout affecting 2% of users.",
                tone: .urgent
            ),
        ]
    }
}
