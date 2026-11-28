import SwiftUI

// Shared FoodAR building blocks (worker B). Values + closures only; no app state.

// MARK: - Horizontal swipe

extension View {
    /// Horizontal-dominant swipe; left = next, right = previous. Must not fire from taps.
    ///
    /// Fires at most once per drag, when the drag ends, if the horizontal travel is at least
    /// `threshold` and clearly dominates vertical travel (see `SwipeClassifier`). The drag only
    /// starts after 20 pt of movement, so taps on buttons inside the view still work, and it is
    /// attached as a simultaneous gesture, so child buttons and scroll views keep their own gestures.
    func onHorizontalSwipe(
        threshold: CGFloat = 50,
        onLeft: @escaping () -> Void,
        onRight: @escaping () -> Void
    ) -> some View {
        modifier(HorizontalSwipeModifier(threshold: threshold, onLeft: onLeft, onRight: onRight))
    }
}

private struct HorizontalSwipeModifier: ViewModifier {
    let threshold: CGFloat
    let onLeft: () -> Void
    let onRight: () -> Void

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: SwipeClassifier.minimumDragDistance, coordinateSpace: .local)
                .onEnded { value in
                    switch SwipeClassifier.direction(for: value.translation, threshold: threshold) {
                    case .left?: onLeft()
                    case .right?: onRight()
                    case nil: break
                    }
                }
        )
    }
}

// MARK: - Camera overlay backing

extension View {
    /// Dark translucent backing for white content drawn over the live camera.
    /// Becomes nearly opaque with Reduce Transparency or Increase Contrast, so white text never
    /// sits on bright camera content without enough contrast.
    func cameraOverlayBacking<S: InsettableShape>(_ shape: S) -> some View {
        modifier(CameraOverlayBackingModifier(shape: shape))
    }

    /// Capsule version of `cameraOverlayBacking(_:)`.
    func cameraOverlayCapsule() -> some View {
        cameraOverlayBacking(Capsule(style: .continuous))
    }
}

private struct CameraOverlayBackingModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            // Liquid Glass. The system already strengthens glass for Reduce Transparency /
            // Increase Contrast; the dark tint keeps white content legible on bright tables.
            content
                .foregroundStyle(FoodARTheme.white)
                .tint(FoodARTheme.white)
                .environment(\.colorScheme, .dark)
                .glassEffect(.regular.tint(FoodARTheme.overlayGlassTint), in: shape)
        } else {
            classicBody(content: content)
        }
    }

    private func classicBody(content: Content) -> some View {
        let opaque = reduceTransparency || contrast == .increased
        return content
            .foregroundStyle(FoodARTheme.white)
            .tint(FoodARTheme.white)
            .environment(\.colorScheme, .dark)
            .background {
                ZStack {
                    if !opaque {
                        shape.fill(.ultraThinMaterial)
                    }
                    shape.fill(opaque ? FoodARTheme.overlayTintOpaque : FoodARTheme.overlayTint)
                    shape.strokeBorder(Color.white.opacity(opaque ? 0.35 : 0.12), lineWidth: 0.5)
                }
                .environment(\.colorScheme, .dark)
            }
    }
}

// MARK: - Button styles

/// Circular icon button for camera overlays (e.g. reposition). Always at least 44 × 44 pt.
struct OverlayIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        OverlayIconButtonBody(configuration: configuration)
    }
}

private struct OverlayIconButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var diameter: CGFloat = FoodARTheme.minTouchTarget

    var body: some View {
        let size = max(diameter, FoodARTheme.minTouchTarget)
        let label = configuration.label
            .font(.system(size: 17, weight: .semibold))
            .imageScale(.large)
            .frame(width: size, height: size)
        Group {
            if #available(iOS 26, *) {
                label
                    .foregroundStyle(FoodARTheme.white)
                    .environment(\.colorScheme, .dark)
                    .glassEffect(.regular.tint(FoodARTheme.overlayGlassTint).interactive(), in: Circle())
            } else {
                label.cameraOverlayBacking(Circle())
            }
        }
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .contentShape(Circle())
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Round arrow button used on the cream dish card. 44 × 44 pt target, forest glyph.
struct CardArrowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CardArrowButtonBody(configuration: configuration)
    }
}

