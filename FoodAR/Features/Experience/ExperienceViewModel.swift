import ARKit
import AVFoundation
import MultipeerConnectivity
import Observation
import RealityKit
import SwiftUI
import UIKit

/// A dish whose 3D model failed to load, with enough context to retry or skip it.
struct DishLoadIssue: Equatable {
    let dishName: String
    let index: Int
    /// Direction the user was moving when it failed: +1 next, -1 previous, 0 while preparing placement.
    let direction: Int
}

/// Single source of truth for the FoodAR experience (lead-owned).
///
/// Owns selection (latest-wins via `SelectionSequencer`), mode, placement/tracking presentation and
/// errors. `ARSceneController` owns the ARView, session, anchor and model instances.
@MainActor
@Observable
final class ExperienceViewModel {
    enum LoadState: Equatable {
        case loading
        case ready
        case failed(String)
    }

    /// Photo / clip capture for sharing. Everything else waits while this is not `.idle`.
    enum CaptureState: Equatable {
        case idle
        case photo
        case recording(secondsRemaining: Int)
        case finishingClip
        case sharing
    }

    static let clipDuration = 5

    // MARK: Presentation state

    private(set) var loadState: LoadState = .loading
    private(set) var menu: RestaurantMenu?
    private(set) var sequencer = SelectionSequencer(count: 0)
    private(set) var mode: ExperienceMode = .ar
    private(set) var previewReason: MenuPreviewReason?
    private(set) var placement: PlacementState = .scanning
    private(set) var tracking: TrackingState = .unavailable
    private(set) var isPlacing = false
    private(set) var dishIssue: DishLoadIssue?
    /// The last placement attempt found no surface at the reticle.
    private(set) var missedSurface = false
    private(set) var hasSwiped = false
    private(set) var placementFeedback = 0
    private(set) var selectionFeedback = 0
    private(set) var sceneController: ARSceneController?
    var isShowingDetails = false
    private(set) var capture: CaptureState = .idle
    /// Increments on each shutter press (haptic + photo flash).
    private(set) var shutterFeedback = 0
    private(set) var photoFlash = 0
    private(set) var captureMessage: String?
    /// Names of friends at the table (multiplayer, experimental).
    private(set) var tableFriends: [String] = []

    // MARK: Non-observed plumbing

    @ObservationIgnored var reduceMotion = false
    @ObservationIgnored private var reticleGlobalCenter: CGPoint?
    @ObservationIgnored private var arViewFrame: CGRect = .zero
    @ObservationIgnored private let menuRepository: MenuRepository
    @ObservationIgnored private var modelRepository: ModelRepository?
    /// A normalized, unattached entity for the committed dish, ready for an instant first placement.
    @ObservationIgnored private var prepared: (dishID: Dish.ID, entity: Entity)?
    @ObservationIgnored private var placementPrepTask: Task<Void, Never>?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var captureService: ARCaptureService?
    @ObservationIgnored private var captureMessageTask: Task<Void, Never>?
    @ObservationIgnored private var table: TableSession?
    @ObservationIgnored private var peerSessions: [MCPeerID: UUID] = [:]
    @ObservationIgnored private var peerNames: [MCPeerID: String] = [:]

    init(menuRepository: MenuRepository = MenuRepository()) {
        self.menuRepository = menuRepository
    }

    // MARK: Derived values for the UI

    var restaurantName: String { menu?.name ?? "" }

    var committedDish: Dish? {
        guard let menu, menu.dishes.indices.contains(sequencer.committedIndex) else { return nil }
        return menu.dishes[sequencer.committedIndex]
    }

    var cardModel: DishCardModel? {
        guard let menu, let dish = committedDish else { return nil }
        return DishCardModel(
            dish: dish,
            index: sequencer.committedIndex,
            count: menu.dishes.count,
            priceText: dish.formattedPrice(currencyCode: menu.currencyCode),
            sizeText: dish.sizeLabel,
            isLoading: sequencer.hasPending,
            showsSwipeHint: !hasSwiped && menu.dishes.count > 1
        )
    }

