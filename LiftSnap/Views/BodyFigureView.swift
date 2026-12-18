import SceneKit
import SwiftUI
import UIKit

/// A slowly rotating, see-through body. Muscle groups glow teal by how much they were
/// trained (0…1). Drag sideways to spin it yourself.
struct BodyFigureView: UIViewRepresentable {
    /// 0 = untrained, 1 = weekly target reached.
    var intensity: [MuscleGroup: Double]
    var rotating = true

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = false
        view.rendersContinuously = false

        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        let body = BodyModel.build()
        scene.rootNode.addChildNode(body.root)

        let camera = SCNCamera()
        camera.fieldOfView = 30
        camera.zNear = 0.1
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, -0.02, 3.9)
        scene.rootNode.addChildNode(cameraNode)

        view.scene = scene
        view.pointOfView = cameraNode
        view.isPlaying = true

        let coordinator = context.coordinator
        coordinator.root = body.root
        coordinator.muscles = body.muscles
        view.addGestureRecognizer(UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.pan(_:))))
        coordinator.apply(intensity)
        coordinator.setRotating(rotating)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.apply(intensity)
        context.coordinator.setRotating(rotating)
    }

    final class Coordinator: NSObject {
        var root: SCNNode?
        var muscles: [MuscleGroup: [SCNNode]] = [:]
        private var isRotating = false
        private static let spinKey = "spin"

        func apply(_ intensity: [MuscleGroup: Double]) {
            for (group, nodes) in muscles {
                let level = min(1, max(0, intensity[group] ?? 0))
                for node in nodes {
                    node.geometry?.firstMaterial = BodyModel.muscleMaterial(level: level)
                }
            }
        }

        func setRotating(_ on: Bool) {
            guard let root, on != isRotating else { return }
            isRotating = on
            if on {
                root.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 16)), forKey: Self.spinKey)
            } else {
                root.removeAction(forKey: Self.spinKey)
            }
        }

        @objc func pan(_ gesture: UIPanGestureRecognizer) {
            guard let root else { return }
            switch gesture.state {
            case .began:
                root.removeAction(forKey: Self.spinKey)
            case .changed:
                let dx = Float(gesture.translation(in: gesture.view).x)
                root.eulerAngles.y += dx * 0.012
                gesture.setTranslation(.zero, in: gesture.view)
            case .ended, .cancelled:
                if isRotating {
                    root.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 16)), forKey: Self.spinKey)
                }
            default:
                break
            }
        }
    }
}

/// A simple mannequin made of rounded shapes, plus a muscle layer on top.
enum BodyModel {
    struct Built {
        let root: SCNNode
        let muscles: [MuscleGroup: [SCNNode]]
    }

    // MARK: Materials

