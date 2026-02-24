import SwiftUI
import WatchKit

struct ApprovalDetailView: View {
    let request: ApprovalRequest
    @EnvironmentObject var vm: ApprovalViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedMode: ResponseMode = .tap
    @State private var showResponsePanel = false
    @State private var swipeOffset: CGFloat = 0

    var body: some View {
        ZStack {
            AnimatedMeshBackground()

            ScrollView {
                VStack(spacing: 10) {
                    // Request header
                    requestHeader

                    // Detail card
                    detailCard

                    // Response mode selector
                    responseModeSection

                    // Action buttons
                    actionButtons
                }
                .padding(.horizontal, 2)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showResponsePanel) {
            responseSheet
        }
    }

    // MARK: - Request Header

    private var requestHeader: some View {
        VStack(spacing: 8) {
            // Emoji + Category
            ZStack {
                CategoryIcon(category: request.category, size: 38)
                    .pulsingRing(
                        color: request.urgency.color,
                        speed: request.urgency.pulseSpeed
                    )
            }

            Text(request.action)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            UrgencyBadge(urgency: request.urgency)
        }
        .padding(.vertical, 6)
    }

    // MARK: - Detail Card

    private var detailCard: some View {
        LiquidGlassCard(cornerRadius: 14) {
            VStack(alignment: .leading, spacing: 8) {
                // Agent message
                HStack(alignment: .top, spacing: 6) {
                    AgentAvatar(size: 20)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Madrona")
                            .font(MadronaTheme.microFont)
                            .foregroundStyle(MadronaTheme.evergreen)

                        Text(request.detail)
                            .font(MadronaTheme.bodyFont)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }

                Divider()
                    .overlay(Color.white.opacity(0.1))

                // Metadata
                HStack(spacing: 12) {
                    Label {
                        Text(request.category.rawValue)
                            .font(MadronaTheme.microFont)
                    } icon: {
                        Image(systemName: request.category.icon)
                            .font(.system(size: 8))
                    }
                    .foregroundStyle(.white.opacity(0.5))

                    Spacer()

                    Text(request.timestamp, style: .time)
                        .font(MadronaTheme.microFont)
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            .padding(10)
        }
    }

    // MARK: - Response Mode Section

    private var responseModeSection: some View {
        VStack(spacing: 6) {
            Text("RESPOND VIA")
                .font(MadronaTheme.microFont)
                .foregroundStyle(.white.opacity(0.4))

            ResponseModeSelector(selectedMode: $selectedMode)
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 8) {
            // Approve
            Button {
                handleApprove()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Approve")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(MadronaTheme.approveGradient)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)

            // Deny
            Button {
                handleDeny()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Deny")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.white.opacity(0.8))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .liquidGlass(cornerRadius: 12, opacity: 0.1)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Response Sheet

    private var responseSheet: some View {
        ZStack {
            AnimatedMeshBackground()

            VStack(spacing: 12) {
                switch selectedMode {
                case .text:
                    TextResponsePanel(
                        request: request,
                        onSubmit: { message in
                            vm.approve(request: request, withMessage: message)
                            showResponsePanel = false
                            dismiss()
                        }
                    )
                case .voice:
                    VoiceResponsePanel(
                        request: request,
                        onSubmit: { transcription in
                            vm.approve(request: request, withMessage: transcription)
                            showResponsePanel = false
                            dismiss()
                        }
                    )
                case .tap:
                    EmptyView()
                }
            }
            .padding()
        }
    }

    // MARK: - Handlers

    private func handleApprove() {
        switch selectedMode {
        case .tap:
            vm.approve(request: request)
            dismiss()
        case .text, .voice:
            showResponsePanel = true
        }
    }

    private func handleDeny() {
        switch selectedMode {
        case .tap:
            vm.deny(request: request)
            dismiss()
        case .text, .voice:
            showResponsePanel = true
        }
    }
}