    /// Calm, single-line guidance. nil = show nothing.
    var statusText: String? {
        guard mode == .ar, sceneController != nil else { return nil }
        if let captureMessage { return captureMessage }
        switch capture {
        case .recording: return "Move slowly around the dish"
        case .finishingClip: return "Preparing clip…"
        case .idle, .photo, .sharing: break
        }
        if tracking == .limited || tracking == .interrupted { return "Move your phone slowly" }
        if isPlacing { return "Preparing dish…" }
        switch placement {
        case .placed, .ready:
            // When ready, the "Tap to place" button carries the guidance; don't repeat it.
            return nil
        case .scanning:
            return missedSurface ? "Point your camera at the table" : "Finding your table…"
        }
    }

    var showsStatusProgress: Bool {
        if capture == .finishingClip { return true }
        if captureMessage != nil || capture != .idle { return false }
        return isPlacing || (placement == .scanning && !missedSurface)
    }

    /// Share is offered once a dish is on the table.
    var showsShare: Bool { mode == .ar && placement == .placed }
    var canShare: Bool { showsShare && capture == .idle && !sequencer.hasPending }
    var isRecordingClip: Bool {
        switch capture {
        case .recording, .finishingClip: return true
        default: return false
        }
    }
    var recordingSecondsRemaining: Int {
        if case .recording(let seconds) = capture { return seconds }
        return 0
    }

    var issueMessage: String? {
        dishIssue.map { "Couldn't load the 3D model for \($0.dishName)." }
    }

    var canSkipIssue: Bool {
        guard let dishIssue, let menu else { return false }
        let direction = dishIssue.direction == 0 ? 1 : dishIssue.direction
        return menu.dishes.indices.contains(dishIssue.index + direction)
    }

    var previewNotice: String {
        switch previewReason {
        case .cameraDenied:
            return "Camera access is off. Turn it on in Settings to see dishes on your table."
        case .arUnsupported:
            return "AR isn't available on this device."
        case .sessionFailed:
            return "AR stopped unexpectedly."
        case .userChoice, .none:
            return "AR is off."
        }
    }

    var canTryAR: Bool { ARSceneController.isSupported }
    var showsSettingsAction: Bool { previewReason == .cameraDenied }

