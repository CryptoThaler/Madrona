import SwiftUI
import UserNotifications

@main
struct MadronaPhoneApp: App {
    @UIApplicationDelegateAdaptor(MadronaPhoneDelegate.self) var delegate
    @StateObject private var dashboardVM = PhoneDashboardViewModel()
    @StateObject private var connectivity: WatchConnectivityService = .shared

    var body: some Scene {
        WindowGroup {
            PhoneDashboardView()
                .environmentObject(dashboardVM)
                .environmentObject(connectivity)
                .preferredColorScheme(.dark)
                .onAppear {
                    requestNotifications()
                    WatchConnectivityService.shared.activate()

                    // Auto-connect to last server if saved
                    let url = UserDefaults.standard.string(forKey: "madrona_server_url")
                    if url != nil && !url!.isEmpty {
                        dashboardVM.serverURL = url!
                        Task { await dashboardVM.connect() }
                    }
                }
        }
    }

    private func requestNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, _ in
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }
}

// MARK: - Phone App Delegate

class MadronaPhoneDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        WatchConnectivityService.shared.activate()
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("[Madrona] APNs token: \(token)")
        // TODO: Send token to Madrona server for push notifications
    }

    // Show notifications even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    // Handle notification actions
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let requestId = userInfo["requestId"] as? String ?? ""

        switch response.actionIdentifier {
        case "APPROVE":
            print("[Madrona] Phone notification: APPROVED \(requestId)")
        case "DENY":
            print("[Madrona] Phone notification: DENIED \(requestId)")
        case "REPLY":
            if let textResponse = response as? UNTextInputNotificationResponse {
                print("[Madrona] Phone reply: \(textResponse.userText)")
            }
        default:
            break
        }

        completionHandler()
    }
}
