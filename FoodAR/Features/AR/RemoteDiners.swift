import ARKit
import RealityKit
import UIKit

/// Renders the other diners' dishes (multiplayer branch, experimental).
///
/// Each phone shares an `ARAnchor` named `foodar-dish` where its own dish sits. ARKit's collaborative
/// session delivers those anchors to the other phones once their maps merge, already in the local
/// coordinate space. Presence messages say which dish each anchor shows and whose it is.
@MainActor
final class RemoteDiners {
    nonisolated static let sharedAnchorName = "foodar-dish"

    private struct Diner {
        var name: String = ""
        var dish: Dish?
        var anchor: ARAnchor?
        var anchorEntity: AnchorEntity?
        var shownDishID: String?
        var loadToken = 0
    }

    private weak var arView: ARView?
    private let modelRepository: ModelRepository
    private var diners: [UUID: Diner] = [:]

    init(arView: ARView, modelRepository: ModelRepository) {
        self.arView = arView
        self.modelRepository = modelRepository
    }

    func update(sessionID: UUID, name: String, dish: Dish?) {
        var diner = diners[sessionID] ?? Diner()
        diner.name = name
        diner.dish = dish
        diners[sessionID] = diner
        render(sessionID)
    }

    func anchorAdded(_ anchor: ARAnchor) {
        guard let id = anchor.sessionIdentifier else { return }
        var diner = diners[id] ?? Diner()
        if let old = diner.anchorEntity { arView?.scene.removeAnchor(old) }
        diner.anchor = anchor
        diner.anchorEntity = nil
        diner.shownDishID = nil
        diners[id] = diner
        render(id)
    }

    func anchorRemoved(_ anchor: ARAnchor) {
        guard let id = anchor.sessionIdentifier, var diner = diners[id],
              diner.anchor?.identifier == anchor.identifier else { return }
        if let entity = diner.anchorEntity { arView?.scene.removeAnchor(entity) }
        diner.anchor = nil
        diner.anchorEntity = nil
        diner.shownDishID = nil
        diners[id] = diner
    }

    func remove(sessionID: UUID) {
        if let entity = diners[sessionID]?.anchorEntity { arView?.scene.removeAnchor(entity) }
        diners[sessionID] = nil
    }

    func removeAll() {
        for id in Array(diners.keys) { remove(sessionID: id) }
    }

    private func render(_ id: UUID) {
        guard var diner = diners[id], let anchor = diner.anchor, let arView else { return }
        guard let dish = diner.dish else {
            diner.anchorEntity?.children.removeAll()
            diner.shownDishID = nil
            diners[id] = diner
            return
        }
        let anchorEntity: AnchorEntity
        if let existing = diner.anchorEntity {
            anchorEntity = existing
        } else {
            anchorEntity = AnchorEntity(anchor: anchor)
            arView.scene.addAnchor(anchorEntity)
            diner.anchorEntity = anchorEntity
        }
        guard diner.shownDishID != dish.id else {
            diners[id] = diner
            return
        }
        diner.loadToken += 1
        let token = diner.loadToken
        let name = diner.name
        diners[id] = diner

        Task { [weak self] in
            guard let self, let entity = try? await self.modelRepository.normalizedEntity(for: dish) else { return }
            guard var current = self.diners[id], current.loadToken == token,
                  let target = current.anchorEntity else { return }
            target.children.removeAll()
            target.addChild(entity)
            let height = entity.visualBounds(relativeTo: target).max.y
            let tag = Self.makeNameTag("\(name) · \(dish.name)")
            tag.position = [0, max(height, 0.02) + 0.05, 0]
            target.addChild(tag)
            current.shownDishID = dish.id
            self.diners[id] = current
        }
    }

    /// Small billboarded label: white text on a dark translucent pill, always facing the camera.
    private static func makeNameTag(_ text: String) -> Entity {
        let mesh = MeshResource.generateText(
            text,
            extrusionDepth: 0.0005,
            font: .systemFont(ofSize: 0.016, weight: .semibold),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byTruncatingTail
        )
        let label = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
        let bounds = label.visualBounds(relativeTo: nil)
        label.position = [-bounds.center.x, -bounds.center.y, 0.001]

        let width = bounds.extents.x + 0.024
        let height = bounds.extents.y + 0.014
        var backing = UnlitMaterial(color: .black)
        backing.blending = .transparent(opacity: 0.55)
        let pill = ModelEntity(mesh: .generatePlane(width: width, height: height, cornerRadius: height / 2),
                               materials: [backing])

        let tag = Entity()
        tag.name = "nameTag"
        tag.addChild(pill)
        tag.addChild(label)
        tag.components.set(BillboardComponent())
        return tag
    }
}
