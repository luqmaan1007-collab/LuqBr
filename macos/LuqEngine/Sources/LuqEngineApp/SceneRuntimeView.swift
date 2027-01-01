import AppKit
import SceneKit
import SwiftUI

struct PlayableSceneViewport: NSViewRepresentable {
    let projectURL: URL
    let scenePath: String
    let playing: Bool
    let selectedObject: String
    let onStopPreview: () -> Void
    let onSelect: (String) -> Void

    func makeNSView(context: Context) -> LuqSceneView {
        let view = LuqSceneView(frame: .zero)
        view.onSelect = onSelect
        view.onStopPreview = onStopPreview
        view.selectedObjectName = selectedObject
        view.loadProject(projectURL, scenePath: scenePath)
        view.previewActive = playing
        return view
    }

    func updateNSView(_ view: LuqSceneView, context: Context) {
        view.onSelect = onSelect
        view.onStopPreview = onStopPreview
        view.selectedObjectName = selectedObject
        view.previewActive = playing
        let sceneURL = projectURL.appendingPathComponent(scenePath)
        let currentSceneDate = (try? sceneURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
        if view.projectURL != projectURL || view.scenePath != scenePath || view.loadedSceneDate != currentSceneDate {
            view.loadProject(projectURL, scenePath: scenePath)
            view.loadedSceneDate = currentSceneDate
        }
    }
}

final class LuqSceneView: SCNView, SCNSceneRendererDelegate {
    private(set) var projectURL: URL?
    private(set) var scenePath = ""
    var loadedSceneDate: Date?
    var previewActive = false {
        didSet {
            allowsCameraControl = !previewActive
            if previewActive { window?.makeFirstResponder(self) }
        }
    }
    var selectedObjectName = ""
    var onSelect: ((String) -> Void)?
    var onStopPreview: (() -> Void)?
    private var player: SCNNode?
    private var heldKeys = Set<UInt16>()
    private var lastUpdate = CACurrentMediaTime()
    private var verticalVelocity: Float = 0
    private var walkClock: TimeInterval = 0
    private var characterParts: [(SCNNode, SCNVector3)] = []

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if !previewActive {
            let point = convert(event.locationInWindow, from: nil)
            if let hit = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first {
                var node: SCNNode? = hit.node
                while let current = node {
                    if let marker = current.name, marker.hasPrefix("LinoObject::") {
                        onSelect?(String(marker.dropFirst("LinoObject::".count)))
                        break
                    }
                    node = current.parent
                }
            }
        }
        super.mouseDown(with: event)
    }

    override func keyDown(with event: NSEvent) {
        heldKeys.insert(event.keyCode)
        if event.keyCode == 49, previewActive, let player, player.position.y <= 0.94 {
            verticalVelocity = 5.4
        }
        if event.keyCode == 53, previewActive {
            heldKeys.removeAll()
            onStopPreview?()
        }
    }

    override func keyUp(with event: NSEvent) {
        heldKeys.remove(event.keyCode)
    }

