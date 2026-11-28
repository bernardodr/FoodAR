import SwiftUI

// Camera overlays (worker B). Quiet, Apple-Camera-like controls drawn over the live AR view.
// White content only ever sits on a dark translucent backing (`cameraOverlayBacking`).
// All views are purely presentational: values in, closures out. The lead positions them.

// MARK: - Restaurant header

/// Quiet restaurant name at top-left; "Reposition dish" icon button at top-right when placed.
/// Fills its offered width; the caller applies horizontal padding (16 pt) and respects safe areas.
struct RestaurantHeader: View {
    private let name: String
    private let showsReposition: Bool
    private let onReposition: () -> Void
    private let showsShare: Bool
    private let isShareEnabled: Bool
    private let onSharePhoto: () -> Void
    private let onShareClip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(name: String, showsReposition: Bool, onReposition: @escaping () -> Void,
         showsShare: Bool = false, isShareEnabled: Bool = true,
         onSharePhoto: @escaping () -> Void = {}, onShareClip: @escaping () -> Void = {}) {
        self.name = name
        self.showsReposition = showsReposition
        self.onReposition = onReposition
        self.showsShare = showsShare
        self.isShareEnabled = isShareEnabled
        self.onSharePhoto = onSharePhoto
        self.onShareClip = onShareClip
    }

    var body: some View {
        HStack(alignment: .center, spacing: FoodARTheme.Spacing.medium) {
            Text(name)
                .foodARFont(.overlay)
                .lineLimit(2)
                .padding(.horizontal, 14)
                .padding(.vertical, FoodARTheme.Spacing.small)
                .frame(minHeight: 36)
                .cameraOverlayBacking(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: FoodARTheme.Spacing.medium)

            if showsShare {
                ShareCaptureMenu(isEnabled: isShareEnabled, onSharePhoto: onSharePhoto, onShareClip: onShareClip)
                    .transition(.opacity)
            }

            if showsReposition {
                Button(action: onReposition) {
                    Image(systemName: "scope")
                }
                .buttonStyle(OverlayIconButtonStyle())
                .accessibilityLabel("Reposition dish")
                .accessibilityHint("Clears the placement so you can place the dish again.")
                .transition(.opacity)
            }
        }
        .frame(minHeight: FoodARTheme.minTouchTarget)
        .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: showsReposition)
        .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: showsShare)
    }
}

// MARK: - Status pill

/// Calm guidance text such as "Finding your table…", optionally with a small spinner.
struct StatusPill: View {
    private let text: String
    private let showsProgress: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(text: String, showsProgress: Bool = false) {
        self.text = text
        self.showsProgress = showsProgress
    }

    var body: some View {
        HStack(spacing: FoodARTheme.Spacing.small) {
            if showsProgress {
                ProgressView()
                    .controlSize(.small)
                    .transition(.opacity)
            }
            Text(text)
                .foodARFont(.overlay)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, FoodARTheme.Spacing.large)
        .padding(.vertical, 10)
        .cameraOverlayBacking(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: text)
        .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: showsProgress)
    }
}

// MARK: - Placement reticle

/// Subtle aiming ring. Dashed and softer while scanning; solid with a centre dot when a table is found.
/// Its frame is a fixed 76 × 76 pt square whose centre is the aim point, so the lead can use the
/// frame's midpoint as the raycast point. Never intercepts touches; hidden from VoiceOver.
struct PlacementReticle: View {
    private let isReady: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(isReady: Bool) {
        self.isReady = isReady
    }

    private var ringStyle: StrokeStyle {
        StrokeStyle(lineWidth: isReady ? 2.5 : 1.5, lineCap: .round, dash: isReady ? [] : [5, 7])
    }

