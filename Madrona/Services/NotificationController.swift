import WatchKit
import SwiftUI
import UserNotifications

class NotificationController: WKUserNotificationHostingController<NotificationView> {
    var request: ApprovalRequest?

    override var body: NotificationView {
        NotificationView(
            request: request ?? ApprovalRequest(
                action: "Agent Action",
                detail: "Approval requested",
                urgency: .standard,
                category: .general
            )
        )
    }

    override func willActivate() {
        super.willActivate()
    }

    override func didReceive(_ notification: UNNotification) {
        let content = notification.request.content

        let urgencyRaw = content.userInfo["urgency"] as? String ?? "Standard"
        let categoryRaw = content.userInfo["category"] as? String ?? "General"

        request = ApprovalRequest(
            action: content.title,
            detail: content.body,
            urgency: Urgency(rawValue: urgencyRaw) ?? .standard,
            category: ActionCategory(rawValue: categoryRaw) ?? .general,
            emoji: content.userInfo["emoji"] as? String ?? "🌲"
        )
    }
}

// MARK: - Notification View

struct NotificationView: View {
    let request: ApprovalRequest
    @State private var appear = false

    var body: some View {
        VStack(spacing: 8) {
            // Agent header
            HStack(spacing: 6) {
                AgentAvatar(size: 22)

                Text("Madrona")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(MadronaTheme.evergreen)

                Spacer()

                UrgencyBadge(urgency: request.urgency)
            }

            Divider()
                .overlay(Color.white.opacity(0.1))

            // Action
            HStack(spacing: 6) {
                CategoryIcon(category: request.category, size: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(request.action)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)

                    Text(request.detail)
                        .font(.system(size: 10, weight: .regular, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Swipe hint
            HStack(spacing: 4) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 8))
                Text("Tap to review")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
            }
            .foregroundStyle(.white.opacity(0.3))
        }
        .padding(10)
        .opacity(appear ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3)) {
                appear = true
            }
        }
    }
}

// MARK: - Notification Scheduling Helper

enum MadronaNotifications {

    static func scheduleApprovalNotification(for request: ApprovalRequest) {
        let content = UNMutableNotificationContent()
        content.title = request.action
        content.body = request.detail
        content.categoryIdentifier = "HOTL_APPROVAL"
        content.sound = request.urgency == .critical
            ? .defaultCritical
            : .default
        content.userInfo = [
            "urgency": request.urgency.rawValue,
            "category": request.category.rawValue,
            "emoji": request.emoji,
            "requestId": request.id.uuidString,
        ]

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: 1,
            repeats: false
        )

        let notifRequest = UNNotificationRequest(
            identifier: request.id.uuidString,
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(notifRequest)
    }

    static func registerCategories() {
        let approveAction = UNNotificationAction(
            identifier: "APPROVE",
            title: "Approve",
            options: [.foreground]
        )

        let denyAction = UNNotificationAction(
            identifier: "DENY",
            title: "Deny",
            options: [.destructive]
        )

        let replyAction = UNTextInputNotificationAction(
            identifier: "REPLY",
            title: "Reply",
            options: [.foreground],
            textInputButtonTitle: "Send",
            textInputPlaceholder: "Your response..."
        )

        let category = UNNotificationCategory(
            identifier: "HOTL_APPROVAL",
            actions: [approveAction, denyAction, replyAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )

        UNUserNotificationCenter.current().setNotificationCategories([category])
    }
}
