import Foundation

// Checks for FoodAR/Features/Experience/SelectionSequencer.swift (lead-owned).
// Latest-wins selection: rapid swipes accumulate, stale loads can never commit.

func runSelectionSequencerChecks() {
    group("SelectionSequencer", owner: "Lead") {
        checkEmptyAndBounds()
        checkRapidSteps()
        checkStaleRequests()
        checkCancelPending()
        checkRepeatedCycles()
    }
}

private func checkEmptyAndBounds() {
    var empty = SelectionSequencer(count: 0)
    check(!empty.canStepForward && !empty.canStepBackward, "empty menu: cannot step either way")
    check(empty.requestStep(1) == nil && empty.requestStep(-1) == nil, "empty menu: requestStep returns nil")
    check(empty.request(index: 0) == nil, "empty menu: request(index: 0) returns nil")
    check(!empty.hasPending && empty.latestRequestID == 0, "empty menu: nothing pending, no request IDs issued")
    check(SelectionSequencer(count: -3).count == 0, "negative count is clamped to 0")

    check(SelectionSequencer(count: 3, initialIndex: 7).committedIndex == 2, "init clamps initialIndex above range to last")
    check(SelectionSequencer(count: 3, initialIndex: -1).committedIndex == 0, "init clamps negative initialIndex to 0")

    var first = SelectionSequencer(count: 3)
    check(!first.canStepBackward && first.canStepForward, "at index 0: no previous, next available")
    check(first.requestStep(-1) == nil, "at index 0: requestStep(-1) returns nil")
    check(first.latestRequestID == 0 && first.requestedIndex == 0, "rejected step does not consume an ID or move the selection")
    check(first.requestStep(0) == nil, "requestStep(0) returns nil")
    check(first.request(index: 3) == nil && first.request(index: -1) == nil, "request(index:) out of range returns nil")

    var last = SelectionSequencer(count: 3, initialIndex: 2)
    check(!last.canStepForward && last.canStepBackward, "at last index: no next, previous available")
    check(last.requestStep(1) == nil, "at last index: requestStep(+1) returns nil")

    var single = SelectionSequencer(count: 1)
    check(!single.canStepForward && !single.canStepBackward
            && single.requestStep(1) == nil && single.requestStep(-1) == nil,
          "single dish: no navigation either way")
}

private func checkRapidSteps() {
    var s = SelectionSequencer(count: 3)
    let r1 = s.requestStep(1)
    let r2 = s.requestStep(1)
    let r3 = s.requestStep(1)
    check(r1?.index == 1 && r2?.index == 2, "rapid steps accumulate from the requested index (0 -> 1 -> 2)",
          "got \(describe(r1?.index)), \(describe(r2?.index))")
    check(r3 == nil && !s.canStepForward, "rapid steps stop at the last index although nothing committed yet")
    check(s.committedIndex == 0, "rapid steps leave committedIndex unchanged until commit", "committed=\(s.committedIndex)")
    check(s.requestedIndex == 2 && s.hasPending, "rapid steps: requestedIndex = 2, hasPending")
    check((r1?.id ?? .max) < (r2?.id ?? .min), "request IDs strictly increase")
    let back = s.requestStep(-1)
    check(back?.index == 1, "rapid back-step accumulates from requested index (2 -> 1), not committed index",
          "got \(describe(back?.index))")
}

private func checkStaleRequests() {
    var s = SelectionSequencer(count: 3)
    guard let older = s.requestStep(1), let newer = s.requestStep(1) else {
        check(false, "stale requests: setup produced requests")
        return
    }
    check(!s.isLatest(older) && s.isLatest(newer), "only the newest request is latest")
    check(!s.commit(older), "stale request cannot commit after a newer one was issued")
    check(s.committedIndex == 0 && s.requestedIndex == 2, "rejected stale commit leaves both indices unchanged",
          "committed=\(s.committedIndex) requested=\(s.requestedIndex)")
    check(s.commit(newer), "latest request commits")
    check(s.committedIndex == 2 && s.requestedIndex == 2 && !s.hasPending,
          "commit of latest updates committedIndex and requestedIndex",
          "committed=\(s.committedIndex) requested=\(s.requestedIndex)")
    check(!s.commit(older) && s.committedIndex == 2, "late stale completion after the newer commit is still rejected")

    // Swipe next then immediately previous: the load for "next" must not land.
    var thereAndBack = SelectionSequencer(count: 3)
    if let next = thereAndBack.requestStep(1), let previous = thereAndBack.requestStep(-1) {
        check(previous.index == 0 && !thereAndBack.hasPending, "next-then-previous returns the request to the committed dish")
        check(!thereAndBack.commit(next) && thereAndBack.committedIndex == 0,
              "next-then-previous: the abandoned 'next' load cannot commit")
        check(thereAndBack.commit(previous) && thereAndBack.committedIndex == 0, "next-then-previous: the return request commits")
    } else {
        check(false, "next-then-previous: setup produced requests")
    }
}

