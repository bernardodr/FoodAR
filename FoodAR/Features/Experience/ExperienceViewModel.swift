import AVFoundation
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
        isPlacing || (placement == .scanning && !missedSurface)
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
    func showDetails() { isShowingDetails = true }
    func browseWithoutAR() { enterPreview(.userChoice) }
    func tryAR() { Task { await enterBestMode() } }

    func placeDish() {
        guard mode == .ar, placement != .placed, !isPlacing,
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
        guard mode == .ar else { return }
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
            placement = state
            if state == .ready { missedSurface = false }
            pushReticlePoint()
        case .trackingChanged(let state):
            tracking = state
        case .placementLost:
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
        guard let menu, let request = sequencer.requestStep(delta) else { return }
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
