import SwiftUI

struct TextResponsePanel: View {
    let request: ApprovalRequest
    let onSubmit: (String) -> Void

    @State private var responseText = ""
    @State private var showSuggestions = true
    @FocusState private var isFocused: Bool

    private let quickReplies = [
        "Approved, proceed",
        "Go ahead",
        "Hold for review",
        "Need more context",
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                // Header
                HStack(spacing: 6) {
                    Image(systemName: "text.bubble.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(MadronaTheme.evergreen)

                    Text("Text Reply")
                        .font(MadronaTheme.titleFont)
                        .foregroundStyle(.white)

                    Spacer()
                }

                // Context
                Text(request.action)
                    .font(MadronaTheme.captionFont)
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Text input
                TextField("Your response...", text: $responseText, axis: .vertical)
                    .font(MadronaTheme.bodyFont)
                    .foregroundStyle(.white)
                    .lineLimit(3...5)
                    .padding(8)
                    .liquidGlass(cornerRadius: 10, opacity: 0.12, borderOpacity: 0.2)
                    .focused($isFocused)

                // Quick reply chips
                if showSuggestions && responseText.isEmpty {
                    quickReplySection
                }

                // Send
                Button {
                    let text = responseText.isEmpty ? "Approved" : responseText
                    onSubmit(text)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 11))
                        Text("Send")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(MadronaTheme.approveGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var quickReplySection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("QUICK REPLY")
                .font(MadronaTheme.microFont)
                .foregroundStyle(.white.opacity(0.3))

            FlowLayout(spacing: 4) {
                ForEach(quickReplies, id: \.self) { reply in
                    Button {
                        responseText = reply
                    } label: {
                        Text(reply)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .liquidGlass(cornerRadius: 8, opacity: 0.1, borderOpacity: 0.15)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Simple Flow Layout

struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = layout(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(proposal: proposal, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                proposal: .unspecified
            )
        }
    }

    private func layout(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (
            CGSize(width: maxWidth, height: y + rowHeight),
            positions
        )
    }
}
