import SwiftUI
import WatchKit

// MARK: - Gesture-Driven Approval Carousel
// Wrist flick (Digital Crown) advances alerts.
// Finger tap = default approve.

struct GestureApprovalView: View {
    @EnvironmentObject var vm: ApprovalViewModel
    @State private var currentIndex: Int = 0
    @State private var crownValue: Double = 0
    @State private var showApprovedFeedback = false
    @State private var approvedAction = ""
    @State private var cardOffset: CGFloat = 0
    @State private var cardOpacity: Double = 1

    var body: some View {
        ZStack {
            AnimatedMeshBackground()

            if vm.pendingRequests.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    // Progress dots
                    progressIndicator

                    // Current approval card
                    approvalCard

                    // Gesture hints
                    gestureHints
                }
            }

            // Approved overlay
            if showApprovedFeedback {
                approvedOverlay
            }
        }
        .focusable()
        .digitalCrownRotation(
            $crownValue,
            from: 0,
            through: Double(max(vm.pendingRequests.count - 1, 0)),
            by: 1,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onChange(of: crownValue) { _, newValue in
            let newIndex = Int(newValue.rounded())
            if newIndex != currentIndex && newIndex >= 0 && newIndex < vm.pendingRequests.count {
                advanceToCard(newIndex)
            }
        }
        .navigationTitle("Alerts")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Progress Indicator

    private var progressIndicator: some View {
        HStack(spacing: 4) {
            ForEach(0..<vm.pendingRequests.count, id: \.self) { i in
                Capsule()
                    .fill(i == currentIndex ? MadronaTheme.evergreen : Color.white.opacity(0.2))
                    .frame(width: i == currentIndex ? 16 : 6, height: 4)
                    .animation(.spring(response: 0.3), value: currentIndex)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    // MARK: - Approval Card (tappable)

    @ViewBuilder
    private var approvalCard: some View {
        if currentIndex < vm.pendingRequests.count {
            let request = vm.pendingRequests[currentIndex]

            VStack(spacing: 8) {
                // Category + Urgency header
                HStack {
                    CategoryIcon(category: request.category, size: 26)

                    Spacer()

                    UrgencyBadge(urgency: request.urgency)
                }

                // Action
                Text(request.action)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(2)

                // Detail
                Text(request.detail)
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Agent tag
                HStack(spacing: 4) {
                    Text("🌲")
                        .font(.system(size: 9))
                    Text("Madrona")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundStyle(MadronaTheme.evergreen)

                    Spacer()

                    Text(request.timestamp, style: .relative)
                        .font(.system(size: 8, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.3))
                }

                Divider().overlay(Color.white.opacity(0.08))

                // Tap to approve indicator
                HStack(spacing: 6) {
                    Image(systemName: "hand.tap.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(MadronaTheme.evergreen)
                        .symbolEffect(.pulse)

                    Text("Tap to Approve")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(MadronaTheme.evergreen)

                    Spacer()

                    // Deny via long press
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.3))
                }
            }
            .padding(12)
            .liquidGlass(cornerRadius: 16)
            .urgencyGlow(request.urgency)
            .offset(x: cardOffset)
            .opacity(cardOpacity)
            .contentShape(Rectangle())
            .onTapGesture {
                tapApprove(request)
            }
            .onLongPressGesture(minimumDuration: 0.8) {
                tapDeny(request)
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Gesture Hints

    private var gestureHints: some View {
        HStack(spacing: 12) {
            // Crown hint
            HStack(spacing: 3) {
                Image(systemName: "digitalcrown.horizontal.arrow.clockwise.fill")
                    .font(.system(size: 9))
                Text("Next")
                    .font(.system(size: 8, weight: .medium, design: .rounded))
            }
            .foregroundStyle(.white.opacity(0.25))

            Text("·")
                .foregroundStyle(.white.opacity(0.15))

            // Long press hint
            HStack(spacing: 3) {
                Image(systemName: "hand.point.up.left.and.text")
                    .font(.system(size: 9))
                Text("Hold to Deny")
                    .font(.system(size: 8, weight: .medium, design: .rounded))
            }
            .foregroundStyle(.white.opacity(0.25))
        }
        .padding(.top, 6)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 28))
                .foregroundStyle(MadronaTheme.evergreen)

            Text("All Clear")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

            Text("No pending approvals")
                .font(.system(size: 11, design: .rounded))
                .foregroundStyle(.white.opacity(0.4))
        }
    }

    // MARK: - Approved Overlay

    private var approvedOverlay: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()

            VStack(spacing: 8) {
                AnimatedCheckmark()

                Text("Approved")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(approvedAction)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(16)
            .liquidGlass(cornerRadius: 18)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
    }

    // MARK: - Actions

    private func tapApprove(_ request: ApprovalRequest) {
        WKInterfaceDevice.current().play(.success)

        approvedAction = request.action
        withAnimation(.spring(response: 0.3)) {
            showApprovedFeedback = true
            cardOffset = -200
            cardOpacity = 0
        }

        vm.approve(request: request)

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.spring(response: 0.3)) {
                showApprovedFeedback = false
                cardOffset = 0
                cardOpacity = 1
                // Adjust index
                if currentIndex >= vm.pendingRequests.count && currentIndex > 0 {
                    currentIndex = vm.pendingRequests.count - 1
                    crownValue = Double(currentIndex)
                }
            }
        }
    }

    private func tapDeny(_ request: ApprovalRequest) {
        WKInterfaceDevice.current().play(.failure)

        vm.deny(request: request)

        withAnimation(.spring(response: 0.3)) {
            cardOffset = 200
            cardOpacity = 0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.spring(response: 0.3)) {
                cardOffset = 0
                cardOpacity = 1
                if currentIndex >= vm.pendingRequests.count && currentIndex > 0 {
                    currentIndex = vm.pendingRequests.count - 1
                    crownValue = Double(currentIndex)
                }
            }
        }
    }

    private func advanceToCard(_ newIndex: Int) {
        let direction: CGFloat = newIndex > currentIndex ? -1 : 1

        withAnimation(.easeOut(duration: 0.15)) {
            cardOffset = direction * 60
            cardOpacity = 0.3
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            currentIndex = newIndex
            cardOffset = -direction * 60

            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                cardOffset = 0
                cardOpacity = 1
            }
        }
    }
}
