import SwiftUI
import WatchKit

struct VoiceResponsePanel: View {
    let request: ApprovalRequest
    let onSubmit: (String) -> Void

    @State private var isRecording = false
    @State private var transcription = ""
    @State private var recordingDuration: TimeInterval = 0
    @State private var timer: Timer?
    @State private var ringScale: CGFloat = 1.0

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack(spacing: 6) {
                Image(systemName: "waveform.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(MadronaTheme.evergreen)

                Text("Voice Reply")
                    .font(MadronaTheme.titleFont)
                    .foregroundStyle(.white)

                Spacer()
            }

            // Context
            Text(request.action)
                .font(MadronaTheme.captionFont)
                .foregroundStyle(.white.opacity(0.5))
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()

            // Recording visualizer
            ZStack {
                // Outer pulse rings
                if isRecording {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .stroke(
                                MadronaTheme.evergreen.opacity(0.15 - Double(i) * 0.04),
                                lineWidth: 1.5
                            )
                            .scaleEffect(ringScale + CGFloat(i) * 0.15)
                    }
                }

                // Main recording button
                Circle()
                    .fill(
                        isRecording
                            ? AnyShapeStyle(
                                RadialGradient(
                                    colors: [MadronaTheme.ember, MadronaTheme.ember.opacity(0.6)],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: 28
                                )
                            )
                            : AnyShapeStyle(
                                RadialGradient(
                                    colors: [MadronaTheme.evergreen, MadronaTheme.cedar],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: 28
                                )
                            )
                    )
                    .frame(width: 56, height: 56)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.75)
                    )
                    .scaleEffect(isRecording ? 1.08 : 1.0)

                // Icon
                Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .contentTransition(.symbolEffect(.replace))

                // Waveform underneath
                if isRecording {
                    WaveformVisualizer(isRecording: isRecording)
                        .offset(y: 42)
                }
            }
            .frame(width: 120, height: 120)
            .onTapGesture {
                toggleRecording()
            }

            // Duration / Status
            if isRecording {
                Text(formatDuration(recordingDuration))
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(MadronaTheme.ember)
            } else if !transcription.isEmpty {
                Text(transcription)
                    .font(MadronaTheme.captionFont)
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 8)
            } else {
                Text("Tap to speak")
                    .font(MadronaTheme.captionFont)
                    .foregroundStyle(.white.opacity(0.4))
            }

            Spacer()

            // Send button (after recording)
            if !transcription.isEmpty && !isRecording {
                Button {
                    onSubmit(transcription)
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
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    // MARK: - Recording Logic

    private func toggleRecording() {
        withAnimation(.spring(response: 0.3)) {
            isRecording.toggle()
        }

        if isRecording {
            WKInterfaceDevice.current().play(.start)
            recordingDuration = 0
            transcription = ""

            // Animate rings
            withAnimation(
                .easeInOut(duration: 1.2)
                .repeatForever(autoreverses: true)
            ) {
                ringScale = 1.3
            }

            // Timer for duration display
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
                recordingDuration += 0.1
            }
        } else {
            WKInterfaceDevice.current().play(.stop)
            timer?.invalidate()
            timer = nil
            ringScale = 1.0

            // Simulate transcription (replace with actual speech-to-text)
            simulateTranscription()
        }
    }

    private func simulateTranscription() {
        // In production, integrate with Apple's Speech framework
        let demoResponses = [
            "Yes, approved. Go ahead.",
            "Approve and proceed with caution.",
            "Looks good, execute now.",
            "Approve the deployment.",
        ]
        withAnimation {
            transcription = demoResponses.randomElement() ?? "Approved"
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let seconds = Int(duration) % 60
        let tenths = Int(duration * 10) % 10
        return String(format: "0:%02d.%d", seconds, tenths)
    }
}
