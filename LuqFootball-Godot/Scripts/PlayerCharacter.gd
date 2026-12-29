extends CharacterBody3D

const PLAYER_MODEL := "res://Assets/player.glb"

var model_root: Node3D
var skeleton: Skeleton3D
var elapsed := 0.0
var move_amount := 0.0
var sprinting := false
var kick_time := 0.0
var team_color := Color(0.08, 0.25, 0.95)
var bone_ids := {}
var rest_rotations := {}

func configure(color: Color) -> void:
    team_color = color
    if is_inside_tree() and model_root != null:
        _apply_team_colors()

func _ready() -> void:
    _build_model()

func _build_model() -> void:
    var packed := load(PLAYER_MODEL) as PackedScene
    if packed == null:
        push_warning("Realistic footballer asset missing; using no model.")
        return
    model_root = packed.instantiate() as Node3D
    if model_root == null:
        return
    model_root.name = "RealisticFootballer"
    model_root.position.y = -1.0
    add_child(model_root)
    skeleton = _find_skeleton(model_root)
    if skeleton != null:
        for bone_name in ["left_thigh", "left_knee", "left_ankle", "right_thigh", "right_knee", "right_ankle", "left_shoulder", "left_elbow", "right_shoulder", "right_elbow", "middle", "body"]:
            var index := skeleton.find_bone(bone_name)
            if index >= 0:
                bone_ids[bone_name] = index
                rest_rotations[bone_name] = skeleton.get_bone_pose_rotation(index)
    _apply_team_colors()

func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null

func _apply_team_colors() -> void:
    if model_root == null:
        return
    for node in model_root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        for surface in range(mesh_instance.mesh.get_surface_count()):
            var material := mesh_instance.get_active_material(surface)
            if material is StandardMaterial3D:
                var material_name := material.resource_name.to_lower()
                if material_name.contains("kit") or material_name.contains("shirt") or material_name.contains("short"):
                    var replacement := material.duplicate() as StandardMaterial3D
                    replacement.albedo_color = team_color
                    mesh_instance.set_surface_override_material(surface, replacement)

func set_motion(speed_ratio: float, is_sprinting: bool) -> void:
    move_amount = clampf(speed_ratio, 0.0, 1.0)
    sprinting = is_sprinting

func play_kick() -> void:
    kick_time = 0.42

func _process(delta: float) -> void:
    if skeleton == null:
        return
    elapsed += delta
    kick_time = maxf(0.0, kick_time - delta)
    var frequency := 10.0 if sprinting else 7.0
    var stride := sin(elapsed * frequency) * move_amount
    var knee_left := maxf(0.0, sin(elapsed * frequency + 0.7)) * move_amount * 0.7
    var knee_right := maxf(0.0, sin(elapsed * frequency + PI + 0.7)) * move_amount * 0.7
    _pose("left_thigh", Vector3.RIGHT, stride * 0.78)
    _pose("right_thigh", Vector3.RIGHT, -stride * 0.78)
    _pose("left_knee", Vector3.RIGHT, knee_left)
    _pose("right_knee", Vector3.RIGHT, knee_right)
    _pose("left_shoulder", Vector3.RIGHT, -stride * 0.38)
    _pose("right_shoulder", Vector3.RIGHT, stride * 0.38)
    _pose("left_elbow", Vector3.RIGHT, -0.12 - move_amount * 0.12)
    _pose("right_elbow", Vector3.RIGHT, -0.12 - move_amount * 0.12)
    if kick_time > 0.0:
        var kick_weight := sin((0.42 - kick_time) / 0.42 * PI)
        _pose("right_thigh", Vector3.RIGHT, -1.25 * kick_weight)
        _pose("left_shoulder", Vector3.RIGHT, 0.45 * kick_weight)
        _pose("right_shoulder", Vector3.RIGHT, -0.35 * kick_weight)

func _pose(bone_name: String, axis: Vector3, angle: float) -> void:
    if not bone_ids.has(bone_name):
        return
    var index: int = bone_ids[bone_name]
    var base: Quaternion = rest_rotations[bone_name]
    skeleton.set_bone_pose_rotation(index, base * Quaternion(axis, angle))
