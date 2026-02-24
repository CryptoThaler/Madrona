import Foundation
import WatchConnectivity

// MARK: - WatchConnectivity Bridge
// Relays approval requests between iPhone and Apple Watch

class WatchConnectivityService: NSObject, ObservableObject {

    static let shared = WatchConnectivityService()

    @Published var isReachable = false
    @Published var lastReceivedRequest: ApprovalRequest?
    @Published var lastReceivedDecision: ApprovalDecision?

    private let session: WCSession
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private override init() {
        self.session = WCSession.default
        super.init()

        if WCSession.isSupported() {
            session.delegate = self
            session.activate()
        }

        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    // MARK: - Explicit Activation

    func activate() {
        if WCSession.isSupported() {
            session.delegate = self
            session.activate()
        }
    }

    // MARK: - Send Approval Request (Phone → Watch)

    func sendApprovalToWatch(_ request: ApprovalRequest) {
        guard session.isReachable else {
            // Fall back to transferUserInfo for background delivery
            let payload: [String: Any] = [
                "type": "approval_request",
                "id": request.id.uuidString,
                "action": request.action,
                "detail": request.detail,
                "urgency": request.urgency.rawValue,
                "category": request.category.rawValue,
                "emoji": request.emoji,
            ]
            session.transferUserInfo(payload)
            return
        }

        let message: [String: Any] = [
            "type": "approval_request",
            "id": request.id.uuidString,
            "action": request.action,
            "detail": request.detail,
            "urgency": request.urgency.rawValue,
            "category": request.category.rawValue,
            "emoji": request.emoji,
        ]

        session.sendMessage(message, replyHandler: nil)
    }

    // MARK: - Send Decision (Watch → Phone)

    func sendDecisionToPhone(_ decision: ApprovalDecision) {
        guard session.isReachable else {
            if let data = try? encoder.encode(decision) {
                let payload: [String: Any] = [
                    "type": "approval_decision",
                    "data": data,
                ]
                session.transferUserInfo(payload)
            }
            return
        }

        let message: [String: Any] = [
            "type": "approval_decision",
            "requestId": decision.requestId.uuidString,
            "approved": decision.approved,
            "message": decision.message ?? "",
            "responseMode": decision.responseMode,
        ]

        session.sendMessage(message, replyHandler: nil)
    }
}

// MARK: - WCSessionDelegate

extension WatchConnectivityService: WCSessionDelegate {

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
    }

    // Real-time messages
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handleIncoming(message)
    }

    // Background transfers
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        handleIncoming(userInfo)
    }

    private func handleIncoming(_ message: [String: Any]) {
        guard let type = message["type"] as? String else { return }

        DispatchQueue.main.async {
            switch type {
            case "approval_request":
                self.lastReceivedRequest = ApprovalRequest(
                    id: UUID(uuidString: message["id"] as? String ?? "") ?? UUID(),
                    action: message["action"] as? String ?? "",
                    detail: message["detail"] as? String ?? "",
                    urgency: Urgency(rawValue: message["urgency"] as? String ?? "") ?? .standard,
                    category: ActionCategory(rawValue: message["category"] as? String ?? "") ?? .general,
                    emoji: message["emoji"] as? String ?? "🌲"
                )

            case "approval_decision":
                if let requestId = message["requestId"] as? String,
                   let uuid = UUID(uuidString: requestId) {
                    self.lastReceivedDecision = ApprovalDecision(
                        requestId: uuid,
                        approved: message["approved"] as? Bool ?? false,
                        message: message["message"] as? String
                    )
                }

            default:
                break
            }
        }
    }

    // Required for iOS only
    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}
