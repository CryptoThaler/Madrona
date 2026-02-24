import SwiftUI

struct HomeView: View {
    @EnvironmentObject var vm: ApprovalViewModel
    @State private var showAgentStatus = false

    var body: some View {
        ZStack {
            AnimatedMeshBackground()

            ScrollView {
                VStack(spacing: 12) {
                    // Agent header
                    agentHeader

                    // Pending count badge → taps into gesture carousel
                    if !vm.pendingRequests.isEmpty {
                        NavigationLink {
                            GestureApprovalView()
                                .environmentObject(vm)
                        } label: {
                            pendingBanner
                        }
                        .buttonStyle(.plain)
                    }

                    // Pending approvals list
                    ForEach(vm.pendingRequests) { request in
                        NavigationLink(value: request) {
                            ApprovalCard(request: request)
                        }
                        .buttonStyle(.plain)
                    }

                    // Recent messages
                    if !vm.agentMessages.isEmpty {
                        messagesSection
                    }

                    // Simulate button (for demo)
                    simulateButton
                }
                .padding(.horizontal, 2)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle("Madrona")
        .navigationDestination(for: ApprovalRequest.self) { request in
            ApprovalDetailView(request: request)
        }
        .overlay {
            if vm.showApprovalConfirmation {
                approvalConfirmation
            }
        }
    }

    // MARK: - Agent Header

    private var agentHeader: some View {
        HStack(spacing: 8) {
            AgentAvatar(size: 30, isActive: vm.isAgentActive)

            VStack(alignment: .leading, spacing: 1) {
                Text(vm.agentName)
                    .font(MadronaTheme.captionFont)
                    .foregroundStyle(.white)
                Text(vm.isAgentActive ? "Active" : "Idle")
                    .font(MadronaTheme.microFont)
                    .foregroundStyle(
                        vm.isAgentActive
                            ? MadronaTheme.evergreen
                            : .gray
                    )
            }

            Spacer()

            // Quick approve all
            if vm.pendingRequests.count > 1 {
                Button {
                    vm.quickApproveAll()
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(MadronaTheme.evergreen)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .liquidGlass(cornerRadius: 12)
    }

    // MARK: - Pending Banner

    private var pendingBanner: some View {
        HStack(spacing: 6) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 11))
                .foregroundStyle(.orange)
                .symbolEffect(.pulse)

            Text("\(vm.pendingRequests.count) pending approval\(vm.pendingRequests.count > 1 ? "s" : "")")
                .font(MadronaTheme.captionFont)
                .foregroundStyle(.white.opacity(0.9))

            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(Color.orange.opacity(0.15))
                .overlay(
                    Capsule()
                        .strokeBorder(Color.orange.opacity(0.25), lineWidth: 0.5)
                )
        )
    }

    // MARK: - Messages Section

    private var messagesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("AGENT LOG")
                .font(MadronaTheme.microFont)
                .foregroundStyle(.white.opacity(0.4))
                .padding(.leading, 4)

            ForEach(vm.agentMessages.prefix(3)) { msg in
                HStack(alignment: .top, spacing: 6) {
                    Text(msg.tone.emoji)
                        .font(.system(size: 10))

                    Text(msg.content)
                        .font(MadronaTheme.captionFont)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(2)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlass(cornerRadius: 10, opacity: 0.08, borderOpacity: 0.12)
            }
        }
    }

    // MARK: - Simulate Button

    private var simulateButton: some View {
        Button {
            vm.simulateIncomingRequest()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "plus.bubble.fill")
                    .font(.system(size: 10))
                Text("Simulate Request")
                    .font(MadronaTheme.captionFont)
            }
            .foregroundStyle(MadronaTheme.mist)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .liquidGlass(cornerRadius: 10, opacity: 0.1, borderOpacity: 0.15)
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    // MARK: - Approval Confirmation Overlay

    private var approvalConfirmation: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                AnimatedCheckmark()

                Text("Approved")
                    .font(MadronaTheme.titleFont)
                    .foregroundStyle(.white)

                Text(vm.lastApprovedAction)
                    .font(MadronaTheme.captionFont)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
            }
            .padding(16)
            .liquidGlass(cornerRadius: 20)
            .transition(.scale.combined(with: .opacity))
        }
        .animation(.spring(response: 0.4), value: vm.showApprovalConfirmation)
    }
}

// MARK: - Approval Card

struct ApprovalCard: View {
    let request: ApprovalRequest
    @State private var appear = false

    var body: some View {
        LiquidGlassCard(urgency: request.urgency) {
            VStack(alignment: .leading, spacing: 6) {
                // Top row: category + urgency
                HStack {
                    CategoryIcon(category: request.category, size: 22)

                    Spacer()

                    UrgencyBadge(urgency: request.urgency)
                }

                // Action title
                Text(request.action)
                    .font(MadronaTheme.titleFont)
                    .foregroundStyle(.white)
                    .lineLimit(2)

                // Detail
                Text(request.detail)
                    .font(MadronaTheme.captionFont)
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)

                // Time
                HStack {
                    Image(systemName: "clock")
                        .font(.system(size: 8))
                    Text(request.timestamp.formatted(.relative(presentation: .named)))
                        .font(MadronaTheme.microFont)
                }
                .foregroundStyle(.white.opacity(0.35))
            }
            .padding(10)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                appear = true
            }
        }
    }
}
