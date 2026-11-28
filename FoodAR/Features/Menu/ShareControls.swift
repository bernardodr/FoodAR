import SwiftUI

/// Share button for the camera header. A native menu offers the two captures, like Camera's
/// photo/video choice; the system share sheet follows. Same circular overlay style as Reposition.
struct ShareCaptureMenu: View {
    private let isEnabled: Bool
    private let onSharePhoto: () -> Void
    private let onShareClip: () -> Void

    init(isEnabled: Bool, onSharePhoto: @escaping () -> Void, onShareClip: @escaping () -> Void) {
        self.isEnabled = isEnabled
        self.onSharePhoto = onSharePhoto
        self.onShareClip = onShareClip
    }

    var body: some View {
        Menu {
            Button(action: onSharePhoto) {
                Label("Share Photo", systemImage: "camera")
            }
            Button(action: onShareClip) {
                Label("Share 5-Second Clip", systemImage: "video")
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .menuStyle(.button)
        .buttonStyle(OverlayIconButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel("Share")
        .accessibilityHint("Share a photo or a 5-second clip of the dish on your table.")
    }
}

/// Camera-style recording badge shown while a clip records. Red dot + monospaced countdown.
struct RecordingIndicator: View {
    private let secondsRemaining: Int

    init(secondsRemaining: Int) {
        self.secondsRemaining = secondsRemaining
    }

    var body: some View {
        HStack(spacing: FoodARTheme.Spacing.small) {
            Circle()
                .fill(Color.red)
                .frame(width: 10, height: 10)
            Text("0:0\(max(0, secondsRemaining))")
                .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .contentTransition(.numericText(countsDown: true))
        }
        .padding(.horizontal, FoodARTheme.Spacing.large)
        .padding(.vertical, FoodARTheme.Spacing.small)
        .frame(minHeight: 36)
        .cameraOverlayBacking(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Recording, \(max(0, secondsRemaining)) seconds left")
    }
}
