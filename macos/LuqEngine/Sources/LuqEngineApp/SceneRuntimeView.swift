import AppKit
import SceneKit
import SwiftUI

struct PlayableSceneViewport: NSViewRepresentable {
    let projectURL: URL
    let playing: Bool

    func makeNSView(context: Context) -> LuqSceneView {
        let view = LuqSceneView(frame: .zero)
        view.loadProject(projectURL)
        view.previewActive = playing
        view.allowsCameraControl = true
        return view
    }

    func updateNSView(_ view: LuqSceneView, context: Context) {
        view.previewActive = playing
        view.allowsCameraControl = true
        if view.projectURL != projectURL {
            view.loadProject(projectURL)
        }
    }
}

final class LuqSceneView: SCNView, SCNSceneRendererDelegate {
    private(set) var projectURL: URL?
    var previewActive = false
    private var player: SCNNode?
    private var heldKeys = Set<UInt16>()
    private var lastUpdate = CACurrentMediaTime()
    private var verticalVelocity: CGFloat = 0

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }

    override func keyDown(with event: NSEvent) {
        heldKeys.insert(event.keyCode)
        if event.keyCode == 49, previewActive, player?.position.y ?? 0 <= 0.91 {
            verticalVelocity = 5.2
        }
    }

    override func keyUp(with event: NSEvent) {
        heldKeys.remove(event.keyCode)
    }

    func loadProject(_ url: URL) {
        projectURL = url
        let scene = SCNScene()
        scene.background.contents = NSColor(calibratedRed: 0.035, green: 0.055, blue: 0.085, alpha: 1)
        player = nil

        let cameraNode = SCNNode()
        cameraNode.name = "LuqEngineCamera"
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(0, 5.5, 10)
        cameraNode.eulerAngles = SCNVector3(-0.42, 0, 0)
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.intensity = 420
        ambient.light = ambientLight
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        let sunLight = SCNLight()
        sunLight.type = .directional
        sunLight.intensity = 1150
        sunLight.castsShadow = true
        sun.light = sunLight
        sun.eulerAngles = SCNVector3(-0.9, 0.6, 0)
        scene.rootNode.addChildNode(sun)

        let sceneFile = url.appendingPathComponent("Scenes/Main.luqscene")
        let data = try? Data(contentsOf: sceneFile)
        let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        let objects = json?["objects"] as? [[String: Any]] ?? []

        for object in objects {
            let name = object["name"] as? String ?? "Object"
            let type = object["type"] as? String ?? "mesh"
            let node = makeNode(type: type, name: name, mesh: object["mesh"] as? String)
            node.position = vector(object["position"], fallback: [0, 0, 0])
            node.eulerAngles = vector(object["rotation"], fallback: [0, 0, 0])
            let scale = vector(object["scale"], fallback: [1, 1, 1])
            node.scale = scale
            if type == "directional_light" || type == "point_light" {
                let light = SCNLight()
                light.type = type == "directional_light" ? .directional : .omni
                light.intensity = (object["intensity"] as? NSNumber)?.doubleValue ?? 900
                light.castsShadow = (object["shadows"] as? Bool) ?? true
                node.light = light
            }
            if type == "character" || name.localizedCaseInsensitiveContains("player") {
                player = node
                if node.position.y < 0.8 { node.position.y = 0.9 }
            }
            scene.rootNode.addChildNode(node)
        }

        if !objects.contains(where: { ($0["type"] as? String) == "mesh" && (($0["mesh"] as? String) == "builtin:plane") }) {
            let floor = SCNNode(geometry: SCNFloor())
            floor.geometry?.firstMaterial?.diffuse.contents = NSColor(calibratedRed: 0.13, green: 0.19, blue: 0.17, alpha: 1)
            floor.position.y = -0.08
            scene.rootNode.addChildNode(floor)
        }

        self.scene = scene
        delegate = self
        pointOfView = cameraNode
        allowsCameraControl = true
        autoenablesDefaultLighting = false
        antialiasingMode = .multisampling4X
        preferredFramesPerSecond = 60
        lastUpdate = CACurrentMediaTime()
    }

    private func vector(_ value: Any?, fallback: [Float]) -> SCNVector3 {
        guard let values = value as? [NSNumber], values.count >= 3 else {
            return SCNVector3(fallback[0], fallback[1], fallback[2])
        }
        return SCNVector3(values[0].floatValue, values[1].floatValue, values[2].floatValue)
    }

    private func makeNode(type: String, name: String, mesh: String?) -> SCNNode {
        let geometry: SCNGeometry
        switch type {
        case "camera":
            let node = SCNNode()
            node.name = name
            node.camera = SCNCamera()
            node.camera?.fieldOfView = 60
            return node
        case "character":
            geometry = SCNCapsule(capRadius: 0.34, height: 1.75)
        case "mesh" where mesh == "sphere" || mesh == "builtin:sphere":
            geometry = SCNSphere(radius: 0.6)
        case "mesh" where mesh == "cylinder" || mesh == "builtin:cylinder":
            geometry = SCNCylinder(radius: 0.5, height: 1.2)
        case "mesh" where mesh == "cone" || mesh == "builtin:cone":
            geometry = SCNCone(topRadius: 0, bottomRadius: 0.6, height: 1.2)
        case "mesh" where mesh == "torus" || mesh == "builtin:torus":
            geometry = SCNTorus(ringRadius: 0.55, pipeRadius: 0.18)
        case "mesh" where mesh == "capsule" || mesh == "builtin:capsule":
            geometry = SCNCapsule(capRadius: 0.35, height: 1.3)
        case "trigger":
            geometry = SCNSphere(radius: 0.45)
        case "directional_light", "point_light":
            let node = SCNNode()
            node.name = name
            return node
        case "mesh" where mesh == "builtin:plane":
            let plane = SCNPlane(width: 30, height: 30)
            plane.firstMaterial?.diffuse.contents = NSColor(calibratedRed: 0.12, green: 0.28, blue: 0.18, alpha: 1)
            plane.firstMaterial?.roughness.contents = 0.92
            let node = SCNNode(geometry: plane)
            node.name = name
            node.eulerAngles.x = -.pi / 2
            return node
        default:
            geometry = SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0.04)
        }
        let material = SCNMaterial()
        material.diffuse.contents = type == "character" ? NSColor.systemBlue : type == "trigger" ? NSColor.systemOrange : NSColor(calibratedWhite: 0.48, alpha: 1)
        material.metalness.contents = 0.18
        material.roughness.contents = 0.58
        geometry.materials = [material]
        let node = SCNNode(geometry: geometry)
        node.name = name
        return node
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard previewActive, let player else {
            lastUpdate = time
            return
        }
        let dt = CGFloat(min(max(time - lastUpdate, 0), 1.0 / 20.0))
        lastUpdate = time
        let speed: CGFloat = 4.5 * dt
        if heldKeys.contains(0) || heldKeys.contains(123) { player.position.x -= speed }
        if heldKeys.contains(2) || heldKeys.contains(124) { player.position.x += speed }
        if heldKeys.contains(13) || heldKeys.contains(126) { player.position.z -= speed }
        if heldKeys.contains(1) || heldKeys.contains(125) { player.position.z += speed }
        verticalVelocity -= 12.5 * dt
        player.position.y += verticalVelocity * dt
        if player.position.y < 0.9 {
            player.position.y = 0.9
            verticalVelocity = 0
        }
    }
}
