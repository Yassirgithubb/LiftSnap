import SceneKit
import SwiftUI
import UIKit

/// A slowly rotating, see-through anatomical body. Each muscle part glows teal by how much it
/// was trained (0…1); faint lines separate the parts. Drag sideways to spin it yourself.
struct BodyFigureView: UIViewRepresentable {
    /// 0 = untrained, 1 = weekly target reached.
    var intensity: [MuscleRegion: Double]
    var style: BodyMesh.Style = .male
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

        let root = SCNNode()
        scene.rootNode.addChildNode(root)

        let camera = SCNCamera()
        camera.fieldOfView = 30
        camera.zNear = 0.1
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, 4.4)
        scene.rootNode.addChildNode(cameraNode)

        view.scene = scene
        view.pointOfView = cameraNode
        view.isPlaying = true

        let coordinator = context.coordinator
        coordinator.root = root
        coordinator.show(style)
        view.addGestureRecognizer(UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.pan(_:))))
        coordinator.apply(intensity)
        coordinator.setRotating(rotating)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.show(style)
        context.coordinator.apply(intensity)
        context.coordinator.setRotating(rotating)
    }

    final class Coordinator: NSObject {
        var root: SCNNode?
        private var bodyNode: SCNNode?
        private var style: BodyMesh.Style?
        private var isRotating = false
        private var applied: [MuscleRegion: Double]?
        private static let spinKey = "spin"

        func show(_ newStyle: BodyMesh.Style) {
            guard newStyle != style, let root else { return }
            style = newStyle
            bodyNode?.removeFromParentNode()
            guard let geometry = BodyMesh.geometry(newStyle) else { return }
            let node = SCNNode(geometry: geometry)
            // An invisible, slightly smaller copy fills the depth buffer first, so the dividing
            // lines on the far side are hidden while the glass itself stays see-through.
            if let depthGeometry = geometry.copy() as? SCNGeometry {
                depthGeometry.materials = depthGeometry.elements.map { _ in BodyMesh.depthOnlyMaterial() }
                let depthNode = SCNNode(geometry: depthGeometry)
                depthNode.scale = SCNVector3(0.985, 0.985, 0.985)
                depthNode.renderingOrder = -10
                node.addChildNode(depthNode)
            }
            root.addChildNode(node)
            bodyNode = node
            applied = nil
        }

        func apply(_ intensity: [MuscleRegion: Double]) {
            guard intensity != applied, let geometry = bodyNode?.geometry else { return }
            applied = intensity
            geometry.materials = BodyMesh.materials(intensity)
        }

        func setRotating(_ on: Bool) {
            guard let root, on != isRotating else { return }
            isRotating = on
            if on {
                root.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 18)), forKey: Self.spinKey)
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
                    root.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 18)), forKey: Self.spinKey)
                }
            default:
                break
            }
        }
    }
}

/// The anatomical body from `Body.bin` (built by tools/body/build_body.py from the CC0
/// MakeHuman base mesh): one shared vertex list, a triangle list per muscle part, and the
/// lines where parts meet.
enum BodyMesh {
    enum Style: String, CaseIterable, Identifiable {
        case male, female
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
    }

    private struct Parsed {
        var vertexCount: Int
        /// Positions then normals, per style.
        var variants: [(positions: Data, normals: Data)]
        /// Region raw value (or "none" / "_lines") to UInt16 indices.
        var groups: [(name: String, indices: Data)]
    }

    private static let parsed: Parsed? = {
        guard let url = Bundle.main.url(forResource: "Body", withExtension: "bin"),
              let data = try? Data(contentsOf: url) else { return nil }
        return parse(data)
    }()

