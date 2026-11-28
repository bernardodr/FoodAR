import Foundation

/// A request to show the dish at `index`. Only the most recent request may commit.
struct SelectionRequest: Equatable, Sendable {
    let id: Int
    let index: Int
}

/// Pure latest-wins bookkeeping for dish selection (lead-owned).
/// Foundation-only so it can be checked on macOS without Xcode.
struct SelectionSequencer: Equatable, Sendable {
    let count: Int
    /// The dish whose model + metadata are currently shown.
    private(set) var committedIndex: Int
    /// The dish the user most recently asked for (equals `committedIndex` when nothing is pending).
    private(set) var requestedIndex: Int
    private(set) var latestRequestID: Int = 0

    init(count: Int, initialIndex: Int = 0) {
        self.count = max(0, count)
        let clamped = count > 0 ? min(max(0, initialIndex), count - 1) : 0
        committedIndex = clamped
        requestedIndex = clamped
    }

    var hasPending: Bool { requestedIndex != committedIndex }
    var canStepBackward: Bool { count > 0 && requestedIndex > 0 }
    var canStepForward: Bool { count > 0 && requestedIndex < count - 1 }

    /// Requests the neighbour of the latest *requested* index (so rapid swipes accumulate).
    /// Returns nil at the bounds or for an empty menu.
    mutating func requestStep(_ delta: Int) -> SelectionRequest? {
        guard delta != 0 else { return nil }
        return request(index: requestedIndex + delta)
    }

    mutating func request(index: Int) -> SelectionRequest? {
        guard count > 0, (0..<count).contains(index) else { return nil }
        latestRequestID += 1
        requestedIndex = index
        return SelectionRequest(id: latestRequestID, index: index)
    }

    func isLatest(_ request: SelectionRequest) -> Bool {
        request.id == latestRequestID
    }

    /// Commits only if `request` is still the latest. Returns whether it committed.
    @discardableResult
    mutating func commit(_ request: SelectionRequest) -> Bool {
        guard isLatest(request) else { return false }
        committedIndex = request.index
        requestedIndex = request.index
        return true
    }

    /// Abandons any pending request (load failure, reposition, mode change).
    /// Outstanding requests become stale; selection stays on the committed dish.
    mutating func cancelPending() {
        latestRequestID += 1
        requestedIndex = committedIndex
    }
}
