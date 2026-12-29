extends CharacterBody3D

@export var kit_color := Color(0.04, 0.18, 0.82)
@export var is_user := false
@export_range(1, 99) var shirt_number := 10

var speed := 6.1
var gravity := 22.0
var kick_cooldown := 0.0
var visual_root: Node3D
var torso: MeshInstance3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_calf: Node3D
var right_calf: Node3D
var stride_phase := 0.0
var ball_ref: RigidBody3D
var skin_color := Color(0.67, 0.43, 0.30)
var hair_color := Color(0.055, 0.035, 0.025)
var trim_color := Color(0.92, 0.91, 0.78)
var body_scale := 1.0

func _ready() -> void:
    _build_model()
    ball_ref = get_parent().get_node_or_null("Ball")

func _material(color: Color, roughness: float = 0.72, metallic: float = 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.metallic = metallic
    return material

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = pos
    node.scale = scale_value
    node.material_override = material
    parent.add_child(node)
    return node

func _capsule(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
    var shape := CapsuleMesh.new()
    shape.radius = radius
    shape.height = height
    return _mesh(parent, shape, pos, material)

func _sphere(parent: Node3D, radius: float, pos: Vector3, material: Material, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
    var shape := SphereMesh.new()
    shape.radius = radius
    shape.height = radius * 2.0
    return _mesh(parent, shape, pos, material, scale_value)

func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
    var shape := BoxMesh.new()
    shape.size = size
    return _mesh(parent, shape, pos, material)

func _build_model() -> void:
    visual_root = Node3D.new()
    visual_root.name = "PlayerVisual"
    visual_root.scale = Vector3(1.0, body_scale, 1.0)
    add_child(visual_root)

    var skin := _material(skin_color, 0.82)
    var hair := _material(hair_color, 0.9)
    var shirt := _material(kit_color, 0.58)
    var shorts := _material(kit_color.darkened(0.28), 0.72)
    var sock := _material(trim_color, 0.8)
    var boot := _material(Color(0.025, 0.03, 0.035), 0.42)
    var boot_trim := _material(kit_color.lightened(0.28), 0.48)
    var eye_white := _material(Color(0.96, 0.94, 0.88), 0.35)
    var eye_dark := _material(Color(0.025, 0.018, 0.012), 0.28)
    var seam := _material(kit_color.lightened(0.38), 0.62)

    torso = _capsule(visual_root, 0.295, 0.91, Vector3(0, 1.29, 0), shirt)
    _capsule(visual_root, 0.245, 0.42, Vector3(0, 0.91, 0), shorts)
    _capsule(visual_root, 0.095, 0.24, Vector3(0, 1.82, 0), skin)
    _sphere(visual_root, 0.235, Vector3(0, 2.04, 0), skin, Vector3(0.92, 1.12, 0.92))
    _sphere(visual_root, 0.235, Vector3(0, 2.17, 0.015), hair, Vector3(1.02, 0.48, 1.02))
    _sphere(visual_root, 0.105, Vector3(0, 2.11, -0.19), hair, Vector3(1.0, 0.56, 0.46))

    for side in [-1.0, 1.0]:
        _sphere(visual_root, 0.055, Vector3(side * 0.226, 2.02, 0), skin)
        _sphere(visual_root, 0.047, Vector3(side * 0.087, 2.055, -0.198), eye_white, Vector3(0.8, 0.8, 0.45))
        _sphere(visual_root, 0.023, Vector3(side * 0.087, 2.055, -0.218), eye_dark, Vector3(0.8, 0.9, 0.55))
        var brow := _box(visual_root, Vector3(0.085, 0.018, 0.025), Vector3(side * 0.087, 2.115, -0.207), hair)
        brow.rotation.z = side * -0.08

    _sphere(visual_root, 0.045, Vector3(0, 1.99, -0.224), skin, Vector3(0.72, 0.9, 0.72))
    _box(visual_root, Vector3(0.075, 0.018, 0.018), Vector3(0, 1.925, -0.216), hair)

    _capsule(visual_root, 0.305, 0.20, Vector3(0, 1.62, 0), shirt)
    _capsule(visual_root, 0.075, 0.16, Vector3(0, 1.75, 0), trim_color)
    _capsule(visual_root, 0.31, 0.055, Vector3(0, 1.49, 0), seam)

    for side in [-1.0, 1.0]:
        var sleeve := CapsuleMesh.new()
        sleeve.radius = 0.13
        sleeve.height = 0.38
        var sleeve_node := _mesh(visual_root, sleeve, Vector3(side * 0.34, 1.57, 0), shirt)
        sleeve_node.rotation.z = side * -0.72
        _sphere(visual_root, 0.045, Vector3(side * 0.375, 1.43, 0), trim_color)

    _make_arm(-1.0, skin, shirt)
    _make_arm(1.0, skin, shirt)
    _make_leg(-1.0, shorts, skin, sock, boot, boot_trim)
    _make_leg(1.0, shorts, skin, sock, boot, boot_trim)

    var back_number := Label3D.new()
    back_number.text = str(shirt_number)
    back_number.font_size = 64
    back_number.pixel_size = 0.0025
    back_number.position = Vector3(0, 1.28, 0.292)
    back_number.modulate = Color(1, 1, 1)
    back_number.outline_size = 8
    back_number.outline_modulate = kit_color.darkened(0.65)
    visual_root.add_child(back_number)

    var front_number := Label3D.new()
    front_number.text = str(shirt_number)
    front_number.font_size = 40
    front_number.pixel_size = 0.0018
    front_number.position = Vector3(0, 1.28, -0.292)
    front_number.rotation.y = PI
    front_number.modulate = Color(1, 1, 1)
    front_number.outline_size = 6
    front_number.outline_modulate = kit_color.darkened(0.65)
    visual_root.add_child(front_number)

    var collider := CollisionShape3D.new()
    var capsule_shape := CapsuleShape3D.new()
    capsule_shape.radius = 0.36
    capsule_shape.height = 1.95
    collider.shape = capsule_shape
    collider.position.y = 0.98
    add_child(collider)

func _make_arm(side: float, skin: Material, shirt: Material) -> void:
    var pivot := Node3D.new()
    pivot.position = Vector3(side * 0.36, 1.59, 0)
    visual_root.add_child(pivot)
    _capsule(pivot, 0.105, 0.48, Vector3(0, -0.23, 0), shirt)
    var elbow := Node3D.new()
    elbow.position.y = -0.45
    pivot.add_child(elbow)
    _sphere(elbow, 0.09, Vector3.ZERO, skin)
    _capsule(elbow, 0.078, 0.38, Vector3(0, -0.19, 0), skin)
    _sphere(elbow, 0.075, Vector3(0, -0.39, -0.01), skin)
    if side < 0:
        left_arm = pivot
    else:
        right_arm = pivot

func _make_leg(side: float, shorts: Material, skin: Material, sock: Material, boot: Material, boot_trim: Material) -> void:
    var hip := Node3D.new()
    hip.position = Vector3(side * 0.155, 0.78, 0)
    visual_root.add_child(hip)
    _capsule(hip, 0.145, 0.57, Vector3(0, -0.27, 0), shorts)
    var knee := Node3D.new()
    knee.position.y = -0.52
    hip.add_child(knee)
    _sphere(knee, 0.115, Vector3.ZERO, shorts)
    _capsule(knee, 0.105, 0.53, Vector3(0, -0.27, 0), sock)
    _capsule(knee, 0.108, 0.20, Vector3(0, -0.43, 0), sock)
    _box(knee, Vector3(0.205, 0.12, 0.34), Vector3(0, -0.58, -0.085), boot)
    _box(knee, Vector3(0.19, 0.035, 0.19), Vector3(0, -0.52, -0.14), boot_trim)
    for stud in range(3):
        _sphere(knee, 0.018, Vector3(-0.06 + stud * 0.06, -0.65, -0.18), boot_trim)
    if side < 0:
        left_leg = hip
        left_calf = knee
    else:
        right_leg = hip
        right_calf = knee

func _physics_process(delta: float) -> void:
    kick_cooldown = maxf(0.0, kick_cooldown - delta)
    if is_user:
        _user_control(delta)
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    move_and_slide()
    if ball_ref == null:
        ball_ref = get_parent().get_node_or_null("Ball")
    _animate_model(delta)

func _user_control(delta: float) -> void:
    var input := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    var dir := Vector3(input.x, 0, input.y).normalized()
    var current_speed := speed * (1.42 if Input.is_action_pressed("sprint") else 1.0)
    velocity.x = move_toward(velocity.x, dir.x * current_speed, 25.0 * delta)
    velocity.z = move_toward(velocity.z, dir.z * current_speed, 25.0 * delta)
    if dir.length() > 0.1:
        visual_root.rotation.y = atan2(-dir.x, -dir.z)
    if Input.is_action_just_pressed("shoot"):
        _kick(14.0)
    if Input.is_action_just_pressed("pass_ball"):
        _kick(7.5)

func _animate_model(delta: float) -> void:
    var planar_speed := Vector2(velocity.x, velocity.z).length()
    if planar_speed > 0.25:
        stride_phase += delta * (7.5 + planar_speed * 1.15)
    var stride := sin(stride_phase)
    var amount := clampf(planar_speed / speed, 0.0, 1.4)
    if left_leg:
        left_leg.rotation.x = stride * 0.58 * amount
    if right_leg:
        right_leg.rotation.x = -stride * 0.58 * amount
    if left_calf:
        left_calf.rotation.x = maxf(0.0, -stride) * 0.72 * amount
    if right_calf:
        right_calf.rotation.x = maxf(0.0, stride) * 0.72 * amount
    if left_arm:
        left_arm.rotation.x = -stride * 0.42 * amount
        left_arm.rotation.z = -0.08
    if right_arm:
        right_arm.rotation.x = stride * 0.42 * amount
        right_arm.rotation.z = 0.08
    if torso:
        torso.scale.y = 1.0 + sin(stride_phase * 2.0) * 0.012 * amount

func _kick(power: float) -> void:
    if kick_cooldown > 0.0:
        return
    var ball := get_parent().get_node_or_null("Ball") as RigidBody3D
    if ball and global_position.distance_to(ball.global_position) < 2.0:
        var direction := -visual_root.global_transform.basis.z
        ball.apply_central_impulse((direction.normalized() + Vector3.UP * 0.18) * power)
        kick_cooldown = 0.38

func ai_move(target: Vector3, delta: float, home: bool) -> void:
    var lane := signf(global_position.x) * 1.8
    var destination := target + Vector3(lane, 0, 2.2 if home else -2.2)
    var direction := destination - global_position
    direction.y = 0
    if direction.length() > 1.15:
        var desired := direction.normalized() * speed * 0.64
        velocity.x = move_toward(velocity.x, desired.x, 12.0 * delta)
        velocity.z = move_toward(velocity.z, desired.z, 12.0 * delta)
        visual_root.rotation.y = atan2(-direction.x, -direction.z)
    else:
        velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)
    if global_position.distance_to(target) < 1.7:
        _ai_kick(home)

func _ai_kick(home: bool) -> void:
    if kick_cooldown > 0.0:
        return
    var ball := get_parent().get_node_or_null("Ball") as RigidBody3D
    if ball and global_position.distance_to(ball.global_position) < 1.85:
        var direction := Vector3(0, 0, -1 if home else 1)
        ball.apply_central_impulse((direction + Vector3.UP * 0.12) * 5.5)
        kick_cooldown = 1.0
