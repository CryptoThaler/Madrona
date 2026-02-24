import Foundation
import SwiftUI
import Combine

@MainActor
class PhoneDashboardViewModel: ObservableObject {

    // MARK: - State

    @Published var pendingRequests: [ApprovalRequest] = []
    @Published var historyRequests: [ApprovalRequest] = []
    @Published var agentMessages: [AgentMessage] = []
    @Published var isConnected = false
    @Published var connectionStatus: ConnectionStatus = .disconnected
    @Published var selectedTab: DashboardTab = .pending
    @Published var showApprovalToast = false
    @Published var toastMessage = ""

    // MARK: - Agent Config

    @Published var serverURL: String = "http://localhost:3141"
    @Published var apiKey: String = "dev-key"

    private var apiClient: MadronaAPIClient?
    private var streamTask: Task<Void, Never>?
    private let connectivity = WatchConnectivityService.shared
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Types

    enum ConnectionStatus: String {
        case connected = "Connected"
        case connecting = "Connecting..."
        case disconnected = "Disconnected"
        case error = "Error"

        var color: Color {
            switch self {
            case .connected:    return .green
            case .connecting:   return .orange
            case .disconnected: return .gray
            case .error:        return .red
            }
        }
    }

    enum DashboardTab: String, CaseIterable {
        case pending = "Pending"
        case history = "History"
        case agent = "Agent"
    }

    // MARK: - Init

    init() {
        loadDemoData()
        observeWatchMessages()
    }

    // MARK: - Connection

    func connect() async {
        connectionStatus = .connecting
        let config = MadronaAPIClient.Config(
            baseURL: URL(string: "\(serverURL)/api")!,
            wsURL: URL(string: serverURL.replacingOccurrences(of: "http", with: "ws") + "/ws")!,
            apiKey: apiKey
        )
        apiClient = MadronaAPIClient(config: config)

        do {
            let pending = try await apiClient!.fetchPending()
            pendingRequests = pending
            connectionStatus = .connected
            isConnected = true

            // Start WebSocket stream
            startStream()
        } catch {
            connectionStatus = .error
            isConnected = false
        }
    }

    func disconnect() {
        streamTask?.cancel()
        streamTask = nil
        connectionStatus = .disconnected
        isConnected = false
    }

    private func startStream() {
        guard let client = apiClient else { return }

        streamTask = Task {
            let stream = await client.connectWebSocket()
            for await request in stream {
                pendingRequests.insert(request, at: 0)

                // Forward to watch
                connectivity.sendApprovalToWatch(request)

                let msg = AgentMessage(
                    content: "New approval: \(request.action)",
                    tone: request.urgency == .critical ? .urgent : .neutral,
                    attachedRequest: request
                )
                agentMessages.insert(msg, at: 0)
            }
        }
    }

    // MARK: - Actions

    func approve(request: ApprovalRequest, message: String? = nil) {
        let decision = ApprovalDecision(
            requestId: request.id,
            approved: true,
            message: message
        )

        if let idx = pendingRequests.firstIndex(where: { $0.id == request.id }) {
            var updated = pendingRequests.remove(at: idx)
            updated.status = .approved
            historyRequests.insert(updated, at: 0)
        }

        // Send to server
        Task {
            try? await apiClient?.respond(decision: decision)
        }

        // Relay to watch
        connectivity.sendDecisionToPhone(decision)

        showToast("Approved: \(request.action)")
    }

    func deny(request: ApprovalRequest, message: String? = nil) {
        let decision = ApprovalDecision(
            requestId: request.id,
            approved: false,
            message: message
        )

        if let idx = pendingRequests.firstIndex(where: { $0.id == request.id }) {
            var updated = pendingRequests.remove(at: idx)
            updated.status = .denied
            historyRequests.insert(updated, at: 0)
        }

        Task {
            try? await apiClient?.respond(decision: decision)
        }

        showToast("Denied: \(request.action)")
    }

    func approveAll() {
        for request in pendingRequests {
            approve(request: request, message: "Batch approved")
        }
    }

    // MARK: - Watch Messages

    private func observeWatchMessages() {
        connectivity.$lastReceivedDecision
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] decision in
                if decision.approved {
                    if let req = self?.pendingRequests.first(where: { $0.id == decision.requestId }) {
                        self?.approve(request: req, message: decision.message)
                    }
                } else {
                    if let req = self?.pendingRequests.first(where: { $0.id == decision.requestId }) {
                        self?.deny(request: req, message: decision.message)
                    }
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Helpers

    private func showToast(_ msg: String) {
        toastMessage = msg
        showApprovalToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.showApprovalToast = false
        }
    }

    // MARK: - Demo Data

    private func loadDemoData() {
        pendingRequests = [
            ApprovalRequest(action: "Send campaign email", detail: "Blast to 12,400 subscribers with new product announcement", urgency: .high, category: .communication, emoji: "📧"),
            ApprovalRequest(action: "Deploy hotfix v1.9.2", detail: "Critical patch for authentication timeout bug", urgency: .critical, category: .deployment, emoji: "🚀"),
            ApprovalRequest(action: "Export user data", detail: "CSV export of anonymized usage analytics", urgency: .standard, category: .data, emoji: "📊"),
            ApprovalRequest(action: "Process invoice #4821", detail: "Approve vendor payment of $2,400 to Acme Corp", urgency: .standard, category: .financial, emoji: "💰"),
            ApprovalRequest(action: "Rotate API credentials", detail: "Scheduled rotation of 3 expiring service keys", urgency: .high, category: .system, emoji: "🔑"),
        ]

        historyRequests = [
            ApprovalRequest(action: "Database backup", detail: "Nightly snapshot of production DB", urgency: .low, category: .data, emoji: "💾", status: .approved),
            ApprovalRequest(action: "Slack notification", detail: "Team update on sprint progress", urgency: .low, category: .communication, emoji: "💬", status: .approved),
        ]

        agentMessages = [
            AgentMessage(content: "Good morning! You have 5 actions awaiting approval.", tone: .friendly),
            AgentMessage(content: "The hotfix deployment is time-sensitive. Auth timeout affecting 2% of users.", tone: .urgent),
            AgentMessage(content: "Invoice #4821 is within your pre-approved spending limit.", tone: .professional),
        ]
    }
}
