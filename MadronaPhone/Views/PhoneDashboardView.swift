import SwiftUI

struct PhoneDashboardView: View {
    @EnvironmentObject var vm: PhoneDashboardViewModel
    @EnvironmentObject var connectivity: WatchConnectivityService
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                // Background
                PhoneAnimatedBackground()

                VStack(spacing: 0) {
                    // Connection strip
                    connectionBar

                    // Tab picker
                    tabPicker

                    // Content
                    TabView(selection: $vm.selectedTab) {
                        pendingList
                            .tag(PhoneDashboardViewModel.DashboardTab.pending)

                        historyList
                            .tag(PhoneDashboardViewModel.DashboardTab.history)

                        agentLogView
                            .tag(PhoneDashboardViewModel.DashboardTab.agent)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 6) {
                        PhoneAgentAvatar(size: 28)
                        Text("Madrona")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                AgentSettingsView()
                    .environmentObject(vm)
            }
            .overlay {
                if vm.showApprovalToast {
                    toastOverlay
                }
            }
        }
    }

    // MARK: - Connection Bar

    private var connectionBar: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(vm.connectionStatus.color)
                .frame(width: 6, height: 6)

            Text(vm.connectionStatus.rawValue)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.5))

            Spacer()

            if connectivity.isReachable {
                HStack(spacing: 3) {
                    Image(systemName: "applewatch.radiowaves.left.and.right")
                        .font(.system(size: 10))
                    Text("Watch")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(MadronaTheme.evergreen)
            }

            Text("\(vm.pendingRequests.count) pending")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.orange)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.04))
    }

    // MARK: - Tab Picker

    private var tabPicker: some View {
        HStack(spacing: 2) {
            ForEach(PhoneDashboardViewModel.DashboardTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.spring(response: 0.3)) { vm.selectedTab = tab }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(vm.selectedTab == tab ? .white : .white.opacity(0.4))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            vm.selectedTab == tab
                                ? AnyShapeStyle(MadronaTheme.primaryGradient.opacity(0.6))
                                : AnyShapeStyle(Color.clear)
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Pending List

    private var pendingList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if vm.pendingRequests.count > 1 {
                    approveAllButton
                }

                ForEach(vm.pendingRequests) { request in
                    NavigationLink {
                        PhoneApprovalDetailView(request: request)
                            .environmentObject(vm)
                    } label: {
                        PhoneApprovalCard(request: request)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
    }

    // MARK: - History List

    private var historyList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(vm.historyRequests) { request in
                    PhoneHistoryCard(request: request)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
    }

    // MARK: - Agent Log

    private var agentLogView: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(vm.agentMessages) { msg in
                    PhoneMessageBubble(message: msg)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
    }

    // MARK: - Approve All

    private var approveAllButton: some View {
        Button {
            vm.approveAll()
        } label: {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                Text("Approve All (\(vm.pendingRequests.count))")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(MadronaTheme.approveGradient.opacity(0.7))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Toast

    private var toastOverlay: some View {
        VStack {
            Spacer()
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(vm.toastMessage)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .padding(.bottom, 40)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.spring(response: 0.4), value: vm.showApprovalToast)
    }
}

// MARK: - Phone Approval Card

struct PhoneApprovalCard: View {
    let request: ApprovalRequest

    var body: some View {
        HStack(spacing: 12) {
            // Category icon
            PhoneCategoryIcon(category: request.category, size: 44)

            // Content
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(request.action)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Spacer()

                    PhoneUrgencyBadge(urgency: request.urgency)
                }

                Text(request.detail)
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)

                HStack {
                    Text(request.timestamp, style: .relative)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.3))

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.2))
                }
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .background(
            LinearGradient(
                colors: [Color.white.opacity(0.08), Color.white.opacity(0.02)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.15), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.5
                )
        )
    }
}

// MARK: - History Card

struct PhoneHistoryCard: View {
    let request: ApprovalRequest

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: request.status.icon)
                .font(.system(size: 16))
                .foregroundStyle(request.status.color)

            VStack(alignment: .leading, spacing: 2) {
                Text(request.action)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))

                Text(request.status.rawValue)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(request.status.color)
            }

            Spacer()

            Text(request.timestamp, style: .relative)
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(.white.opacity(0.3))
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Message Bubble

struct PhoneMessageBubble: View {
    let message: AgentMessage

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(message.tone.emoji)
                .font(.system(size: 14))

            VStack(alignment: .leading, spacing: 4) {
                Text(message.content)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.8))

                Text(message.timestamp, style: .time)
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.3))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
