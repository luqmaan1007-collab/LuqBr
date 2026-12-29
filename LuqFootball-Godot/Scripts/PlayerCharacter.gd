extends CharacterBody3D

var visual_root: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_knee: Node3D
var right_knee: Node3D
var torso: MeshInstance3D
var elapsed := 0.0
var move_amount := 0.0
var sprinting := false
var kick_time := 0.0
var team_color := Color(0.08, 0.25, 0.95)

func configure(color: Color) -> void:
    team_color = color
    if is_inside_tree() and visual_root == null:
        _build_model()

func _ready() -> void:
    _build_model()

func _build_model() -> void:
    if visual_root != null:
        return
    visual_root = Node3D.new()
    visual_root.name = "FootballerRig"
    add_child(visual_root)

    var jersey := _mat(team_color, 0.72)
    var shorts := _mat(team_color.darkened(0.38), 0.82)
    var skin := _mat(Color(0.68, 0.43, 0.30), 0.9)
    var socks := _mat(Color(0.92, 0.92, 0.94), 0.85)
    var boots := _mat(Color(0.035, 0.045, 0.055), 0.55)
    var hair := _mat(Color(0.075, 0.045, 0.028), 0.95)
    var white := _mat(Color.WHITE, 0.4)

    torso = _capsule("Jersey", 0.34, 0.72, jersey, Vector3(0, 0.18, 0))
    visual_root.add_child(torso)
    _capsule("Shorts", 0.31, 0.34, shorts, Vector3(0, -0.34, 0))
    _capsule("Neck", 0.105, 0.18, skin, Vector3(0, 0.65, 0))
    _sphere("Head", Vector3(0, 0.84, 0), Vector3(0.205, 0.255, 0.19), skin)
    _sphere("Hair", Vector3(0, 1.015, -0.012), Vector3(0.21, 0.12, 0.195), hair)
    _sphere("EarL", Vector3(-0.205, 0.84, 0), Vector3(0.045, 0.07, 0.05), skin)
    _sphere("EarR", Vector3(0.205, 0.84, 0), Vector3(0.045, 0.07, 0.05), skin)
    _sphere("EyeL", Vector3(-0.075, 0.875, 0.174), Vector3(0.022, 0.026, 0.012), white)
    _sphere("EyeR", Vector3(0.075, 0.875, 0.174), Vector3(0.022, 0.026, 0.012), white)
    _sphere("PupilL", Vector3(-0.075, 0.875, 0.187), Vector3(0.01, 0.015, 0.007), _mat(Color(0.035, 0.025, 0.02)))
    _sphere("PupilR", Vector3(0.075, 0.875, 0.187), Vector3(0.01, 0.015, 0.007), _mat(Color(0.035, 0.025, 0.02)))

    left_arm = _limb_pivot("LeftArm", Vector3(-0.36, 0.48, 0), skin, jersey, true)
    right_arm = _limb_pivot("RightArm", Vector3(0.36, 0.48, 0), skin, jersey, true)
    left_leg = _leg_pivot("LeftLeg", Vector3(-0.16, -0.48, 0), shorts, socks, boots)
    right_leg = _leg_pivot("RightLeg", Vector3(0.16, -0.48, 0), shorts, socks, boots)
    visual_root.add_child(left_arm)
    visual_root.add_child(right_arm)
    visual_root.add_child(left_leg)
    visual_root.add_child(right_leg)

    _box("JerseyNumber", Vector3(0, 0.2, 0.345), Vector3(0.16, 0.22, 0.012), white)
    _box("Collar", Vector3(0, 0.545, 0.02), Vector3(0.22, 0.055, 0.27), white)

func _limb_pivot(label: String, pos: Vector3, skin: StandardMaterial3D, jersey: StandardMaterial3D, arm: bool) -> Node3D:
    var pivot := Node3D.new()
    pivot.name = label
    pivot.position = pos
    var upper := _capsule("UpperArm", 0.105, 0.43, jersey, Vector3(0, -0.22, 0))
    upper.rotation.z = -0.08 if pos.x < 0 else 0.08
    pivot.add_child(upper)
    var forearm := _capsule("Forearm", 0.085, 0.38, skin, Vector3(0, -0.57, 0))
    pivot.add_child(forearm)
    _sphere("Hand", Vector3(0, -0.78, 0.015), Vector3(0.085, 0.11, 0.07), skin, pivot)
    return pivot

