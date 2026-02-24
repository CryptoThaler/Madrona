import SwiftUI
import WatchKit

@main
struct MadronaApp: App {
    @StateObject private var approvalVM = ApprovalViewModel()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                HomeView()
            }
            .environmentObject(approvalVM)
        }

        WKNotificationScene(controller: NotificationController.self, category: "HOTL_APPROVAL")
    }
}
