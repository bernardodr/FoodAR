import Foundation

// FROZEN shared contract — lead-owned. See DEVELOPMENT_STATUS.md ("Frozen contract").
// Workers: request changes from the lead; do not redefine or duplicate these types.
// This file must stay Foundation-only so it compiles on macOS for logic checks.

enum ExperienceMode: Equatable, Sendable {
    case ar
    case menuPreview
}

/// Why the experience is showing the non-AR menu preview.
enum MenuPreviewReason: Equatable, Sendable {
    case userChoice
    case cameraDenied
    case arUnsupported
    case sessionFailed
}

enum PlacementState: Equatable, Sendable {
    /// The reticle does not currently hit a valid horizontal surface.
    case scanning
    /// The reticle currently hits a valid horizontal surface; placement is possible.
    case ready
    /// A dish is anchored in the world.
    case placed
}

enum TrackingState: Equatable, Sendable {
    case normal
    case limited
    case interrupted
    case unavailable
}

/// Events from `ARSceneController` to the lead-owned view model. Always delivered on the main actor.
enum ARSceneEvent: Equatable, Sendable {
    case placementChanged(PlacementState)
    case trackingChanged(TrackingState)
    /// The world anchor is no longer reliable and has been removed; the controller is scanning again.
    case placementLost
    case sessionFailed(message: String)
}

enum ARSceneError: Error, Equatable {
    case noSurfaceFound
    case notPlaced
    case modelFileMissing(String)
    case modelLoadFailed(String)
    case invalidModelBounds(String)
}
