import CoreGraphics

// Checks for FoodAR/Design/SwipeClassifier.swift (worker B): the pure decision behind onHorizontalSwipe.
// Left = next, right = previous; taps, short, vertical and diagonal drags must not fire.

func runSwipeClassifierChecks() {
    group("SwipeClassifier", owner: "B (UI)") {
        func dir(_ dx: CGFloat, _ dy: CGFloat, threshold: CGFloat = 50) -> SwipeClassifier.Direction? {
            SwipeClassifier.direction(for: CGSize(width: dx, height: dy), threshold: threshold)
        }
        check(dir(0, 0) == nil, "a tap (no movement) is not a swipe")
        check(dir(12, 2) == nil && dir(-30, 0) == nil, "short drags below the threshold are ignored")
        check(dir(-60, 5) == .left, "right-to-left drag past threshold -> .left (next)")
        check(dir(60, 5) == .right, "left-to-right drag past threshold -> .right (previous)")
        check(dir(50, 0) == .right && dir(-50, 0) == .left, "exactly at the threshold fires")
        check(dir(5, 120) == nil && dir(-5, -120) == nil, "vertical drags (details sheet / scroll) never swipe")
        check(dir(60, 50) == nil, "diagonal drag without clear horizontal dominance is ignored")
        check(dir(15, 0, threshold: 5) == nil, "a tiny caller threshold cannot go below the minimum drag distance")
        check(dir(.nan, 0) == nil && dir(.infinity, 0) == nil, "non-finite translation is ignored")
    }
}
