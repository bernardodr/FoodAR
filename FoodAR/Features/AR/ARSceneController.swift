import ARKit
import Combine
import Foundation
import RealityKit
import UIKit

/// Owns the single ARView + world-tracking session, the one persistent world anchor and the dish
/// instance on the table. All scene mutation and every `onEvent` delivery happens on the main actor.
///
/// Scene graph while placed:
///
///     AnchorEntity(world: hit position, yaw facing the camera at placement time)
///      contentRoot   persistent, unit scale, identity; reused across placements
///       dish         exactly one normalized entity from ModelRepository (replaced on swipe)
@MainActor
final class ARSceneController {
    nonisolated static var isSupported: Bool { ARWorldTrackingConfiguration.isSupported }

    /// Created exactly once. SwiftUI must reuse it (see `ARViewContainer`).
    let arView: ARView
    var onEvent: ((ARSceneEvent) -> Void)?
    /// Reticle point in ARView coordinates. Used for the rate-limited readiness raycast. nil = don't probe.
    var reticlePoint: CGPoint? {
        didSet { if reticlePoint != nil, oldValue == nil { timeSinceProbe = Tuning.probeInterval } }
    }
    private(set) var placementState: PlacementState = .scanning

    private let modelRepository: ModelRepository
    private let sessionDelegate = SessionDelegateProxy()
    private var updateSubscription: AnyCancellable?

    private let contentRoot: Entity = {
        let root = Entity()
        root.name = "contentRoot"
        return root
    }()
    private var anchor: AnchorEntity?
    private var dish: Entity?

    // Multiplayer (experimental): collaborative session + other diners' dishes.
    /// Set before `startSession()`; shares this phone's map and dish anchor with nearby peers.
    var collaborationEnabled = false
    var onCollaborationData: ((ARSession.CollaborationData) -> Void)?
    let remoteDiners: RemoteDiners
    /// Shared ARAnchor at this phone's dish position (synced to peers by the collaborative session).
    private var sharedAnchor: ARAnchor?
    var sessionIdentifier: UUID { arView.session.identifier }

    func receiveCollaborationData(_ data: ARSession.CollaborationData) {
        arView.session.update(with: data)
    }

    // Session state
    private var isRunning = false
    private var hasRunOnce = false
    private var needsReset = false
    private var isInterrupted = false
    private var cameraTracking: TrackingState = .unavailable
    private var lastEmittedTracking: TrackingState?

    // Readiness probe (rate-limited, with a little hysteresis to avoid "Tap to place" flicker)
    private var timeSinceProbe: TimeInterval = 0
    private var consecutiveMisses = 0

    // Recovery after an interruption / pause while a dish was placed
    private var needsRecovery = false
    private var recoveryElapsed: TimeInterval?

    private enum Tuning {
        /// ~10 readiness raycasts per second while scanning.
        static let probeInterval: TimeInterval = 0.1
        /// Misses in a row before `.ready` falls back to `.scanning`.
        static let missesBeforeScanning = 3
        /// Clamp per-frame time so a long pause can't fast-forward timers.
        static let maxFrameStep: TimeInterval = 0.1
        /// Tracking must be normal for this long after a resume before the dish is shown again.
        static let recoveryMinimum: TimeInterval = 1.0
        /// If tracking hasn't recovered by then, the anchor is not trusted: clear + `.placementLost`.
        static let recoveryTimeout: TimeInterval = 6.0
        /// Hits must be at least this far below the camera (rejects ceilings / eye-level surfaces).
        static let minimumDropBelowCamera: Float = 0.03
        static let maximumHitDistance: Float = 3.0
        static let fadeInDuration: TimeInterval = 0.2
    }

