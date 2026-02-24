import SwiftUI

// MARK: - Phone Agent Avatar

struct PhoneAgentAvatar: View {
    var size: CGFloat = 32
    @State private var breathe = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    AngularGradient(
                        colors: [MadronaTheme.evergreen, MadronaTheme.mist, MadronaTheme.evergreen],
                        center: .center
                    )
                )
                .frame(width: size + 3, height: size + 3)
                .scaleEffect(breathe ? 1.04 : 1.0)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [MadronaTheme.evergreen.opacity(0.8), MadronaTheme.cedar],
                        center: .center,
                        startRadius: 0,
                        endRadius: size / 2
                    )
                )
                .frame(width: size, height: size)

            Text("🌲")
                .font(.system(size: size * 0.5))
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }
}

// MARK: - Phone Category Icon

struct PhoneCategoryIcon: View {
    let category: ActionCategory
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: category.gradient,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)

            Image(systemName: category.icon)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Phone Urgency Badge

struct PhoneUrgencyBadge: View {
    let urgency: Urgency

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(urgency.color)
                .frame(width: 6, height: 6)

            Text(urgency.rawValue.uppercased())
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(urgency.color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(urgency.color.opacity(0.12))
        .clipShape(Capsule())
    }
}

// MARK: - Phone Animated Background

struct PhoneAnimatedBackground: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black

            LinearGradient(
                colors: [
                    MadronaTheme.cedar.opacity(0.25),
                    Color.black,
                    MadronaTheme.evergreen.opacity(0.15),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Floating orbs
            Circle()
                .fill(
                    RadialGradient(
                        colors: [MadronaTheme.evergreen.opacity(0.15), Color.clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 150
                    )
                )
                .frame(width: 300, height: 300)
                .offset(
                    x: sin(phase) * 50 - 50,
                    y: cos(phase * 0.7) * 80 - 100
                )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [MadronaTheme.mist.opacity(0.08), Color.clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 120
                    )
                )
                .frame(width: 240, height: 240)
                .offset(
                    x: cos(phase * 1.2) * 40 + 60,
                    y: sin(phase * 0.8) * 60 + 150
                )
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.linear(duration: 10).repeatForever(autoreverses: false)) {
                phase = .pi * 2
            }
        }
    }
}