    func loadProject(_ url: URL, scenePath: String) {
        projectURL = url
        self.scenePath = scenePath
        loadedSceneDate = (try? url.appendingPathComponent(scenePath).resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
        player = nil
        heldKeys.removeAll()
        verticalVelocity = 0
        walkClock = 0
        characterParts.removeAll()

        let scene = SCNScene()
        scene.background.contents = NSColor(calibratedRed: 0.025, green: 0.04, blue: 0.065, alpha: 1)
        scene.lightingEnvironment.intensity = 0.8

        let cameraNode = SCNNode()
        cameraNode.name = "LuqEngineCamera"
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 58
        cameraNode.camera?.wantsHDR = true
        cameraNode.camera?.wantsExposureAdaptation = true
        cameraNode.camera?.bloomIntensity = 0.12
        cameraNode.camera?.bloomThreshold = 1.1
        cameraNode.position = SCNVector3(0, 5.2, 9.5)
        cameraNode.eulerAngles = SCNVector3(-0.43, 0, 0)
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.intensity = 260
        ambientLight.color = NSColor(calibratedWhite: 0.72, alpha: 1)
        ambient.light = ambientLight
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        let sunLight = SCNLight()
        sunLight.type = .directional
        sunLight.intensity = 1500
        sunLight.color = NSColor(calibratedRed: 1, green: 0.91, blue: 0.78, alpha: 1)
        sunLight.castsShadow = true
        sunLight.shadowMode = .deferred
        sunLight.shadowRadius = 7
        sunLight.shadowColor = NSColor.black.withAlphaComponent(0.55)
        sun.light = sunLight
        sun.eulerAngles = SCNVector3(-0.9, 0.55, 0)
        scene.rootNode.addChildNode(sun)

        let file = url.appendingPathComponent(scenePath)
        let data = try? Data(contentsOf: file)
        let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        let objects = json?["objects"] as? [[String: Any]] ?? []

        for object in objects {
            let name = object["name"] as? String ?? "Object"
            let type = object["type"] as? String ?? "mesh"
            let mesh = object["mesh"] as? String
            let node = makeNode(type: type, name: name, mesh: mesh, projectURL: url)
            node.position = vector(object["position"], fallback: [0, 0, 0])
            node.eulerAngles = vector(object["rotation"], fallback: [0, 0, 0])
            node.scale = vector(object["scale"], fallback: [1, 1, 1])
            node.name = "LinoObject::\(name)"
            if type == "directional_light" || type == "point_light" {
                let light = SCNLight()
                light.type = type == "directional_light" ? .directional : .omni
                light.intensity = (object["intensity"] as? NSNumber)?.doubleValue ?? 900
                light.castsShadow = (object["shadows"] as? Bool) ?? true
                node.light = light
            }
            if type == "character" || name.localizedCaseInsensitiveContains("player") {
                player = node
                if node.position.y < 0.9 { node.position.y = 0.9 }
            }
            scene.rootNode.addChildNode(node)
        }

        if !objects.contains(where: { ($0["type"] as? String) == "mesh" && (($0["mesh"] as? String) == "builtin:plane") }) {
            let floor = SCNNode(geometry: SCNFloor())
            let material = SCNMaterial()
            material.diffuse.contents = NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.14, alpha: 1)
            material.roughness.contents = 0.95
            floor.geometry?.materials = [material]
            floor.position.y = -0.08
            floor.castsShadow = false
            scene.rootNode.addChildNode(floor)
        }

        if player == nil {
            let fallbackPlayer = makeCharacter(name: "Player")
            fallbackPlayer.position = SCNVector3(0, 0.9, 0)
            fallbackPlayer.name = "LinoObject::Player"
            scene.rootNode.addChildNode(fallbackPlayer)
            player = fallbackPlayer
        }

        self.scene = scene
        delegate = self
        pointOfView = cameraNode
        allowsCameraControl = !previewActive
        autoenablesDefaultLighting = false
        antialiasingMode = .multisampling4X
        preferredFramesPerSecond = 60
        rendersContinuously = true
        lastUpdate = CACurrentMediaTime()
    }

    private func vector(_ value: Any?, fallback: [Float]) -> SCNVector3 {
        guard let values = value as? [NSNumber], values.count >= 3 else {
            return SCNVector3(fallback[0], fallback[1], fallback[2])
        }
        return SCNVector3(values[0].floatValue, values[1].floatValue, values[2].floatValue)
    }