func _leg_pivot(label: String, pos: Vector3, shorts: StandardMaterial3D, socks: StandardMaterial3D, boots: StandardMaterial3D) -> Node3D:
    var pivot := Node3D.new()
    pivot.name = label
    pivot.position = pos
    var thigh := _capsule("Thigh", 0.145, 0.5, shorts, Vector3(0, -0.24, 0))
    pivot.add_child(thigh)
    _sphere("Knee", Vector3(0, -0.47, 0), Vector3(0.12, 0.12, 0.12), shorts, pivot)
    var shin := _capsule("Sock", 0.105, 0.5, socks, Vector3(0, -0.72, 0))
    pivot.add_child(shin)
    var boot := _box("Boot", Vector3(0, -0.99, 0.095), Vector3(0.19, 0.13, 0.36), boots)
    pivot.add_child(boot)
    for i in range(3):
        _sphere("Stud", Vector3(-0.055 + i * 0.055, -1.06, 0.18), Vector3(0.022, 0.018, 0.022), _mat(Color(0.6, 0.62, 0.65)), pivot)
    return pivot

func _capsule(label: String, radius: float, height: float, material: Material, pos: Vector3) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    mesh.name = label
    var shape := CapsuleMesh.new()
    shape.radius = radius
    shape.height = height
    mesh.mesh = shape
    mesh.position = pos
    mesh.material_override = material
    return mesh

func _sphere(label: String, pos: Vector3, scale_value: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    mesh.name = label
    var shape := SphereMesh.new()
    shape.radius = 1.0
    shape.height = 2.0
    mesh.mesh = shape
    mesh.position = pos
    mesh.scale = scale_value
    mesh.material_override = material
    var target := visual_root if parent == null else parent
    target.add_child(mesh)
    return mesh

func _box(label: String, pos: Vector3, size: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    mesh.name = label
    var shape := BoxMesh.new()
    shape.size = size
    mesh.mesh = shape
    mesh.position = pos
    mesh.material_override = material
    var target := visual_root if parent == null else parent
    target.add_child(mesh)
    return mesh

func _mat(color: Color, roughness := 0.8) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    return material

func set_motion(speed_ratio: float, is_sprinting: bool) -> void:
    move_amount = clampf(speed_ratio, 0.0, 1.0)
    sprinting = is_sprinting

func play_kick() -> void:
    kick_time = 0.38

func _process(delta: float) -> void:
    if visual_root == null:
        return
    elapsed += delta
    kick_time = maxf(0.0, kick_time - delta)
    var frequency := 8.5 if sprinting else 6.0
    var stride := sin(elapsed * frequency) * move_amount
    var blend := move_amount
    left_leg.rotation.x = stride * 0.82
    right_leg.rotation.x = -stride * 0.82
    left_arm.rotation.x = -stride * 0.42
    right_arm.rotation.x = stride * 0.42
    left_arm.rotation.z = -0.08 - blend * 0.08
    right_arm.rotation.z = 0.08 + blend * 0.08
    var knee_bend := maxf(0.0, sin(elapsed * frequency + 0.8)) * blend * 0.62
    left_leg.get_node("Sock").rotation.x = knee_bend
    right_leg.get_node("Sock").rotation.x = maxf(0.0, sin(elapsed * frequency + PI + 0.8)) * blend * 0.62
    if kick_time > 0.0:
        var kick_weight := sin((0.38 - kick_time) / 0.38 * PI)
        right_leg.rotation.x = -1.15 * kick_weight
        left_arm.rotation.x = 0.45 * kick_weight
        right_arm.rotation.x = -0.3 * kick_weight
    torso.position.y = 0.18 + sin(elapsed * 2.2) * 0.012
    visual_root.position.y = absf(stride) * 0.035