private func checkCancelPending() {
    var s = SelectionSequencer(count: 3)
    guard let pending = s.requestStep(1) else {
        check(false, "cancelPending: setup produced a request")
        return
    }
    s.cancelPending()
    check(!s.isLatest(pending), "cancelPending: outstanding request is no longer latest")
    check(!s.commit(pending), "cancelPending: outstanding request cannot commit")
    check(s.requestedIndex == s.committedIndex && s.committedIndex == 0 && !s.hasPending,
          "cancelPending restores requestedIndex = committedIndex",
          "committed=\(s.committedIndex) requested=\(s.requestedIndex)")
    let next = s.requestStep(1)
    check(next?.index == 1 && (next?.id ?? 0) > pending.id,
          "after cancelPending the next step starts from the committed index with a fresh ID",
          "got index \(describe(next?.index)) id \(describe(next?.id)) vs cancelled id \(pending.id)")

    var idle = SelectionSequencer(count: 2)
    idle.cancelPending()
    check(idle.committedIndex == 0 && idle.requestedIndex == 0 && !idle.hasPending,
          "cancelPending with nothing pending keeps the committed selection")
}

private func checkRepeatedCycles() {
    // 10 successive swaps on the same anchor: ping-pong through a 3-dish menu.
    var s = SelectionSequencer(count: 3)
    var expected = 0
    var direction = 1
    var lastID = 0
    var problems: [String] = []
    for cycle in 1...10 {
        if !(0..<3).contains(expected + direction) { direction = -direction }
        guard let request = s.requestStep(direction) else {
            problems.append("cycle \(cycle): requestStep(\(direction)) returned nil")
            break
        }
        expected += direction
        if request.index != expected { problems.append("cycle \(cycle): requested \(request.index), expected \(expected)") }
        if request.id <= lastID { problems.append("cycle \(cycle): id \(request.id) not > \(lastID)") }
        lastID = request.id
        if !s.commit(request) { problems.append("cycle \(cycle): commit rejected") }
        if s.committedIndex != expected || s.requestedIndex != expected || s.hasPending {
            problems.append("cycle \(cycle): committed=\(s.committedIndex) requested=\(s.requestedIndex) pending=\(s.hasPending)")
        }
    }
    check(problems.isEmpty, "10 successive request/commit cycles stay consistent", problems.joined(separator: "; "))

    // 10 cycles where a stale load finishes after the newer one: stale must always be rejected.
    var t = SelectionSequencer(count: 3)
    var staleProblems: [String] = []
    for cycle in 1...10 {
        let forward = t.committedIndex < 2
        guard let stale = t.requestStep(forward ? 1 : -1) else {
            staleProblems.append("cycle \(cycle): first request nil")
            break
        }
        t.cancelPending()  // e.g. reposition while loading
        guard let latest = t.requestStep(forward ? 1 : -1) else {
            staleProblems.append("cycle \(cycle): second request nil")
            break
        }
        if !t.commit(latest) { staleProblems.append("cycle \(cycle): latest commit rejected") }
        if t.commit(stale) { staleProblems.append("cycle \(cycle): stale request committed") }
        if t.committedIndex != latest.index || t.hasPending {
            staleProblems.append("cycle \(cycle): committed=\(t.committedIndex) expected=\(latest.index)")
        }
    }
    check(staleProblems.isEmpty, "10 cycles with a late stale completion never commit the stale dish",
          staleProblems.joined(separator: "; "))
}