    init(modelRepository: ModelRepository) {
        self.modelRepository = modelRepository
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        arView = view
        remoteDiners = RemoteDiners(arView: view, modelRepository: modelRepository)
        sessionDelegate.controller = self
        arView.session.delegate = sessionDelegate
        updateSubscription = AnyCancellable(
            arView.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
                self?.sceneDidUpdate(deltaTime: event.deltaTime)
            }
        )
    }

    // MARK: - Session

    /// Runs world tracking with horizontal plane detection. Idempotent while running.
    func startSession() {
        guard Self.isSupported, !isRunning else { return }
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal]
        configuration.environmentTexturing = .automatic
        configuration.isCollaborationEnabled = collaborationEnabled
        // Deliberately no scene reconstruction, frame semantics or occlusion.

        var options: ARSession.RunOptions = []
        if !hasRunOnce || needsReset {
            if needsReset { removePlacement() }
            remoteDiners.removeAll()
            options = [.resetTracking, .removeExistingAnchors]
        }
        arView.session.run(configuration, options: options)
        isRunning = true
        hasRunOnce = true
        needsReset = false
        // A fresh run ends any interruption ARKit reported before a pause (it may never send
        // `sessionInterruptionEnded` for it). ARKit reports a new interruption if one is still active.
        isInterrupted = false
        timeSinceProbe = Tuning.probeInterval
        consecutiveMisses = 0
        if needsRecovery { beginRecovery() }
        emitTrackingIfChanged()
    }

    func pauseSession() {
        guard isRunning else { return }
        arView.session.pause()
        isRunning = false
        if placementState == .placed {
            // World tracking may not survive the pause; hide until it is trusted again.
            needsRecovery = true
            recoveryElapsed = nil
            anchor?.isEnabled = false
        } else {
            setPlacementState(.scanning)
        }
    }

    // MARK: - Dish lifecycle

    /// Loads + normalizes via ModelRepository. The returned entity is NOT attached to the scene.
    func prepareDish(_ dish: Dish) async throws -> Entity {
        try await modelRepository.normalizedEntity(for: dish)
    }

    /// Raycast at `point` (ARView coords). Creates the single world anchor + content root and attaches entity.
    /// Throws `.noSurfaceFound` (state stays scanning/ready; nothing is placed).
    func place(_ entity: Entity, at point: CGPoint) throws {
        guard isRunning, !isInterrupted, let hit = surfaceHit(at: point) else {
            throw ARSceneError.noSurfaceFound
        }
        // Never accumulate anchors: drop any previous placement first.
        removePlacement()

        let transform = placementTransform(for: hit)
        let newAnchor = AnchorEntity(world: transform)
        newAnchor.name = "dishAnchor"
        contentRoot.transform = .identity
        newAnchor.addChild(contentRoot)
        attachDish(entity, animated: false)
        arView.scene.addAnchor(newAnchor)
        anchor = newAnchor
        if collaborationEnabled {
            let shared = ARAnchor(name: RemoteDiners.sharedAnchorName, transform: transform)
            arView.session.add(anchor: shared)
            sharedAnchor = shared
        }

        consecutiveMisses = 0
        setPlacementState(.placed)
    }

    /// Replaces the dish child under the SAME anchor/content root. Throws `.notPlaced` if nothing is placed.
    func replaceDish(with entity: Entity, animated: Bool) throws {
        guard placementState == .placed, anchor != nil else { throw ARSceneError.notPlaced }
        guard entity !== dish else { return }
        attachDish(entity, animated: animated)
    }

    /// Removes the anchor; back to scanning. Does not change selection.
    func clearPlacement() {
        removePlacement()
        consecutiveMisses = 0
        timeSinceProbe = Tuning.probeInterval
        setPlacementState(.scanning)
    }

    // MARK: - Scene helpers

    private func attachDish(_ entity: Entity, animated: Bool) {
        dish?.removeFromParent()
        entity.removeFromParent()
        contentRoot.addChild(entity)
        dish = entity
        if animated { fadeIn(entity) }
    }

    /// Quick fade-in of the new dish. Fail-safe: the base opacity stays 1, so if the animation can't be
    /// built or doesn't play, the dish simply appears (direct swap).
    private func fadeIn(_ entity: Entity) {
        let animation = FromToByAnimation<Float>(
            from: 0,
            to: 1,
            duration: Tuning.fadeInDuration,
            timing: .easeOut,
            bindTarget: .opacity
        )
        guard let resource = try? AnimationResource.generate(with: animation) else { return }
        entity.components.set(OpacityComponent(opacity: 1))
        entity.playAnimation(resource)
        // Drop the component afterwards so the dish renders through the normal opaque path.
        Task { [weak entity] in
            try? await Task.sleep(nanoseconds: UInt64((Tuning.fadeInDuration + 0.15) * 1_000_000_000))
            entity?.components.remove(OpacityComponent.self)
        }
    }

    /// Removes anchor + dish without emitting anything.
    private func removePlacement() {
        dish?.removeFromParent()
        dish = nil
        contentRoot.removeFromParent()
        if let anchor {
            arView.scene.removeAnchor(anchor)
        }
        anchor = nil
        if let sharedAnchor {
            arView.session.remove(anchor: sharedAnchor)
            self.sharedAnchor = nil
        }
        needsRecovery = false
        recoveryElapsed = nil
    }

    // MARK: - Raycasting

    /// Prefers detected plane geometry; falls back to an estimated plane only while tracking is normal.
    /// Returns the hit position in world space, or nil (never a camera-relative guess).
    private func surfaceHit(at point: CGPoint) -> SIMD3<Float>? {
        guard point.x.isFinite, point.y.isFinite else { return nil }
        let camera = arView.cameraTransform.translation
        let planeHits = arView.raycast(from: point, allowing: .existingPlaneGeometry, alignment: .horizontal)
        if let hit = planeHits.lazy.compactMap({ self.plausiblePosition($0, camera: camera) }).first {
            return hit
        }
        guard cameraTracking == .normal, !isInterrupted else { return nil }
        let estimatedHits = arView.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal)
        return estimatedHits.lazy.compactMap({ self.plausiblePosition($0, camera: camera) }).first
    }

    private func plausiblePosition(_ result: ARRaycastResult, camera: SIMD3<Float>) -> SIMD3<Float>? {
        let column = result.worldTransform.columns.3
        let position = SIMD3<Float>(column.x, column.y, column.z)
        guard position.x.isFinite, position.y.isFinite, position.z.isFinite else { return nil }
        guard camera.y - position.y >= Tuning.minimumDropBelowCamera else { return nil }
        guard simd_distance(camera, position) <= Tuning.maximumHitDistance else { return nil }
        return position
    }

    /// Upright transform at the hit: translation only, plus a yaw that turns the dish's +Z toward the
    /// camera. The yaw is fixed at placement, so every swapped dish shares the same orientation.
    private func placementTransform(for position: SIMD3<Float>) -> simd_float4x4 {
        let camera = arView.cameraTransform.translation
        var toCamera = camera - position
        toCamera.y = 0
        var rotation = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))
        if simd_length(toCamera) > 0.0001 {
            let yaw = atan2(toCamera.x, toCamera.z)
            if yaw.isFinite { rotation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0)) }
        }
        return Transform(scale: .one, rotation: rotation, translation: position).matrix
    }

    // MARK: - Per-frame (rate-limited) work

    private func sceneDidUpdate(deltaTime: TimeInterval) {
        let step = deltaTime.isFinite ? min(max(deltaTime, 0), Tuning.maxFrameStep) : 0
        guard isRunning, !isInterrupted else { return }

        if let elapsed = recoveryElapsed {
            advanceRecovery(elapsed: elapsed + step)
            return
        }

        guard placementState != .placed, let point = reticlePoint else { return }
        timeSinceProbe += step
        guard timeSinceProbe >= Tuning.probeInterval else { return }
        timeSinceProbe = 0

        if surfaceHit(at: point) != nil {
            consecutiveMisses = 0
            setPlacementState(.ready)
        } else {
            consecutiveMisses += 1
            if placementState == .scanning || consecutiveMisses >= Tuning.missesBeforeScanning {
                setPlacementState(.scanning)
            }
        }
    }

    // MARK: - Interruption recovery

    private func beginRecovery() {
        guard placementState == .placed, anchor != nil else {
            needsRecovery = false
            return
        }
        anchor?.isEnabled = false
        recoveryElapsed = 0
    }

    private func advanceRecovery(elapsed: TimeInterval) {
        // Read the live frame: after a pause ARKit may not send a tracking-change callback at all.
        let live = arView.session.currentFrame.map { mapTrackingState($0.camera.trackingState) } ?? cameraTracking
        if live == .normal, elapsed >= Tuning.recoveryMinimum {
            // Relocalized: the world anchor is trustworthy again.
            anchor?.isEnabled = true
            recoveryElapsed = nil
            needsRecovery = false
        } else if elapsed >= Tuning.recoveryTimeout {
            // Never leave a dish at an arbitrary location: ask for a fresh placement instead.
            removePlacement()
            placementState = .scanning
            consecutiveMisses = 0
            timeSinceProbe = Tuning.probeInterval
            emit(.placementLost)
        } else {
            recoveryElapsed = elapsed
        }
    }

    // MARK: - Session delegate callbacks (already on the main actor)

    fileprivate func sessionTrackingChanged(_ state: TrackingState) {
        cameraTracking = state
        emitTrackingIfChanged()
    }

    fileprivate func sessionWasInterrupted() {
        isInterrupted = true
        if placementState == .placed {
            needsRecovery = true
            recoveryElapsed = nil
            anchor?.isEnabled = false
        }
        emitTrackingIfChanged()
    }

    fileprivate func sessionInterruptionEnded(currentTracking: TrackingState?) {
        isInterrupted = false
        if let currentTracking { cameraTracking = currentTracking }
        if needsRecovery { beginRecovery() }
        timeSinceProbe = Tuning.probeInterval
        emitTrackingIfChanged()
    }

    fileprivate func sessionFailed(message: String) {
        isRunning = false
        isInterrupted = false
        needsReset = true
        removePlacement()
        placementState = .scanning
        cameraTracking = .unavailable
        emitTrackingIfChanged()
        emit(.sessionFailed(message: message))
    }

    // MARK: - Events

    private func setPlacementState(_ state: PlacementState) {
        guard state != placementState else { return }
        placementState = state
        emit(.placementChanged(state))
    }

    private func emitTrackingIfChanged() {
        let effective: TrackingState = isInterrupted ? .interrupted : cameraTracking
        guard effective != lastEmittedTracking else { return }
        lastEmittedTracking = effective
        emit(.trackingChanged(effective))
    }

    private func emit(_ event: ARSceneEvent) {
        onEvent?(event)
    }
}

