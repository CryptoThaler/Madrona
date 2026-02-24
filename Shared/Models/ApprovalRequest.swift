import Foundation
import SwiftUI
#if os(watchOS)
import WatchKit
#endif

// MARK: - Core HOTL Approval Model

struct ApprovalRequest: Identifiable, Hashable {
    let id: UUID
    let agentName: String
    let action: String
    let detail: String
    let urgency: Urgency
    let category: ActionCategory
    let timestamp: Date
    let emoji: String
    var status: ApprovalStatus

    init(
        id: UUID = UUID(),
        agentName: String = "Madrona",
        action: String,
        detail: String,
        urgency: Urgency = .standard,
        category: ActionCategory = .general,
        timestamp: Date = Date(),
        emoji: String = "🌲",
        status: ApprovalStatus = .pending
    ) {
        self.id = id
        self.agentName = agentName
        self.action = action
        self.detail = detail
        self.urgency = urgency
        self.category = category
        self.timestamp = timestamp
        self.emoji = emoji
        self.status = status
    }
}

// MARK: - Enums

enum ApprovalStatus: String, CaseIterable {
    case pending = "Pending"
    case approved = "Approved"
    case denied = "Denied"
    case expired = "Expired"

    var color: Color {
        switch self {
        case .pending:  return .orange
        case .approved: return .green
        case .denied:   return .red
        case .expired:  return .gray
        }
    }

    var icon: String {
        switch self {
        case .pending:  return "clock.arrow.circlepath"
        case .approved: return "checkmark.seal.fill"
        case .denied:   return "xmark.seal.fill"
        case .expired:  return "clock.badge.exclamationmark"
        }
    }
}

enum Urgency: String, CaseIterable {
    case low = "Low"
    case standard = "Standard"
    case high = "High"
    case critical = "Critical"

    var color: Color {
        switch self {
        case .low:      return .blue
        case .standard: return .cyan
        case .high:     return .orange
        case .critical: return .red
        }
    }

    var pulseSpeed: Double {
        switch self {
        case .low:      return 3.0
        case .standard: return 2.0
        case .high:     return 1.2
        case .critical: return 0.6
        }
    }

    #if os(watchOS)
    var hapticType: WKHapticType {
        switch self {
        case .low:      return .click
        case .standard: return .notification
        case .high:     return .directionUp
        case .critical: return .failure
        }
    }
    #endif
}

enum ActionCategory: String, CaseIterable {
    case general = "General"
    case financial = "Financial"
    case communication = "Communication"
    case deployment = "Deployment"
    case data = "Data Access"
    case system = "System"

    var icon: String {
        switch self {
        case .general:       return "sparkles"
        case .financial:     return "dollarsign.circle"
        case .communication: return "bubble.left.and.bubble.right"
        case .deployment:    return "server.rack"
        case .data:          return "cylinder.split.1x2"
        case .system:        return "gearshape.2"
        }
    }

    var gradient: [Color] {
        switch self {
        case .general:       return [.cyan, .blue]
        case .financial:     return [.green, .mint]
        case .communication: return [.purple, .indigo]
        case .deployment:    return [.orange, .red]
        case .data:          return [.teal, .cyan]
        case .system:        return [.gray, .blue]
        }
    }
}

enum ResponseMode: String, CaseIterable {
    case tap = "Tap"
    case text = "Text"
    case voice = "Voice"

    var icon: String {
        switch self {
        case .tap:   return "hand.tap.fill"
        case .text:  return "text.bubble.fill"
        case .voice: return "waveform.circle.fill"
        }
    }

    var description: String {
        switch self {
        case .tap:   return "Quick tap to approve"
        case .text:  return "Type a response"
        case .voice: return "Speak your response"
        }
    }
}

// MARK: - Agent Message

struct AgentMessage: Identifiable {
    let id: UUID
    let content: String
    let tone: MessageTone
    let timestamp: Date
    let attachedRequest: ApprovalRequest?

    init(
        id: UUID = UUID(),
        content: String,
        tone: MessageTone = .neutral,
        timestamp: Date = Date(),
        attachedRequest: ApprovalRequest? = nil
    ) {
        self.id = id
        self.content = content
        self.tone = tone
        self.timestamp = timestamp
        self.attachedRequest = attachedRequest
    }
}

enum MessageTone: String, CaseIterable {
    case neutral = "Neutral"
    case friendly = "Friendly"
    case urgent = "Urgent"
    case professional = "Professional"

    var emoji: String {
        switch self {
        case .neutral:      return "🌲"
        case .friendly:     return "👋"
        case .urgent:       return "⚡"
        case .professional: return "💼"
        }
    }
}