    private static func parse(_ data: Data) -> Parsed? {
        guard data.count > 12, data.prefix(4) == Data("LSB1".utf8) else { return nil }
        var offset = 4
        func u32() -> Int {
            let value = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }
            offset += 4
            return Int(UInt32(littleEndian: value))
        }
        func bytes(_ count: Int) -> Data? {
            guard offset + count <= data.count else { return nil }
            let start = data.startIndex + offset
            offset += count
            return data.subdata(in: start ..< start + count)
        }
        let vertexCount = u32()
        let variantCount = u32()
        var variants: [(Data, Data)] = []
        for _ in 0 ..< variantCount {
            guard let p = bytes(vertexCount * 12), let n = bytes(vertexCount * 12) else { return nil }
            variants.append((p, n))
        }
        guard offset + 4 <= data.count else { return nil }
        let groupCount = u32()
        var groups: [(String, Data)] = []
        for _ in 0 ..< groupCount {
            guard let lengthByte = bytes(1), let nameData = bytes(Int(lengthByte[lengthByte.startIndex])),
                  let name = String(data: nameData, encoding: .utf8), offset + 4 <= data.count else { return nil }
            let count = u32()
            guard let indices = bytes(count * 2) else { return nil }
            groups.append((name, indices))
        }
        return Parsed(vertexCount: vertexCount, variants: variants, groups: groups)
    }

    /// Element order, matching `materials(_:)`.
    private static var groupNames: [String] { parsed?.groups.map(\.name) ?? [] }

    static func geometry(_ style: Style) -> SCNGeometry? {
        guard let parsed, !parsed.variants.isEmpty else { return nil }
        let variant = parsed.variants[min(style == .male ? 0 : 1, parsed.variants.count - 1)]
        let positions = SCNGeometrySource(data: variant.positions, semantic: .vertex, vectorCount: parsed.vertexCount,
                                          usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
                                          dataOffset: 0, dataStride: 12)
        let normals = SCNGeometrySource(data: variant.normals, semantic: .normal, vectorCount: parsed.vertexCount,
                                        usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
                                        dataOffset: 0, dataStride: 12)
        let elements = parsed.groups.map { group -> SCNGeometryElement in
            let isLines = group.name == "_lines"
            let count = group.indices.count / 2
            return SCNGeometryElement(data: group.indices, primitiveType: isLines ? .line : .triangles,
                                      primitiveCount: isLines ? count / 2 : count / 3, bytesPerIndex: 2)
        }
        let geometry = SCNGeometry(sources: [positions, normals], elements: elements)
        geometry.materials = materials([:])
        return geometry
    }

    /// Glass: brighter at the silhouette, dim where you look straight at the surface.
    private static let rimShader = """
    float3 n = normalize(_surface.normal);
    float3 v = normalize(_surface.view);
    float facing = clamp(abs(dot(n, v)), 0.0, 1.0);
    float rim = pow(1.0 - facing, 2.0);
    _output.color.rgb = _surface.diffuse.rgb * (0.45 + 1.7 * rim);
    """

    private static func material(_ color: UIColor, rim: Bool = true) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = color
        material.blendMode = .add
        material.writesToDepthBuffer = false
        material.isDoubleSided = false
        if rim {
            material.readsFromDepthBuffer = false
            material.shaderModifiers = [.fragment: rimShader]
        }
        return material
    }

    static func depthOnlyMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.colorBufferWriteMask = []
        material.writesToDepthBuffer = true
        return material
    }

    private static let teal = (r: 74.0 / 255, g: 211.0 / 255, b: 204.0 / 255)

    static func materials(_ intensity: [MuscleRegion: Double]) -> [SCNMaterial] {
        groupNames.map { name in
            switch name {
            case "none":
                return material(UIColor(red: 0.07, green: 0.09, blue: 0.10, alpha: 1))
            case "_lines":
                return material(UIColor(white: 0.16, alpha: 1), rim: false)
            default:
                let level = min(1, max(0, intensity[MuscleRegion(rawValue: name) ?? .abs] ?? 0))
                if level <= 0 {
                    return material(UIColor(red: 0.085, green: 0.11, blue: 0.12, alpha: 1))
                }
                let strength = 0.28 + 0.72 * level
                return material(UIColor(red: teal.r * strength, green: teal.g * strength, blue: teal.b * strength, alpha: 1))
            }
        }
    }
}