// MARK: - ARSessionDelegate bridge

private func mapTrackingState(_ state: ARCamera.TrackingState) -> TrackingState {
    switch state {
    case .normal: return .normal
    case .limited: return .limited
    case .notAvailable: return .unavailable
    }
}

/// Receives ARKit callbacks (main queue, since `delegateQueue` is nil) and forwards Sendable values to
/// the main-actor controller. Kept separate so the controller needs no nonisolated protocol conformance.
private final class SessionDelegateProxy: NSObject, ARSessionDelegate {
    weak var controller: ARSceneController?

    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        let state = mapTrackingState(camera.trackingState)
        deliver { $0.sessionTrackingChanged(state) }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        deliver { $0.sessionWasInterrupted() }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        let state = session.currentFrame.map { mapTrackingState($0.camera.trackingState) }
        deliver { $0.sessionInterruptionEnded(currentTracking: state) }
    }

    func sessionShouldAttemptRelocalization(_ session: ARSession) -> Bool {
        // Try to restore the previous world map so the anchored dish lands back in place;
        // the controller hides it until tracking is normal and gives up after a timeout.
        true
    }

    func session(_ session: ARSession, didOutputCollaborationData data: ARSession.CollaborationData) {
        deliver { $0.onCollaborationData?(data) }
    }

    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        let remote = remoteDishAnchors(anchors, in: session)
        guard !remote.isEmpty else { return }
        deliver { controller in remote.forEach { controller.remoteDiners.anchorAdded($0) } }
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        let remote = remoteDishAnchors(anchors, in: session)
        guard !remote.isEmpty else { return }
        deliver { controller in remote.forEach { controller.remoteDiners.anchorRemoved($0) } }
    }

    /// Dish anchors shared by other phones (not this session's own).
    private func remoteDishAnchors(_ anchors: [ARAnchor], in session: ARSession) -> [ARAnchor] {
        anchors.filter {
            $0.name == RemoteDiners.sharedAnchorName
                && $0.sessionIdentifier != nil && $0.sessionIdentifier != session.identifier
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        let message = (error as NSError).localizedDescription
        deliver { $0.sessionFailed(message: message) }
    }

    private func deliver(_ work: @escaping @MainActor (ARSceneController) -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                if let controller = self.controller { work(controller) }
            }
        } else {
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    if let controller = self?.controller { work(controller) }
                }
            }
        }
    }
}
