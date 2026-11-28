import CoreGraphics

/// Pure decision logic behind `View.onHorizontalSwipe` (Components.swift).
/// CoreGraphics-only so it can be unit-checked on macOS without the iOS SDK.
enum SwipeClassifier {
    enum Direction: Equatable {
        /// Finger moved right-to-left. Means "next".
        case left
        /// Finger moved left-to-right. Means "previous".
        case right
    }

    /// Horizontal movement must exceed vertical movement by this factor.
    static let dominanceRatio: CGFloat = 1.5
    /// Movement below this never starts a drag, so taps cannot become swipes.
    static let minimumDragDistance: CGFloat = 20

    /// Classifies a completed drag. Returns nil for short, vertical or diagonal movement.
    static func direction(for translation: CGSize, threshold: CGFloat) -> Direction? {
        let dx = translation.width
        let dy = translation.height
        guard dx.isFinite, dy.isFinite, threshold.isFinite else { return nil }
        let required = max(threshold, minimumDragDistance)
        guard abs(dx) >= required, abs(dx) > abs(dy) * dominanceRatio else { return nil }
        return dx < 0 ? .left : .right
    }
}