    var body: some View {
        ZStack {
            // Soft dark halo keeps the ring visible on white tablecloths; not a glow.
            Circle()
                .stroke(Color.black.opacity(0.22),
                        style: StrokeStyle(lineWidth: ringStyle.lineWidth + 2, lineCap: .round, dash: ringStyle.dash))
            Circle()
                .stroke(Color.white.opacity(isReady ? 0.95 : 0.7), style: ringStyle)
            Circle()
                .fill(Color.white)
                .frame(width: 6, height: 6)
                .overlay { Circle().stroke(Color.black.opacity(0.25), lineWidth: 1) }
                .opacity(isReady ? 1 : 0)
        }
        .frame(width: 64, height: 64)
        .scaleEffect(isReady ? 1 : 0.9)
        .frame(width: 76, height: 76)
        .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: isReady)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Place button

/// Forest capsule "Tap to place". Disabled (neutral dark backing) until the reticle hits a table.
/// This is the accessible placement action; VoiceOver label "Place dish on table".
struct PlaceDishButton: View {
    private let isEnabled: Bool
    private let action: () -> Void

    init(isEnabled: Bool, action: @escaping () -> Void) {
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text("Tap to place")
        }
        .buttonStyle(PrimaryCapsuleButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel("Place dish on table")
        .accessibilityHint(isEnabled ? Text("") : Text("Point your camera at the table first."))
    }
}

// MARK: - Browse without AR

/// Low-prominence fallback action shown while scanning.
struct BrowseWithoutARButton: View {
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text("Browse without AR")
                .foodARFont(.caption)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .cameraOverlayCapsule()
                .frame(minHeight: FoodARTheme.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows the menu without the camera.")
    }
}

// MARK: - Dish load error

/// Compact cream banner for a dish whose 3D model failed to load. The last committed dish stays shown.
/// Announces its message to VoiceOver when it appears or changes.
struct DishLoadErrorBanner: View {
    private let message: String
    private let onRetry: () -> Void
    private let onSkip: (() -> Void)?

    init(message: String, onRetry: @escaping () -> Void, onSkip: (() -> Void)?) {
        self.message = message
        self.onRetry = onRetry
        self.onSkip = onSkip
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: FoodARTheme.Spacing.small) {
                messageLabel
                Spacer(minLength: 4)
                actions
            }
            VStack(alignment: .leading, spacing: 0) {
                messageLabel
                    .padding(.top, FoodARTheme.Spacing.small)
                HStack {
                    Spacer(minLength: 0)
                    actions
                }
            }
        }
        .padding(.leading, FoodARTheme.Spacing.large)
        .padding(.trailing, FoodARTheme.Spacing.small)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(FoodARTheme.cream.opacity(0.97))
                .shadow(color: .black.opacity(0.16), radius: 12, x: 0, y: 4)
        }
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .contain)
        .onAppear { announce() }
        .onChange(of: message) { announce() }
    }

    private var messageLabel: some View {
        HStack(alignment: .firstTextBaseline, spacing: FoodARTheme.Spacing.small) {
            Image(systemName: "exclamationmark.circle")
                .foregroundStyle(FoodARTheme.charcoal)
                .accessibilityHidden(true)
            Text(message)
                .foregroundStyle(FoodARTheme.charcoal)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foodARFont(.body)
    }

    private var actions: some View {
        HStack(spacing: 4) {
            if let onSkip {
                Button("Skip", action: onSkip)
                    .buttonStyle(BannerTextButtonStyle(isProminent: false))
                    .accessibilityHint("Shows the next dish instead.")
            }
            Button("Retry", action: onRetry)
                .buttonStyle(BannerTextButtonStyle(isProminent: true))
                .accessibilityLabel("Retry loading dish")
        }
        .fixedSize()
    }

    private func announce() {
        AccessibilityNotification.Announcement(message).post()
    }
}

/// Compact text button with a 44 pt target, for use inside the cream error banner.
private struct BannerTextButtonStyle: ButtonStyle {
    let isProminent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foodARFont(isProminent ? .button : .body)
            .foregroundStyle(isProminent ? FoodARTheme.forest : FoodARTheme.secondary)
            .padding(.horizontal, FoodARTheme.Spacing.medium)
            .frame(minWidth: FoodARTheme.minTouchTarget, minHeight: FoodARTheme.minTouchTarget)
            .background {
                Capsule(style: .continuous)
                    .fill(FoodARTheme.forest.opacity(isProminent ? (configuration.isPressed ? 0.16 : 0.08)
                                                                 : (configuration.isPressed ? 0.08 : 0)))
                    .padding(.vertical, 4)
            }
            .contentShape(Rectangle())
    }
}