    /// Faint glassy white, additive so overlapping parts read as depth.
    static func glassMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor(white: 0.10, alpha: 1)
        material.blendMode = .add
        material.writesToDepthBuffer = false
        material.isDoubleSided = false
        return material
    }

    static func muscleMaterial(level: Double) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        if level <= 0 {
            material.diffuse.contents = UIColor(white: 0.07, alpha: 1)
        } else {
            let strength = 0.30 + 0.70 * level
            material.diffuse.contents = UIColor(red: 74 / 255 * strength, green: 211 / 255 * strength,
                                                blue: 204 / 255 * strength, alpha: 1)
        }
        material.blendMode = .add
        material.writesToDepthBuffer = false
        return material
    }

    // MARK: Build

    static func build() -> Built {
        let root = SCNNode()
        let skin = SCNNode()
        root.addChildNode(skin)
        var muscles: [MuscleGroup: [SCNNode]] = [:]

        func add(_ geometry: SCNGeometry, _ position: SCNVector3, to parent: SCNNode,
                 scale: SCNVector3 = SCNVector3(1, 1, 1), rotZ: Float = 0, material: SCNMaterial) -> SCNNode {
            geometry.firstMaterial = material
            let node = SCNNode(geometry: geometry)
            node.position = position
            node.scale = scale
            node.eulerAngles.z = rotZ
            parent.addChildNode(node)
            return node
        }

        func bodyPart(_ geometry: SCNGeometry, _ position: SCNVector3, scale: SCNVector3 = SCNVector3(1, 1, 1), rotZ: Float = 0) {
            _ = add(geometry, position, to: skin, scale: scale, rotZ: rotZ, material: glassMaterial())
        }

        func muscle(_ group: MuscleGroup, _ geometry: SCNGeometry, _ position: SCNVector3,
                    scale: SCNVector3 = SCNVector3(1, 1, 1), rotZ: Float = 0) {
            let node = add(geometry, position, to: root, scale: scale, rotZ: rotZ, material: muscleMaterial(level: 0))
            node.renderingOrder = 10
            muscles[group, default: []].append(node)
        }

        func capsule(_ r: CGFloat, _ h: CGFloat) -> SCNCapsule { SCNCapsule(capRadius: r, height: h) }
        func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ c: CGFloat) -> SCNBox {
            SCNBox(width: w, height: h, length: l, chamferRadius: c)
        }

        // Skin
        bodyPart(SCNSphere(radius: 0.105), SCNVector3(0, 0.73, 0), scale: SCNVector3(0.92, 1.08, 1))
        bodyPart(capsule(0.045, 0.14), SCNVector3(0, 0.61, 0))
        bodyPart(box(0.38, 0.52, 0.2, 0.09), SCNVector3(0, 0.34, 0))
        bodyPart(box(0.33, 0.17, 0.2, 0.07), SCNVector3(0, 0.03, 0))
        for side: Float in [-1, 1] {
            bodyPart(capsule(0.055, 0.33), SCNVector3(side * 0.255, 0.37, 0), rotZ: side * 0.08)
            bodyPart(capsule(0.045, 0.3), SCNVector3(side * 0.28, 0.07, 0.02), rotZ: side * 0.05)
            bodyPart(SCNSphere(radius: 0.045), SCNVector3(side * 0.29, -0.12, 0.03))
            bodyPart(capsule(0.08, 0.46), SCNVector3(side * 0.1, -0.22, 0))
            bodyPart(capsule(0.058, 0.44), SCNVector3(side * 0.1, -0.64, 0))
            bodyPart(box(0.09, 0.05, 0.2, 0.02), SCNVector3(side * 0.1, -0.88, 0.04))
        }

        // Muscles
        muscle(.core, box(0.17, 0.24, 0.03, 0.015), SCNVector3(0, 0.2, 0.097))
        muscle(.back, box(0.32, 0.4, 0.03, 0.015), SCNVector3(0, 0.36, -0.097))
        for side: Float in [-1, 1] {
            muscle(.chest, SCNSphere(radius: 0.1), SCNVector3(side * 0.085, 0.47, 0.085), scale: SCNVector3(1, 0.62, 0.38))
            muscle(.shoulders, SCNSphere(radius: 0.075), SCNVector3(side * 0.225, 0.53, 0))
            muscle(.biceps, capsule(0.042, 0.2), SCNVector3(side * 0.258, 0.38, 0.035), rotZ: side * 0.08)
            muscle(.triceps, capsule(0.042, 0.22), SCNVector3(side * 0.258, 0.38, -0.035), rotZ: side * 0.08)
            muscle(.glutes, SCNSphere(radius: 0.085), SCNVector3(side * 0.08, 0.0, -0.085), scale: SCNVector3(1, 0.9, 0.55))
            muscle(.legs, capsule(0.062, 0.34), SCNVector3(side * 0.1, -0.2, 0.04))
            muscle(.legs, capsule(0.055, 0.32), SCNVector3(side * 0.1, -0.22, -0.04))
            muscle(.legs, capsule(0.045, 0.24), SCNVector3(side * 0.1, -0.6, -0.035))
        }
        return Built(root: root, muscles: muscles)
    }
}
