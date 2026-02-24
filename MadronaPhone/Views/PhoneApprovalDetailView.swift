import SwiftUI

struct PhoneApprovalDetailView: View {
    let request: ApprovalRequest
    @EnvironmentObject var vm: PhoneDashboardViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var responseText = ""
    @State private var selectedMode: ResponseMode = .tap

    var body: some View {
        ZStack {
            PhoneAnimatedBackground()

            ScrollView {
                VStack(spacing: 16) {
                    // Header
                    headerSection

                    // Detail card
                    detailCard

                    // Response mode
                    responseSection

                    // Actions
                    actionButtons
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 12) {
            PhoneCategoryIcon(category: request.category, size: 56)

            Text(request.action)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            PhoneUrgencyBadge(urgency: request.urgency)
        }
        .padding(.top, 8)
    }

    // MARK: - Detail Card

    private var detailCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Agent context
            HStack(spacing: 8) {
                PhoneAgentAvatar(size: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Madrona")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(MadronaTheme.evergreen)
                    Text("Requesting your approval")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                }

                Spacer()

                Text(request.timestamp, style: .time)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.3))
            }

            Divider().overlay(Color.white.opacity(0.08))

            // Description
            Text(request.detail)
                .font(.system(size: 15, weight: .regular, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            Divider().overlay(Color.white.opacity(0.08))

            // Metadata row
            HStack(spacing: 16) {
                metadataItem(icon: request.category.icon, label: request.category.rawValue)
                metadataItem(icon: "clock", label: "Just now")
                metadataItem(icon: "person.fill", label: "You")
            }
        }
        .padding(16)
        .background(.ultraThinMaterial)
        .background(
            LinearGradient(
                colors: [Color.white.opacity(0.08), Color.white.opacity(0.02)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
        )
    }

    private func metadataItem(icon: String, label: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .rounded))
        }
        .foregroundStyle(.white.opacity(0.4))
    }

    // MARK: - Response Section

    private var responseSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("RESPOND VIA")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.3))
                .tracking(1)

            HStack(spacing: 8) {
                ForEach(ResponseMode.allCases, id: \.self) { mode in
                    Button {
                        withAnimation(.spring(response: 0.3)) {
                            selectedMode = mode
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 16, weight: .semibold))
                            Text(mode.rawValue)
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                        }
                        .foregroundStyle(selectedMode == mode ? .white : .white.opacity(0.4))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            selectedMode == mode
                                ? AnyShapeStyle(MadronaTheme.primaryGradient.opacity(0.5))
                                : AnyShapeStyle(Color.white.opacity(0.05))
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    selectedMode == mode
                                        ? Color.white.opacity(0.2)
                                        : Color.white.opacity(0.06),
                                    lineWidth: 0.5
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if selectedMode == .text {
                TextField("Add a message...", text: $responseText, axis: .vertical)
                    .font(.system(size: 14, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(3...6)
                    .padding(12)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5)
                    )
            }
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 10) {
            // Approve
            Button {
                let msg = responseText.isEmpty ? nil : responseText
                vm.approve(request: request, message: msg)
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Approve")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(MadronaTheme.approveGradient)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)

            // Deny
            Button {
                let msg = responseText.isEmpty ? nil : responseText
                vm.deny(request: request, message: msg)
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Deny")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                }
                .foregroundStyle(.white.opacity(0.7))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(.ultraThinMaterial)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)
        }
    }
}
