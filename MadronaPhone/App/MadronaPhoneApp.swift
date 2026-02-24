import SwiftUI

@main
struct MadronaPhoneApp: App {
    @StateObject private var dashboardVM = PhoneDashboardViewModel()
    @StateObject private var connectivity = WatchConnectivityService.shared

    var body: some Scene {
        WindowGroup {
            PhoneDashboardView()
                .environmentObject(dashboardVM)
                .environmentObject(connectivity)
                .preferredColorScheme(.dark)
        }
    }
}