private struct CardArrowButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var diameter: CGFloat = FoodARTheme.minTouchTarget

    var body: some View {
        let size = max(diameter, FoodARTheme.minTouchTarget)
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(isEnabled ? FoodARTheme.accent : FoodARTheme.cardSecondaryText.opacity(0.45))
            .frame(width: size, height: size)
            .background {
                Circle().fill(isEnabled ? FoodARTheme.accent.opacity(configuration.isPressed ? 0.22 : 0.12)
                                        : FoodARTheme.cardSecondaryText.opacity(0.08))
            }
            .contentShape(Circle())
    }
}

/// Filled Forest capsule: the single primary action on a screen ("Tap to place", "Try AR again").
struct PrimaryCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryCapsuleButtonBody(configuration: configuration)
    }
}

private struct PrimaryCapsuleButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let label = configuration.label
            .foodARFont(.button)
            .multilineTextAlignment(.center)
            .padding(.horizontal, FoodARTheme.Spacing.extraLarge)
            .padding(.vertical, FoodARTheme.Spacing.medium)
            .frame(minWidth: FoodARTheme.minTouchTarget, minHeight: FoodARTheme.minTouchTarget)

        Group {
            if #available(iOS 26, *) {
                if isEnabled {
                    label
                        .foregroundStyle(FoodARTheme.white)
                        .glassEffect(.regular.tint(FoodARTheme.forest.opacity(0.9)).interactive(),
                                     in: Capsule(style: .continuous))
                } else {
                    label
                        .opacity(0.7)
                        .cameraOverlayCapsule()
                }
            } else if isEnabled {
                label
                    .foregroundStyle(FoodARTheme.cream)
                    .background {
                        Capsule(style: .continuous)
                            .fill(FoodARTheme.forest.opacity(configuration.isPressed ? 0.85 : 1))
                            .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                    }
            } else {
                // Disabled: neutral dark backing so the dimmed label stays legible over the camera.
                label
                    .opacity(0.7)
                    .cameraOverlayCapsule()
            }
        }
        .contentShape(Capsule(style: .continuous))
        .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Labelled capsule for secondary actions over the camera ("Reposition"). Glass on iOS 26+.
struct OverlayCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        OverlayCapsuleButtonBody(configuration: configuration)
    }
}

private struct OverlayCapsuleButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let label = configuration.label
            .foodARFont(.button)
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, 18)
            .padding(.vertical, FoodARTheme.Spacing.medium)
            .frame(minWidth: FoodARTheme.minTouchTarget, minHeight: 50)
        Group {
            if #available(iOS 26, *) {
                label
                    .foregroundStyle(FoodARTheme.white)
                    .environment(\.colorScheme, .dark)
                    .glassEffect(.regular.tint(FoodARTheme.overlayGlassTint).interactive(),
                                 in: Capsule(style: .continuous))
            } else {
                label.cameraOverlayCapsule()
            }
        }
        .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
        .contentShape(Capsule(style: .continuous))
        .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Outlined Forest capsule for secondary actions on cream surfaces ("Open Settings").
struct SecondaryCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foodARFont(.button)
            .multilineTextAlignment(.center)
            .foregroundStyle(FoodARTheme.forest)
            .padding(.horizontal, FoodARTheme.Spacing.extraLarge)
            .padding(.vertical, FoodARTheme.Spacing.medium)
            .frame(minWidth: FoodARTheme.minTouchTarget, minHeight: FoodARTheme.minTouchTarget)
            .background {
                Capsule(style: .continuous)
                    .fill(FoodARTheme.forest.opacity(configuration.isPressed ? 0.12 : 0))
            }
            .overlay {
                Capsule(style: .continuous).strokeBorder(FoodARTheme.forest.opacity(0.6), lineWidth: 1)
            }
            .contentShape(Capsule(style: .continuous))
    }
}

// MARK: - Small shared views

/// Page dots for the dish position. Decorative: position is exposed as text elsewhere.
struct PageDots: View {
    let count: Int
    let index: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(count, 0), id: \.self) { position in
                Circle()
                    .fill(position == index ? FoodARTheme.accent : FoodARTheme.cardSecondaryText.opacity(0.35))
                    .frame(width: position == index ? 7 : 6, height: position == index ? 7 : 6)
            }
        }
        .accessibilityHidden(true)
    }
}