    private func pbrMaterial(color: NSColor, metallic: CGFloat = 0.12, roughness: CGFloat = 0.48) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .physicallyBased
        material.metalness.contents = metallic
        material.roughness.contents = roughness
        material.isDoubleSided = false
        return material
    }

    private func makeCharacter(name: String) -> SCNNode {
        let root = SCNNode()
        root.name = name
        let skin = pbrMaterial(color: NSColor(calibratedRed: 0.72, green: 0.49, blue: 0.34, alpha: 1), roughness: 0.72)
        let shirt = pbrMaterial(color: NSColor(calibratedRed: 0.055, green: 0.25, blue: 0.62, alpha: 1), roughness: 0.62)
        let pants = pbrMaterial(color: NSColor(calibratedRed: 0.035, green: 0.055, blue: 0.11, alpha: 1), roughness: 0.82)
        let torso = SCNNode(geometry: SCNCapsule(capRadius: 0.24, height: 0.78))
        torso.geometry?.materials = [shirt]
        torso.position = SCNVector3(0, 0.93, 0)
        root.addChildNode(torso)
        let head = SCNNode(geometry: SCNSphere(radius: 0.19))
        head.geometry?.materials = [skin]
        head.position = SCNVector3(0, 1.52, 0)
        root.addChildNode(head)
        let neck = SCNNode(geometry: SCNCylinder(radius: 0.085, height: 0.12))
        neck.geometry?.materials = [skin]
        neck.position = SCNVector3(0, 1.34, 0)
        root.addChildNode(neck)
        for side: Float in [-1, 1] {
            let arm = SCNNode(geometry: SCNCapsule(capRadius: 0.085, height: 0.58))
            arm.geometry?.materials = [shirt]
            arm.position = SCNVector3(side * 0.31, 0.98, 0)
            arm.eulerAngles.z = CGFloat(side * -0.16)
            root.addChildNode(arm)
            let leg = SCNNode(geometry: SCNCapsule(capRadius: 0.105, height: 0.62))
            leg.geometry?.materials = [pants]
            leg.position = SCNVector3(side * 0.13, 0.37, 0)
            root.addChildNode(leg)
            characterParts.append((leg, leg.eulerAngles))
        }
        return root
    }

    private func makeNode(type: String, name: String, mesh: String?, projectURL: URL) -> SCNNode {
        if let mesh, !mesh.hasPrefix("builtin:"), !["cube", "sphere", "cylinder", "cone", "torus", "capsule"].contains(mesh) {
            let asset = projectURL.appendingPathComponent(mesh).standardizedFileURL
            if asset.path.hasPrefix(projectURL.standardizedFileURL.path + "/"),
               let imported = try? SCNScene(url: asset, options: [.checkConsistency: true]) {
                let container = SCNNode()
                container.name = name
                container.addChildNode(imported.rootNode.clone())
                return container
            }
        }
        if type == "character" { return makeCharacter(name: name) }
        let geometry: SCNGeometry
        switch type {
        case "camera":
            let node = SCNNode()
            node.name = name
            node.camera = SCNCamera()
            node.camera?.fieldOfView = 60
            return node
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
            let plane = SCNPlane(width: 40, height: 40)
            plane.firstMaterial = pbrMaterial(color: NSColor(calibratedRed: 0.12, green: 0.24, blue: 0.16, alpha: 1), metallic: 0, roughness: 0.92)
            let node = SCNNode(geometry: plane)
            node.name = name
            node.eulerAngles.x = -.pi / 2
            return node
        default:
            geometry = SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0.035)
        }
        let material = pbrMaterial(color: type == "trigger" ? .systemOrange : NSColor(calibratedRed: 0.43, green: 0.52, blue: 0.66, alpha: 1))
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
        let elapsed = max(time - lastUpdate, 0)
        let dt = Float(min(elapsed, 1.0 / 20.0))
        lastUpdate = time
        let speed: CGFloat = CGFloat(4.8 * dt)
        var move = SCNVector3Zero
        if heldKeys.contains(0) || heldKeys.contains(123) { move.x -= speed }
        if heldKeys.contains(2) || heldKeys.contains(124) { move.x += speed }
        if heldKeys.contains(13) || heldKeys.contains(126) { move.z -= speed }
        if heldKeys.contains(1) || heldKeys.contains(125) { move.z += speed }
        player.position.x += move.x
        player.position.z += move.z
        if move.x != 0 || move.z != 0 {
            walkClock += elapsed
            player.eulerAngles.y = atan2(move.x, -move.z)
            let swing = CGFloat(sin(Float(walkClock * 10)) * 0.42)
            for (index, part) in characterParts.enumerated() {
                part.0.eulerAngles.x = part.1.x + (index == 0 ? swing : -swing)
            }
        } else {
            for part in characterParts { part.0.eulerAngles.x *= 0.82 }
        }
        verticalVelocity -= 12.5 * dt
        player.position.y += CGFloat(verticalVelocity * dt)
        if player.position.y < 0.9 {
            player.position.y = 0.9
            verticalVelocity = 0
        }
        if let camera = pointOfView {
            let target = SCNVector3(player.position.x, player.position.y + 2.8, player.position.z + 6.5)
            camera.position = SCNVector3(camera.position.x + (target.x - camera.position.x) * 0.08,
                                         camera.position.y + (target.y - camera.position.y) * 0.08,
                                         camera.position.z + (target.z - camera.position.z) * 0.08)
            camera.look(at: SCNVector3(player.position.x, player.position.y + 0.9, player.position.z))
        }
    }
}