    // MARK: Lifecycle

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        loadMenu()
        guard loadState == .ready else { return }
        await enterBestMode()
    }

    func retryMenuLoad() {
        loadMenu()
        guard loadState == .ready else { return }
        Task { await enterBestMode() }
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            captureService?.cancelRecording()
            if mode == .ar { sceneController?.pauseSession() }
        case .active:
            if mode == .ar {
                sceneController?.startSession()
            } else if previewReason == .cameraDenied,
                      AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
                startAR()
            }
        default:
            break
        }
    }

    func handleMemoryWarning() {
        guard let menu else { return }
        let index = sequencer.committedIndex
        let keep = [index - 1, index, index + 1]
            .filter { menu.dishes.indices.contains($0) }
            .map { menu.dishes[$0].id }
        modelRepository?.trimCache(keeping: Set(keep))
    }

    // MARK: Geometry from the view

    func updateReticle(globalCenter: CGPoint) {
        reticleGlobalCenter = globalCenter
        pushReticlePoint()
    }

    func updateARViewFrame(_ frame: CGRect) {
        arViewFrame = frame
        pushReticlePoint()
    }

    // MARK: User actions

    func showNext() { step(+1) }
    func showPrevious() { step(-1) }
    func showDetails() {
        guard capture == .idle else { return }
        isShowingDetails = true
    }
    func browseWithoutAR() {
        guard capture == .idle else { return }
        enterPreview(.userChoice)
    }
    func tryAR() { Task { await enterBestMode() } }

    func placeDish() {
        guard mode == .ar, placement != .placed, !isPlacing, capture == .idle,
              let controller = sceneController, let dish = committedDish else { return }
        if let prepared, prepared.dishID == dish.id {
            commitPlacement(prepared.entity, for: dish)
            return
        }
        isPlacing = true
        dishIssue = nil
        placementPrepTask?.cancel()
        let index = sequencer.committedIndex
        Task { [weak self] in
            do {
                let entity = try await controller.prepareDish(dish)
                guard let self else { return }
                self.isPlacing = false
                guard self.mode == .ar, self.placement != .placed,
                      self.committedDish?.id == dish.id else { return }
                self.commitPlacement(entity, for: dish)
            } catch {
                guard let self else { return }
                self.isPlacing = false
                guard self.mode == .ar, self.committedDish?.id == dish.id else { return }
                self.dishIssue = DishLoadIssue(dishName: dish.name, index: index, direction: 0)
            }
        }
    }

    func reposition() {
        guard mode == .ar, capture == .idle else { return }
        sequencer.cancelPending()
        dishIssue = nil
        missedSurface = false
        sceneController?.clearPlacement()
        placement = .scanning
        pushReticlePoint()
        prepareForPlacement()
    }

    func retryIssue() {
        guard let issue = dishIssue, let menu else { return }
        dishIssue = nil
        if issue.index == sequencer.committedIndex {
            prepared = nil
            prepareForPlacement()
        } else if let request = sequencer.request(index: issue.index) {
            select(request, in: menu)
        }
    }

    func skipIssue() {
        guard let issue = dishIssue, let menu else { return }
        dishIssue = nil
        let direction = issue.direction == 0 ? 1 : issue.direction
        guard let request = sequencer.request(index: issue.index + direction) else { return }
        select(request, in: menu)
    }

    // MARK: Share (photo / 5-second clip → system share sheet)

    func sharePhoto() {
        guard canShare, let controller = sceneController, let dish = committedDish else { return }
        let service = captureService(for: controller)
        capture = .photo
        shutterFeedback += 1
        photoFlash += 1
        Task { [weak self] in
            do {
                let image = try await service.capturePhoto()
                guard let self, self.capture == .photo else { return }
                self.presentShare(.photo(image), for: dish, icon: image)
            } catch {
                self?.finishCapture(message: "Couldn't take a photo. Try again.")
            }
        }
    }

    func shareClip() {
        guard canShare, let controller = sceneController, let dish = committedDish else { return }
        let service = captureService(for: controller)
        let duration = Self.clipDuration
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("FoodAR-\(dish.id).mp4")
        capture = .recording(secondsRemaining: duration)
        shutterFeedback += 1
        UIAccessibility.post(notification: .announcement, argument: "Recording a \(duration)-second clip")

        let countdown = Task { [weak self] in
            for remaining in stride(from: duration - 1, through: 0, by: -1) {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self, case .recording = self.capture else { return }
                self.capture = remaining > 0 ? .recording(secondsRemaining: remaining) : .finishingClip
            }
        }
        Task { [weak self] in
            do {
                let file = try await service.recordClip(duration: TimeInterval(duration), to: url)
                countdown.cancel()
                guard let self, self.isRecordingClip else { return }
                self.shutterFeedback += 1
                self.presentShare(.clip(file), for: dish, icon: Self.thumbnail(for: dish))
            } catch ARCaptureError.cancelled {
                countdown.cancel()
                self?.finishCapture(message: nil)
            } catch {
                print("FoodAR clip: recording failed: \(error)")
                countdown.cancel()
                self?.finishCapture(message: "Couldn't record a clip. Try again.")
            }
        }
    }

    /// Shares the restaurant's App Clip link (the same URL as the table QR code).
    func shareRestaurantLink() {
        guard capture == .idle, let menu,
              let url = InvocationRouter.invocationURL(for: menu.id) else { return }
        capture = .sharing
        let icon = committedDish.flatMap { Self.thumbnail(for: $0) }
        SharePresenter.present(.link(url), title: "\(menu.name) · See our food in 3D", icon: icon) { [weak self] in
            self?.finishCapture(message: nil)
        }
    }

    private func captureService(for controller: ARSceneController) -> ARCaptureService {
        if let captureService { return captureService }
        let service = ARCaptureService(arView: controller.arView)
        captureService = service
        return service
    }

    private func presentShare(_ payload: SharePayload, for dish: Dish, icon: UIImage?) {
        capture = .sharing
        let title = menu.map { "\(dish.name) · \($0.name)" } ?? dish.name
        SharePresenter.present(payload, title: title, icon: icon) { [weak self] in
            self?.finishCapture(message: nil)
        }
    }

    private func finishCapture(message: String?) {
        capture = .idle
        captureMessageTask?.cancel()
        captureMessage = message
        guard message != nil else { return }
        captureMessageTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.captureMessage = nil
        }
    }

    private static func thumbnail(for dish: Dish) -> UIImage? {
        dish.thumbnailAsset.flatMap { UIImage(named: $0) }
    }

    // MARK: Shared table (multiplayer, experimental)

    private func setUpTable(for controller: ARSceneController) {
        let table = TableSession()
        controller.collaborationEnabled = true
        controller.onCollaborationData = { [weak table] data in
            guard let body = try? NSKeyedArchiver.archivedData(withRootObject: data, requiringSecureCoding: true) else { return }
            table?.send(collaborationData: body, reliable: data.priority == .critical)
        }
        table.onCollaborationData = { [weak controller] body in
            guard let data = try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARSession.CollaborationData.self,
                                                                     from: body) else { return }
            controller?.receiveCollaborationData(data)
        }
        table.onPresence = { [weak self] presence, peer in
            self?.handlePresence(presence, from: peer)
        }
        table.onPeersChanged = { [weak self] peers in
            self?.peersChanged(peers)
        }
        self.table = table
        table.start()
    }

    private func handlePresence(_ presence: TablePresence, from peer: MCPeerID) {
        peerSessions[peer] = presence.sessionID
        peerNames[peer] = presence.name
        let dish = presence.dishID.flatMap { id in menu?.dishes.first { $0.id == id } }
        sceneController?.remoteDiners.update(sessionID: presence.sessionID, name: presence.name, dish: dish)
        refreshFriends()
    }

    private func peersChanged(_ peers: [MCPeerID]) {
        for (peer, sessionID) in peerSessions where !peers.contains(peer) {
            sceneController?.remoteDiners.remove(sessionID: sessionID)
            peerSessions[peer] = nil
            peerNames[peer] = nil
        }
        refreshFriends()
        broadcastPresence() // newcomers learn what this phone is showing
    }

    private func refreshFriends() {
        tableFriends = (table?.connectedPeers ?? []).map { peerNames[$0] ?? $0.displayName }
    }

    private func broadcastPresence() {
        guard let table, let controller = sceneController else { return }
        let dishID = (mode == .ar && placement == .placed) ? committedDish?.id : nil
        table.send(presence: TablePresence(sessionID: controller.sessionIdentifier,
                                           name: table.displayName, dishID: dishID))
    }

    // MARK: Mode routing

    private func loadMenu() {
        do {
            let menu = try menuRepository.loadDemoMenu()
            guard !menu.dishes.isEmpty else {
                loadState = .failed("This menu has no dishes yet.")
                return
            }
            self.menu = menu
            sequencer = SelectionSequencer(count: menu.dishes.count)
            loadState = .ready
        } catch {
            loadState = .failed("The menu couldn't be loaded.")
        }
    }

    private func enterBestMode() async {
        guard ARSceneController.isSupported else {
            enterPreview(.arUnsupported)
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startAR()
        case .notDetermined:
            if await AVCaptureDevice.requestAccess(for: .video) {
                startAR()
            } else {
                enterPreview(.cameraDenied)
            }
        default:
            enterPreview(.cameraDenied)
        }
    }

    private func startAR() {
        guard let menu else { return }
        if sceneController == nil {
            let repository = menuRepository
            let models = ModelRepository(modelURL: { dish in repository.modelURL(for: dish) })
            let controller = ARSceneController(modelRepository: models)
            controller.onEvent = { [weak self] event in
                self?.handle(event)
            }
            modelRepository = models
            sceneController = controller
            setUpTable(for: controller)
        }
        previewReason = nil
        dishIssue = nil
        missedSurface = false
        placement = .scanning
        mode = .ar
        sceneController?.startSession()
        pushReticlePoint()
        modelRepository?.preload(dishesByDistance(from: sequencer.committedIndex, in: menu))
        prepareForPlacement()
    }

    private func enterPreview(_ reason: MenuPreviewReason) {
        captureService?.cancelRecording()
        sequencer.cancelPending()
        placementPrepTask?.cancel()
        prepared = nil
        isPlacing = false
        dishIssue = nil
        missedSurface = false
        sceneController?.reticlePoint = nil
        sceneController?.clearPlacement()
        sceneController?.pauseSession()
        placement = .scanning
        previewReason = reason
        mode = .menuPreview
    }

    private func handle(_ event: ARSceneEvent) {
        switch event {
        case .placementChanged(let state):
            let wasPlaced = placement == .placed
            placement = state
            if state == .ready { missedSurface = false }
            pushReticlePoint()
            if wasPlaced != (state == .placed) { broadcastPresence() }
        case .trackingChanged(let state):
            tracking = state
        case .placementLost:
            captureService?.cancelRecording()
            sequencer.cancelPending()
            placement = .scanning
            pushReticlePoint()
            prepareForPlacement()
        case .sessionFailed:
            enterPreview(.sessionFailed)
        }
    }

    // MARK: Selection transaction (latest wins; model + metadata commit together)

    private func step(_ delta: Int) {
        guard capture == .idle, let menu, let request = sequencer.requestStep(delta) else { return }
        hasSwiped = true
        dishIssue = nil
        missedSurface = false
        select(request, in: menu, direction: delta)
    }

    private func select(_ request: SelectionRequest, in menu: RestaurantMenu, direction: Int = 0) {
        let dish = menu.dishes[request.index]
        if request.index == sequencer.committedIndex {
            sequencer.commit(request)
            return
        }
        // Nothing on the table: there is no model to keep in sync, so the metadata commits at once.
        guard mode == .ar, placement == .placed, let controller = sceneController else {
            sequencer.commit(request)
            didCommitSelection(of: dish, in: menu)
            prepared = nil
            prepareForPlacement()
            return
        }
        // Dish on the table: keep the old model + metadata until the new model is ready.
        Task { [weak self] in
            do {
                let entity = try await controller.prepareDish(dish)
                guard let self, self.sequencer.isLatest(request) else { return }
                guard self.mode == .ar, self.placement == .placed else {
                    self.sequencer.cancelPending()
                    return
                }
                // No suspension between swapping the model and committing its metadata.
                try controller.replaceDish(with: entity, animated: !self.reduceMotion)
                self.sequencer.commit(request)
                self.didCommitSelection(of: dish, in: menu)
            } catch {
                guard let self, self.sequencer.isLatest(request) else { return }
                self.sequencer.cancelPending()
                self.dishIssue = DishLoadIssue(dishName: dish.name, index: request.index, direction: direction)
            }
        }
    }

    private func didCommitSelection(of dish: Dish, in menu: RestaurantMenu) {
        selectionFeedback += 1
        broadcastPresence()
        let price = dish.formattedPrice(currencyCode: menu.currencyCode)
        UIAccessibility.post(notification: .announcement, argument: "\(dish.name), \(price)")
    }

    // MARK: Placement

    private func prepareForPlacement() {
        guard mode == .ar, placement != .placed,
              let controller = sceneController, let dish = committedDish else { return }
        if prepared?.dishID == dish.id { return }
        prepared = nil
        placementPrepTask?.cancel()
        let index = sequencer.committedIndex
        placementPrepTask = Task { [weak self] in
            do {
                let entity = try await controller.prepareDish(dish)
                guard let self, !Task.isCancelled,
                      self.committedDish?.id == dish.id, self.placement != .placed else { return }
                self.prepared = (dish.id, entity)
            } catch {
                guard let self, !Task.isCancelled,
                      self.mode == .ar, self.committedDish?.id == dish.id else { return }
                self.dishIssue = DishLoadIssue(dishName: dish.name, index: index, direction: 0)
            }
        }
    }

    private func commitPlacement(_ entity: Entity, for dish: Dish) {
        guard let controller = sceneController, let point = reticleARPoint else {
            prepared = (dish.id, entity)
            missedSurface = true
            return
        }
        do {
            try controller.place(entity, at: point)
            prepared = nil
            missedSurface = false
            placement = .placed
            placementFeedback += 1
            pushReticlePoint()
            UIAccessibility.post(notification: .announcement, argument: "\(dish.name) placed on the table")
        } catch ARSceneError.noSurfaceFound {
            prepared = (dish.id, entity)
            missedSurface = true
        } catch {
            prepared = nil
            dishIssue = DishLoadIssue(dishName: dish.name, index: sequencer.committedIndex, direction: 0)
        }
    }

    /// The reticle centre converted from window coordinates into ARView coordinates.
    private var reticleARPoint: CGPoint? {
        guard let center = reticleGlobalCenter else { return nil }
        return CGPoint(x: center.x - arViewFrame.minX, y: center.y - arViewFrame.minY)
    }

    private func pushReticlePoint() {
        sceneController?.reticlePoint = (mode == .ar && placement != .placed) ? reticleARPoint : nil
    }

    private func dishesByDistance(from index: Int, in menu: RestaurantMenu) -> [Dish] {
        menu.dishes.indices
            .sorted { abs($0 - index) < abs($1 - index) }
            .map { menu.dishes[$0] }
    }
}
