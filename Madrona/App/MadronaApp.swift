import SwiftUI
import WatchKit
import UserNotifications

@main
struct MadronaApp: App {
    @StateObject private var approvalVM = ApprovalViewModel()
    @WKApplicationDelegateAdaptor(MadronaWatchDelegate.self) var delegate

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                HomeView()
            }
            .environmentObject(approvalVM)
            .onAppear {
                MadronaNotifications.registerCategories()
                requestNotificationPermission()
            }
        }

        WKNotificationScene(controller: NotificationController.self, category: "HOTL_APPROVAL")
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if granted {
                print("[Madrona] Notification permission granted")
            }
        }
    }
}

// MARK: - Watch App Delegate

class MadronaWatchDelegate: NSObject, WKApplicationDelegate {

    func applicationDidFinishLaunching() {
        MadronaNotifications.registerCategories()
        WatchConnectivityService.shared.activate()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let requestId = response.notification.request.content.userInfo["requestId"] as? String

        switch response.actionIdentifier {
        case "APPROVE":
            print("[Madrona] Notification: APPROVED \(requestId ?? "")")
        case "DENY":
            print("[Madrona] Notification: DENIED \(requestId ?? "")")
        case "REPLY":
            if let textResponse = response as? UNTextInputNotificationResponse {
                print("[Madrona] Notification reply: \(textResponse.userText)")
            }
        default:
            break
        }
    }
}
