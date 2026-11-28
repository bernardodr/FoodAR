import SwiftUI

/// Actions available once a dish is on the table, placed just above the dish card so they sit in
/// the thumb zone (HIG: primary actions within easy reach, labelled rather than icon-only).
/// Liquid Glass on iOS 26+, grouped in one `GlassEffectContainer` so the shapes blend.
struct PlacedActionBar: View {
    private let isShareEnabled: Bool
    private let restaurantName: String
    private let onReposition: () -> Void
    private let onSharePhoto: () -> Void
    private let onShareClip: () -> Void
    private let onShareRestaurant: () -> Void

    init(isShareEnabled: Bool,
         restaurantName: String,
         onReposition: @escaping () -> Void,
         onSharePhoto: @escaping () -> Void,
         onShareClip: @escaping () -> Void,
         onShareRestaurant: @escaping () -> Void) {
        self.isShareEnabled = isShareEnabled
        self.restaurantName = restaurantName
        self.onReposition = onReposition
        self.onSharePhoto = onSharePhoto
        self.onShareClip = onShareClip
        self.onShareRestaurant = onShareRestaurant
    }

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: FoodARTheme.Spacing.medium) { layout }
        } else {
            layout
        }
    }

    /// Side by side normally; stacked at very large text sizes so nothing truncates.
    private var layout: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: FoodARTheme.Spacing.medium) {
                repositionButton
                Spacer(minLength: FoodARTheme.Spacing.small)
                shareMenu
            }
            VStack(alignment: .trailing, spacing: FoodARTheme.Spacing.small) {
                shareMenu
                repositionButton
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var repositionButton: some View {
        Button(action: onReposition) {
            Label("Reposition", systemImage: "scope")
        }
        .buttonStyle(OverlayCapsuleButtonStyle())
        .accessibilityLabel("Reposition dish")
        .accessibilityHint("Clears the placement so you can place the dish again.")
    }

    private var shareMenu: some View {
        ShareCaptureMenu(isEnabled: isShareEnabled, restaurantName: restaurantName,
                         onSharePhoto: onSharePhoto, onShareClip: onShareClip,
                         onShareRestaurant: onShareRestaurant)
    }
}

/// "Share" — a native menu offering the two captures (like Camera's photo/video choice), followed
/// by the system share sheet. Prominent Forest glass capsule with a text label.
struct ShareCaptureMenu: View {
    private let isEnabled: Bool
    private let restaurantName: String
    private let onSharePhoto: () -> Void
    private let onShareClip: () -> Void
    private let onShareRestaurant: () -> Void

    init(isEnabled: Bool, restaurantName: String,
         onSharePhoto: @escaping () -> Void, onShareClip: @escaping () -> Void,
         onShareRestaurant: @escaping () -> Void) {
        self.isEnabled = isEnabled
        self.restaurantName = restaurantName
        self.onSharePhoto = onSharePhoto
        self.onShareClip = onShareClip
        self.onShareRestaurant = onShareRestaurant
    }

    var body: some View {
        Menu {
            Button(action: onSharePhoto) {
                Label("Share Photo", systemImage: "camera")
            }
            Button(action: onShareClip) {
                Label("Share 5-Second Clip", systemImage: "video")
            }
            Divider()
            Button(action: onShareRestaurant) {
                // Title + subtitle, as in system menus.
                Label {
                    Text("Share \(restaurantName)")
                    Text("App Clip link")
                } icon: {
                    Image(systemName: "appclip")
                }
            }
            .accessibilityLabel("Share \(restaurantName) App Clip link")
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
                .labelStyle(.titleAndIcon)
                .frame(minHeight: 26)
        }
        .menuStyle(.button)
        .buttonStyle(PrimaryCapsuleButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel("Share")
        .accessibilityHint("Share a photo or a 5-second clip of the dish, or this restaurant's App Clip link.")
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

/// Who else is at the table (multiplayer, experimental). Quiet glass pill in the header.
struct TablePresencePill: View {
    private let names: [String]

    init(names: [String]) {
        self.names = names
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "person.2.fill")
                .imageScale(.small)
            Text(names.count == 1 ? names[0] : "\(names.count) at your table")
                .foodARFont(.overlay)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, FoodARTheme.Spacing.small)
        .frame(minHeight: 36)
        .cameraOverlayBacking(Capsule(style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("At your table: \(names.joined(separator: ", "))")
    }
}
