import SwiftUI

// MARK: - Madrona Design Tokens

enum MadronaTheme {

    // Core palette
    static let evergreen = Color(red: 0.13, green: 0.55, blue: 0.45)
    static let cedar     = Color(red: 0.20, green: 0.40, blue: 0.35)
    static let mist      = Color(red: 0.75, green: 0.88, blue: 0.92)
    static let bark      = Color(red: 0.30, green: 0.22, blue: 0.18)
    static let dawn      = Color(red: 1.0, green: 0.82, blue: 0.60)
    static let frost     = Color(red: 0.90, green: 0.95, blue: 1.0)
    static let ember     = Color(red: 1.0, green: 0.45, blue: 0.35)

    // Glass properties
    static let glassOpacity: Double = 0.15
    static let glassBorder: Double = 0.25
    static let glassBlur: CGFloat = 12

    // Typography
    static let titleFont: Font = .system(size: 16, weight: .semibold, design: .rounded)
    static let bodyFont: Font = .system(size: 13, weight: .regular, design: .rounded)
    static let captionFont: Font = .system(size: 11, weight: .medium, design: .rounded)
    static let microFont: Font = .system(size: 9, weight: .medium, design: .monospaced)

    // Gradients
    static let primaryGradient = LinearGradient(
        colors: [evergreen, cedar],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let glassGradient = LinearGradient(
        colors: [
            Color.white.opacity(0.25),
            Color.white.opacity(0.05),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let urgentGradient = LinearGradient(
        colors: [ember, .orange],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let approveGradient = LinearGradient(
        colors: [Color.green, evergreen],
        startPoint: .top,
        endPoint: .bottom
    )

    static let denyGradient = LinearGradient(
        colors: [ember, Color.red.opacity(0.8)],
        startPoint: .top,
        endPoint: .bottom
    )
}

// MARK: - Liquid Glass View Modifier

struct LiquidGlass: ViewModifier {
    var cornerRadius: CGFloat = 16
    var opacity: Double = MadronaTheme.glassOpacity
    var borderOpacity: Double = MadronaTheme.glassBorder

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    // Frosted base
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)

                    // Glass shimmer overlay
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(MadronaTheme.glassGradient)
                        .opacity(opacity)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(borderOpacity),
                                Color.white.opacity(borderOpacity * 0.3),
                                Color.white.opacity(borderOpacity * 0.1),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - Urgency Glow Modifier

struct UrgencyGlow: ViewModifier {
    let urgency: Urgency
    @State private var isGlowing = false

    func body(content: Content) -> some View {
        content
            .shadow(
                color: urgency.color.opacity(isGlowing ? 0.6 : 0.2),
                radius: isGlowing ? 8 : 3
            )
            .onAppear {
                withAnimation(
                    .easeInOut(duration: urgency.pulseSpeed)
                    .repeatForever(autoreverses: true)
                ) {
                    isGlowing = true
                }
            }
    }
}

// MARK: - Pulsing Ring

struct PulsingRing: ViewModifier {
    let color: Color
    let speed: Double
    @State private var scale: CGFloat = 1.0
    @State private var ringOpacity: Double = 0.6

    func body(content: Content) -> some View {
        content
            .overlay(
                Circle()
                    .stroke(color, lineWidth: 1.5)
                    .scaleEffect(scale)
                    .opacity(ringOpacity)
            )
            .onAppear {
                withAnimation(
                    .easeOut(duration: speed)
                    .repeatForever(autoreverses: false)
                ) {
                    scale = 2.0
                    ringOpacity = 0.0
                }
            }
    }
}

// MARK: - View Extensions

extension View {
    func liquidGlass(
        cornerRadius: CGFloat = 16,
        opacity: Double = MadronaTheme.glassOpacity,
        borderOpacity: Double = MadronaTheme.glassBorder
    ) -> some View {
        modifier(LiquidGlass(
            cornerRadius: cornerRadius,
            opacity: opacity,
            borderOpacity: borderOpacity
        ))
    }

    func urgencyGlow(_ urgency: Urgency) -> some View {
        modifier(UrgencyGlow(urgency: urgency))
    }

    func pulsingRing(color: Color, speed: Double = 1.5) -> some View {
        modifier(PulsingRing(color: color, speed: speed))
    }
}

// MARK: - Animated Gradient Background

struct AnimatedMeshBackground: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black

            // Layer 1: Deep gradient
            LinearGradient(
                colors: [
                    MadronaTheme.cedar.opacity(0.4),
                    Color.black,
                    MadronaTheme.evergreen.opacity(0.3),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Layer 2: Animated orbs
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            MadronaTheme.evergreen.opacity(0.3),
                            Color.clear,
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 80
                    )
                )
                .frame(width: 160, height: 160)
                .offset(
                    x: sin(phase) * 30,
                    y: cos(phase * 0.7) * 40 - 40
                )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            MadronaTheme.mist.opacity(0.15),
                            Color.clear,
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 60
                    )
                )
                .frame(width: 120, height: 120)
                .offset(
                    x: cos(phase * 1.3) * 25 + 20,
                    y: sin(phase * 0.9) * 35 + 30
                )
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(
                .linear(duration: 8)
                .repeatForever(autoreverses: false)
            ) {
                phase = .pi * 2
            }
        }
    }
}
