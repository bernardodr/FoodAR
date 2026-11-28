import Foundation
import RealityKit

/// Loads bundled USDZ dish models, normalizes them per TrueScale and hands out fresh clones.
///
/// Each dish is loaded once into a small bounded cache of normalized TEMPLATES. Templates are never
/// attached to a scene; every `normalizedEntity(for:)` call returns a new `clone(recursive: true)`.
///
/// Normalized hierarchy (all created here):
///
///     dishRoot    identity, unit scale. This is what callers attach under the AR content root.
///      normalizer  uniform TrueScale factor + grounding translation
///       orienter    yaw correction from `dish.yawDegrees`
///        model       the USDZ hierarchy exactly as authored (not flattened)
///
/// After normalization the model's visual bounds, in `dishRoot` space, are centred on x = 0, z = 0,
/// rest on y = 0 and have a largest horizontal footprint of `dish.targetWidthMeters`.
@MainActor
final class ModelRepository {
    private let modelURL: (Dish) -> URL?
    /// Normalized templates by dish ID. Never attached to a scene.
    private var templates: [Dish.ID: Entity] = [:]
    /// Least recently used first.
    private var usageOrder: [Dish.ID] = []
    /// Loads in flight, shared between `preload` and `normalizedEntity` so a model is read once.
    private var inFlight: [Dish.ID: Task<Entity, Error>] = [:]
    private var preloadTask: Task<Void, Never>?

    /// Small bound: the demo menu has 2–3 dishes; large photogrammetry textures are memory heavy.
    private let maxTemplates = 4

    init(modelURL: @escaping (Dish) -> URL?) {
        self.modelURL = modelURL
    }

    /// Loads (cached template) + normalizes per TrueScale; returns a FRESH clone, not attached to any scene.
    /// Throws `ARSceneError.modelFileMissing`, `.modelLoadFailed` or `.invalidModelBounds`.
    func normalizedEntity(for dish: Dish) async throws -> Entity {
        let template = try await template(for: dish)
        return template.clone(recursive: true)
    }

    /// Best-effort sequential warm-up, in the given order (pass the first dish first, then neighbours).
    /// Failures are ignored here; they surface again when the dish is actually requested.
    func preload(_ dishes: [Dish]) {
        preloadTask?.cancel()
        let queue = Array(dishes.prefix(maxTemplates))
        guard !queue.isEmpty else { return }
        preloadTask = Task { [weak self] in
            for dish in queue {
                guard !Task.isCancelled, let self else { return }
                _ = try? await self.template(for: dish)
            }
        }
    }

    /// Drops cached templates whose dish ID is not in `ids` (memory warnings). In-flight loads finish.
    func trimCache(keeping ids: Set<Dish.ID>) {
        templates = templates.filter { ids.contains($0.key) }
        usageOrder.removeAll { !ids.contains($0) }
    }

    // MARK: - Template cache

    private func template(for dish: Dish) async throws -> Entity {
        if let cached = templates[dish.id] {
            touch(dish.id)
            return cached
        }
        if let pending = inFlight[dish.id] {
            return try await pending.value
        }
        guard let url = modelURL(dish), FileManager.default.fileExists(atPath: url.path) else {
            throw ARSceneError.modelFileMissing(dish.modelFile)
        }
        let task = Task { () throws -> Entity in
            try await Self.loadNormalizedTemplate(for: dish, from: url)
        }
        inFlight[dish.id] = task
        do {
            let template = try await task.value
            inFlight[dish.id] = nil
            store(template, for: dish.id)
            return template
        } catch {
            inFlight[dish.id] = nil
            throw error
        }
    }

    private func store(_ template: Entity, for id: Dish.ID) {
        templates[id] = template
        touch(id)
        while usageOrder.count > maxTemplates, let oldest = usageOrder.first {
            usageOrder.removeFirst()
            templates[oldest] = nil
        }
    }

    private func touch(_ id: Dish.ID) {
        usageOrder.removeAll { $0 == id }
        usageOrder.append(id)
    }

    // MARK: - Loading and TrueScale normalization

    private static func loadNormalizedTemplate(for dish: Dish, from url: URL) async throws -> Entity {
        let model: Entity
        do {
            model = try await Entity(contentsOf: url, withName: nil)
        } catch {
            throw ARSceneError.modelLoadFailed(dish.modelFile)
        }
        return try normalize(model, for: dish)
    }

    /// Wraps `model` in dishRoot → normalizer → orienter and applies TrueScale. See type docs.
    static func normalize(_ model: Entity, for dish: Dish) throws -> Entity {
        let dishRoot = Entity()
        dishRoot.name = "dish:\(dish.id)"
        let normalizer = Entity()
        normalizer.name = "normalizer"
        let orienter = Entity()
        orienter.name = "orienter"

        dishRoot.addChild(normalizer)
        normalizer.addChild(orienter)
        orienter.addChild(model)

        // 1. Orientation correction, inside the neutral (still identity) normalizer.
        let yawDegrees = dish.yawDegrees.isFinite ? dish.yawDegrees : 0
        orienter.orientation = simd_quatf(angle: Float(yawDegrees * .pi / 180), axis: SIMD3<Float>(0, 1, 0))

        // 2. Measure AFTER orientation, BEFORE scaling, in the normalizer's (unscaled) space.
        let unscaled = orienter.visualBounds(recursive: true, relativeTo: normalizer, excludeInactive: false)
        guard TrueScale.isValidBounds(min: unscaled.min, max: unscaled.max),
              let factor = TrueScale.uniformScaleFactor(
                  extentX: unscaled.max.x - unscaled.min.x,
                  extentZ: unscaled.max.z - unscaled.min.z,
                  targetWidthMeters: dish.targetWidthMeters
              )
        else {
            throw ARSceneError.invalidModelBounds(dish.modelFile)
        }

        // 3. Uniform scale only (never per-axis).
        normalizer.scale = SIMD3<Float>(repeating: factor)

        // 4. Re-measure after scaling in dishRoot space (the normalizer's parent, so its scale applies),
        //    then centre x/z and put the bottom of the geometry on y = 0.
        let scaled = normalizer.visualBounds(recursive: true, relativeTo: dishRoot, excludeInactive: false)
        guard TrueScale.isValidBounds(min: scaled.min, max: scaled.max) else {
            throw ARSceneError.invalidModelBounds(dish.modelFile)
        }
        normalizer.position = TrueScale.groundingOffset(boundsMin: scaled.min, boundsMax: scaled.max)

        enableGroundingShadows(in: model)
        return dishRoot
    }

    /// Subtle, physically plausible contact shadow under the dish (RealityKit 4 / iOS 18).
    private static func enableGroundingShadows(in entity: Entity) {
        if entity.components.has(ModelComponent.self) {
            entity.components.set(GroundingShadowComponent(castsShadow: true))
        }
        for child in entity.children {
            enableGroundingShadows(in: child)
        }
    }
}
