extends CharacterBody3D

var team_color := Color(0.08, 0.25, 0.95)
var role := "outfield"
var move_amount := 0.0
var sprinting := false
var elapsed := 0.0
var kick_time := 0.0
var visual_root: Node3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var body_mesh: MeshInstance3D

func configure(color: Color, player_role: String = "outfield") -> void:
    team_color = color
    role = player_role
    if is_inside_tree():
        _apply_role_kit()

func _ready() -> void:
    _build_procedural_player()

func _build_procedural_player() -> void:
    visual_root = Node3D.new()
    visual_root.name = "OutfieldFootballerModel"
    visual_root.position.y = -1.0
    add_child(visual_root)

    var skin := Color(0.68, 0.46, 0.32)
    var shorts_color := Color(0.055, 0.075, 0.10)
    body_mesh = _capsule("Torso", Vector3(0, 0.48, 0), 0.31, 0.78, team_color, 18)
    var shorts := _capsule("Shorts", Vector3(0, -0.02, 0), 0.29, 0.34, shorts_color, 16)
    shorts.scale = Vector3(1.0, 0.72, 0.9)
    _sphere("Head", Vector3(0, 1.12, 0), Vector3(0.205, 0.245, 0.205), skin)
    _sphere("Hair", Vector3(0, 1.30, -0.015), Vector3(0.21, 0.10, 0.21), Color(0.055, 0.045, 0.04))
    _capsule("Neck", Vector3(0, 0.92, 0), 0.09, 0.18, skin, 12)
    left_leg = _capsule("LeftLeg", Vector3(-0.15, -0.43, 0), 0.105, 0.70, skin, 12)
    right_leg = _capsule("RightLeg", Vector3(0.15, -0.43, 0), 0.105, 0.70, skin, 12)
    left_leg.position.x = -0.15
    right_leg.position.x = 0.15
    _capsule("LeftSock", Vector3(-0.15, -0.65, 0), 0.09, 0.36, Color(0.93, 0.94, 0.95), 12)
    _capsule("RightSock", Vector3(0.15, -0.65, 0), 0.09, 0.36, Color(0.93, 0.94, 0.95), 12)
    _capsule("LeftBoot", Vector3(-0.15, -0.88, 0.075), 0.105, 0.22, Color(0.025, 0.03, 0.04), 12)
    _capsule("RightBoot", Vector3(0.15, -0.88, 0.075), 0.105, 0.22, Color(0.025, 0.03, 0.04), 12)
    left_arm = _capsule("LeftArm", Vector3(-0.39, 0.48, 0), 0.09, 0.62, team_color.lightened(0.08), 12)
    right_arm = _capsule("RightArm", Vector3(0.39, 0.48, 0), 0.09, 0.62, team_color.lightened(0.08), 12)
    _sphere("LeftHand", Vector3(-0.4, 0.13, 0), Vector3(0.09, 0.10, 0.09), skin)
    _sphere("RightHand", Vector3(0.4, 0.13, 0), Vector3(0.09, 0.10, 0.09), skin)
    _sphere("NumberMark", Vector3(0, 0.54, 0.315), Vector3(0.12, 0.15, 0.025), Color.WHITE)
    _apply_role_kit()

func _capsule(label: String, at: Vector3, radius: float, height: float, color: Color, _segments: int) -> MeshInstance3D:
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    var node := MeshInstance3D.new()
    node.name = label
    node.mesh = mesh
    node.position = at
    node.material_override = _mat(color)
    visual_root.add_child(node)
    return node

func _sphere(label: String, at: Vector3, scale_value: Vector3, color: Color) -> MeshInstance3D:
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    var node := MeshInstance3D.new()
    node.name = label
    node.mesh = mesh
    node.position = at
    node.scale = scale_value * 2.0
    node.material_override = _mat(color)
    visual_root.add_child(node)
    return node

func _mat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.68
    return material

func _apply_role_kit() -> void:
    if body_mesh == null:
        return
    body_mesh.material_override = _mat(Color(0.96, 0.64, 0.08) if role == "goalkeeper" else team_color)
    if left_arm != null:
        left_arm.material_override = _mat(Color(0.96, 0.64, 0.08) if role == "goalkeeper" else team_color.lightened(0.08))
        right_arm.material_override = _mat(Color(0.96, 0.64, 0.08) if role == "goalkeeper" else team_color.lightened(0.08))
    if role == "goalkeeper":
        _sphere("KeeperGloveL", Vector3(-0.4, 0.13, 0), Vector3(0.14, 0.14, 0.14), Color(0.96, 0.92, 0.12))
        _sphere("KeeperGloveR", Vector3(0.4, 0.13, 0), Vector3(0.14, 0.14, 0.14), Color(0.96, 0.92, 0.12))

func set_motion(speed_ratio: float, is_sprinting: bool) -> void:
    move_amount = clampf(speed_ratio, 0.0, 1.0)
    sprinting = is_sprinting

func play_kick() -> void:
    kick_time = 0.42

func _process(delta: float) -> void:
    elapsed += delta
    kick_time = maxf(0.0, kick_time - delta)
    var stride := sin(elapsed * (10.0 if sprinting else 7.0)) * move_amount * 0.48
    if left_leg != null:
        left_leg.rotation.x = stride
        right_leg.rotation.x = -stride
        left_arm.rotation.x = -stride * 0.62
        right_arm.rotation.x = stride * 0.62
    if kick_time > 0.0 and right_leg != null:
        right_leg.rotation.x = -1.0 * sin((0.42 - kick_time) / 0.42 * PI)
