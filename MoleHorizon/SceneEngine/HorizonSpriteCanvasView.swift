import SpriteKit
import SwiftUI

/// Hosts the 60fps SpriteKit `HorizonWorldScene` inside SwiftUI and forwards resize/reduce-motion updates.
public struct HorizonSpriteCanvasView: NSViewRepresentable {
    let cameraController: HorizonCameraController
    let reduceMotion: Bool

    public init(cameraController: HorizonCameraController, reduceMotion: Bool) {
        self.cameraController = cameraController
        self.reduceMotion = reduceMotion
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    public func makeNSView(context: Context) -> SKView {
        let skView = SKView()
        skView.preferredFramesPerSecond = 60
        skView.ignoresSiblingOrder = true
        skView.allowsTransparency = false

        let scene = HorizonWorldScene(size: CGSize(width: 1120, height: 760))
        scene.scaleMode = .resizeFill
        scene.setReduceMotion(reduceMotion)
        skView.presentScene(scene)

        context.coordinator.scene = scene
        cameraController.scene = scene
        #if DEBUG
        cameraController.debugSKView = skView
        #endif
        return skView
    }

    public func updateNSView(_ skView: SKView, context: Context) {
        let scene = context.coordinator.scene
        if cameraController.scene !== scene {
            cameraController.scene = scene
        }
        #if DEBUG
        if cameraController.debugSKView !== skView {
            cameraController.debugSKView = skView
        }
        #endif
        scene?.setReduceMotion(reduceMotion)
        let boundsSize = skView.bounds.size
        if boundsSize.width > 10, boundsSize.height > 10 {
            scene?.updateViewportSize(boundsSize)
        }
    }

    @MainActor
    public final class Coordinator {
        var scene: HorizonWorldScene?
    }
}
