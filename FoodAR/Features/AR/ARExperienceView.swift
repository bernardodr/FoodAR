import RealityKit
import SwiftUI
import UIKit

/// Bridges the controller's single, long-lived ARView into SwiftUI.
/// Never creates an ARView: SwiftUI updates must not recreate the view or restart the session.
struct ARViewContainer: UIViewRepresentable {
    let controller: ARSceneController

    func makeUIView(context: Context) -> ARView {
        controller.arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
}
