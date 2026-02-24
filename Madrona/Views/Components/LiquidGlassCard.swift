import SwiftUI

// MARK: - Glass Card Container

struct LiquidGlassCard<Content: View>: View {
    let content: Content
    var cornerRadius: CGFloat
    var urgency: Urgency?

    init(
        cornerRadius: CGFloat = 16,
        urgency: Urgency? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.cornerRadius = cornerRadius
        self.urgency = urgency
    }

    var body: some View {
        content
            .liquidGlass(cornerRadius: cornerRadius)
            .conditionalUrgencyGlow(urgency)
    }
}

private extension View {
    @ViewBuilder
    func conditionalUrgencyGlow(_ urgency: Urgency?) -> some View {
        if let urgency = urgency, urgency == .critical || urgency == .high {
            self.urgencyGlow(urgency)
        } else {
            self
        }
    }
}

// MARK: - Urgency Badge

struct UrgencyBadge: View {
    let urgency: Urgency

    var body: some View {
        HStack(spacing: 3) {
            Circle()
                .fill(urgency.color)
                .frame(width: 6, height: 6)
                .pulsingRing(color: urgency.color, speed: urgency.pulseSpeed)

            Text(urgency.rawValue.uppercased())
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .foregroundStyle(urgency.color)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(urgency.color.opacity(0.15))
        )
        .overlay(
            Capsule()
                .strokeBorder(urgency.color.opacity(0.3), lineWidth: 0.5)
        )
    }
}

// MARK: - Category Icon

struct CategoryIcon: View {
    let category: ActionCategory
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: category.gradient,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)

            Image(systemName: category.icon)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Agent Avatar

struct AgentAvatar: View {
    var size: CGFloat = 32
    var isActive: Bool = true
    @State private var breathe = false

    var body: some View {
        ZStack {
            // Outer ring
            Circle()
                .fill(
                    AngularGradient(
                        colors: [
                            MadronaTheme.evergreen,
                            MadronaTheme.mist,
                            MadronaTheme.evergreen,
                        ],
                        center: .center
                    )
                )
                .frame(width: size + 4, height: size + 4)
                .scaleEffect(breathe ? 1.06 : 1.0)
                .opacity(isActive ? 1 : 0.4)

            // Inner circle
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            MadronaTheme.evergreen.opacity(0.8),
                            MadronaTheme.cedar,
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: size / 2
                    )
                )
                .frame(width: size, height: size)

            // Tree icon
            Text("🌲")
                .font(.system(size: size * 0.5))
        }
        .onAppear {
            guard isActive else { return }
            withAnimation(
                .easeInOut(duration: 2.5)
                .repeatForever(autoreverses: true)
            ) {
                breathe = true
            }
        }
    }
}

// MARK: - Animated Checkmark

struct AnimatedCheckmark: View {
    @State private var trimEnd: CGFloat = 0
    @State private var scale: CGFloat = 0.5
    @State private var opacity: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .fill(MadronaTheme.approveGradient)
                .frame(width: 48, height: 48)
                .scaleEffect(scale)
                .opacity(opacity)

            Image(systemName: "checkmark")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .scaleEffect(scale)
                .opacity(opacity)
        }
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                scale = 1.0
                opacity = 1.0
            }
        }
    }
}

// MARK: - Waveform Visualizer

struct WaveformVisualizer: View {
    let isRecording: Bool
    @State private var levels: [CGFloat] = Array(repeating: 0.3, count: 7)

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(0..<7, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(MadronaTheme.evergreen)
                    .frame(width: 3, height: isRecording ? levels[i] * 24 : 4)
                    .animation(
                        .easeInOut(duration: 0.15)
                        .delay(Double(i) * 0.03),
                        value: levels
                    )
            }
        }
        .frame(height: 24)
        .onAppear {
            guard isRecording else { return }
            animateWaveform()
        }
        .onChange(of: isRecording) { _, newValue in
            if newValue { animateWaveform() }
        }
    }

    private func animateWaveform() {
        Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { timer in
            guard isRecording else {
                timer.invalidate()
                return
            }
            levels = (0..<7).map { _ in CGFloat.random(in: 0.15...1.0) }
        }
    }
}

// MARK: - Response Mode Selector

struct ResponseModeSelector: View {
    @Binding var selectedMode: ResponseMode

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ResponseMode.allCases, id: \.self) { mode in
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        selectedMode = mode
                    }
                } label: {
                    Image(systemName: mode.icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(
                            selectedMode == mode
                                ? .white
                                : Color.white.opacity(0.5)
                        )
                        .frame(width: 32, height: 26)
                        .background(
                            selectedMode == mode
                                ? AnyShapeStyle(MadronaTheme.primaryGradient)
                                : AnyShapeStyle(Color.white.opacity(0.08))
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
