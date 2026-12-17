import SwiftUI

/// Snapchat-style shutter: tap for a photo, hold to record a short clip.
struct ShutterButton: View {
    let isRecording: Bool
    let recordingStarted: Date?
    let onTap: () -> Void
    let onHoldStart: () -> Void
    let onHoldEnd: () -> Void

    @State private var isPressing = false
    @State private var holdTask: Task<Void, Never>?

    var body: some View {
        TimelineView(.animation(paused: !isRecording)) { context in
            let progress = recordingStarted.map {
                min(1, context.date.timeIntervalSince($0) / CameraController.maxClipSeconds)
            } ?? 0
            ZStack {
                Circle()
                    .stroke(.white, lineWidth: 6)
                    .frame(width: 84, height: 84)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.brand, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 84, height: 84)
                Circle()
                    .fill(isRecording ? Color.red : Color.brand.opacity(isPressing ? 0.9 : 0.35))
                    .frame(width: isRecording ? 40 : 70, height: isRecording ? 40 : 70)
                    .animation(.spring(duration: 0.25), value: isRecording)
            }
            .scaleEffect(isRecording ? 1.15 : (isPressing ? 0.93 : 1))
            .animation(.spring(duration: 0.25), value: isPressing)
        }
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isPressing else { return }
                    isPressing = true
                    holdTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(300))
                        if !Task.isCancelled && isPressing { onHoldStart() }
                    }
                }
                .onEnded { _ in
                    isPressing = false
                    holdTask?.cancel()
                    if isRecording { onHoldEnd() } else { onTap() }
                }
        )
        .sensoryFeedback(.impact(weight: .medium), trigger: isRecording)
        .accessibilityLabel("Snap a set")
        .accessibilityHint("Tap to take a photo, hold to record a short video")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onTap() }
    }
}
