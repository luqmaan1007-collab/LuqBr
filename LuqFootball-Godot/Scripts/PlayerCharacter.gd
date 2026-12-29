extends CharacterBody3D

const PLAYER_MODEL_PATH := "res://Assets/player.glb"

var team_color := Color(0.08, 0.25, 0.95)
var role := "outfield"
var move_amount := 0.0
var sprinting := false
var kick_time := 0.0
var model_instance: Node3D
var player_skeleton: Skeleton3D
var animation_player: AnimationPlayer
var animation_tree: AnimationTree
var state_playback: AnimationNodeStateMachinePlayback
var animation_states: Array[StringName] = []
var idle_state: StringName = &""
var run_state: StringName = &""
var kick_state: StringName = &""
var current_state: StringName = &""
var appearance_seed := 0

func configure(color: Color, player_role: String = "outfield") -> void:
    team_color = color
    role = player_role
    if is_inside_tree():
        _apply_player_appearance()

func _ready() -> void:
    appearance_seed = absi(String(name).hash())
    _load_rigged_model()

func _load_rigged_model() -> void:
    var packed_model := load(PLAYER_MODEL_PATH) as PackedScene
    if packed_model == null:
        push_error("LuqFootball: required rigged player model is missing: " + PLAYER_MODEL_PATH)
        return
    model_instance = packed_model.instantiate() as Node3D
    if model_instance == null:
        push_error("LuqFootball: player.glb root is not a Node3D scene.")
        return
    model_instance.name = "RiggedFootballer"
    model_instance.position = Vector3(0.0, -1.0, 0.0)
    var stature := 0.97 + float(appearance_seed % 7) * 0.01
    model_instance.scale = Vector3(stature, stature, stature)
    add_child(model_instance)
    animation_player = _find_animation_player(model_instance)
    player_skeleton = _find_skeleton(model_instance)
    if animation_player == null:
        animation_player = AnimationPlayer.new()
        animation_player.name = "PlayerAnimationPlayer"
        animation_player.root_node = NodePath("..")
        model_instance.add_child(animation_player)
    _apply_player_appearance()
    _build_animation_tree()

func _find_animation_player(root: Node) -> AnimationPlayer:
    if root is AnimationPlayer:
        return root as AnimationPlayer
    for child in root.get_children():
        var found := _find_animation_player(child)
        if found != null:
            return found
    return null

func _find_skeleton(root: Node) -> Skeleton3D:
    if root is Skeleton3D:
        return root as Skeleton3D
    for child in root.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null

func _apply_player_appearance() -> void:
    if model_instance == null:
        return
    var kit_color := Color(0.96, 0.64, 0.08) if role == "goalkeeper" else team_color
    var skin_palette: Array[Color] = [
        Color(0.92, 0.72, 0.57),
        Color(0.76, 0.54, 0.39),
        Color(0.57, 0.36, 0.25),
        Color(0.38, 0.24, 0.18),
        Color(0.68, 0.46, 0.32)
    ]
    var hair_palette: Array[Color] = [
        Color(0.055, 0.045, 0.04),
        Color(0.19, 0.10, 0.055),
        Color(0.36, 0.20, 0.10),
        Color(0.58, 0.42, 0.24),
        Color(0.12, 0.13, 0.15)
    ]
    var skin_color := skin_palette[appearance_seed % skin_palette.size()]
    var hair_color := hair_palette[(appearance_seed / 3) % hair_palette.size()]
    _recolor_meshes(model_instance, kit_color, skin_color, hair_color)

func _recolor_meshes(root: Node, kit_color: Color, skin_color: Color, hair_color: Color) -> void:
    if root is MeshInstance3D:
        var mesh_instance := root as MeshInstance3D
        for surface_index in range(mesh_instance.get_surface_override_material_count()):
            var surface_material := mesh_instance.get_surface_override_material(surface_index)
            if surface_material == null:
                surface_material = mesh_instance.mesh.surface_get_material(surface_index) if mesh_instance.mesh != null else null
            if surface_material == null:
                continue
            var material_name := (surface_material.resource_name + " " + mesh_instance.name).to_lower()
            var replacement := surface_material.duplicate() as StandardMaterial3D
            if replacement == null:
                continue
            if material_name.contains("kit") or material_name.contains("shirt") or material_name.contains("jersey") or material_name.contains("uniform") or material_name.contains("cloth"):
                replacement.albedo_color = kit_color
                mesh_instance.set_surface_override_material(surface_index, replacement)
            elif material_name.contains("skin") or material_name.contains("face") or material_name.contains("body"):
                replacement.albedo_color = skin_color
                mesh_instance.set_surface_override_material(surface_index, replacement)
            elif material_name.contains("hair") or material_name.contains("brow") or material_name.contains("beard"):
                replacement.albedo_color = hair_color
                mesh_instance.set_surface_override_material(surface_index, replacement)
    for child in root.get_children():
        _recolor_meshes(child, kit_color, skin_color, hair_color)

func _find_animation_clip(terms: PackedStringArray) -> StringName:
    if animation_player == null:
        return &""
    for term in terms:
        for clip_name in animation_player.get_animation_list():
            if clip_name.to_lower().contains(term):
                return StringName(clip_name)
    return &""

func _build_animation_tree() -> void:
    if animation_player == null:
        push_warning("LuqFootball: player.glb has no AnimationPlayer; rigged model will use its imported bind pose.")
        return
    var clips := animation_player.get_animation_list()
    if clips.is_empty():
        _create_procedural_animations()
        clips = animation_player.get_animation_list()
    if clips.is_empty():
        push_warning("LuqFootball: player.glb has no usable animation clips or recognized humanoid bones.")
        return
    var idle_clip := _find_animation_clip(PackedStringArray(["idle", "stand", "rest"]))
    var run_clip := _find_animation_clip(PackedStringArray(["run", "jog", "sprint", "walk"]))
    var kick_clip := _find_animation_clip(PackedStringArray(["kick", "shoot", "pass"]))
    if idle_clip == &"":
        idle_clip = StringName(clips[0])
    if run_clip == &"":
        run_clip = idle_clip
    idle_state = &"idle"
    run_state = &"run"
    kick_state = &"kick" if kick_clip != &"" else &""
    var state_machine := AnimationNodeStateMachine.new()
    var idle_node := AnimationNodeAnimation.new()
    idle_node.animation = idle_clip
    state_machine.add_node(idle_state, idle_node, Vector2(0, 0))
    animation_states.append(idle_state)
    if run_clip != idle_clip:
        var run_node := AnimationNodeAnimation.new()
        run_node.animation = run_clip
        state_machine.add_node(run_state, run_node, Vector2(220, 0))
        animation_states.append(run_state)
        _add_animation_transition(state_machine, idle_state, run_state)
        _add_animation_transition(state_machine, run_state, idle_state)
    else:
        run_state = idle_state
    if kick_clip != &"" and kick_clip != idle_clip and kick_clip != run_clip:
        var kick_node := AnimationNodeAnimation.new()
        kick_node.animation = kick_clip
        state_machine.add_node(kick_state, kick_node, Vector2(110, 150))
        animation_states.append(kick_state)
        _add_animation_transition(state_machine, idle_state, kick_state)
        _add_animation_transition(state_machine, run_state, kick_state)
        _add_animation_transition(state_machine, kick_state, idle_state)
    else:
        kick_state = &""
    animation_tree = AnimationTree.new()
    animation_tree.name = "PlayerAnimationTree"
    animation_tree.tree_root = state_machine
    model_instance.add_child(animation_tree)
    animation_tree.root_node = NodePath("..")
    animation_tree.anim_player = animation_tree.get_path_to(animation_player)
    animation_tree.active = true
    state_playback = animation_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
    if state_playback != null:
        state_playback.start(idle_state)
        current_state = idle_state

func _create_procedural_animations() -> void:
    if player_skeleton == null or player_skeleton.get_bone_count() == 0:
        push_warning("LuqFootball: player.glb contains no Skeleton3D for procedural animation.")
        return
    var library: AnimationLibrary
    if animation_player.has_animation_library(""):
        library = animation_player.get_animation_library("")
    else:
        library = AnimationLibrary.new()
        animation_player.add_animation_library("", library)
    var idle := _make_procedural_animation("idle", 1.6, "idle")
    var run := _make_procedural_animation("run", 0.82, "run")
    var kick := _make_procedural_animation("kick", 0.68, "kick")
    if idle.get_track_count() > 0:
        library.add_animation("idle", idle)
    if run.get_track_count() > 0:
        library.add_animation("run", run)
    if kick.get_track_count() > 0:
        library.add_animation("kick", kick)

func _make_procedural_animation(animation_name: String, duration: float, style: String) -> Animation:
    var animation := Animation.new()
    animation.resource_name = animation_name
    animation.length = duration
    animation.loop_mode = Animation.LOOP_NONE if style == "kick" else Animation.LOOP_LINEAR
    animation.step = 1.0 / 30.0
    var left_upper := _find_bone_index("left", "upper_leg")
    var right_upper := _find_bone_index("right", "upper_leg")
    var left_lower := _find_bone_index("left", "lower_leg")
    var right_lower := _find_bone_index("right", "lower_leg")
    var left_arm_index := _find_bone_index("left", "upper_arm")
    var right_arm_index := _find_bone_index("right", "upper_arm")
    var spine_index := _find_bone_index("", "spine")
    if style == "idle":
        _add_bone_rotation_track(animation, spine_index, Vector3.RIGHT, PackedFloat32Array([0.0, -0.025, 0.0, 0.025, 0.0]), duration)
    elif style == "run":
        _add_bone_rotation_track(animation, left_upper, Vector3.RIGHT, PackedFloat32Array([0.0, 0.62, 0.0, -0.62, 0.0]), duration)
        _add_bone_rotation_track(animation, right_upper, Vector3.RIGHT, PackedFloat32Array([0.0, -0.62, 0.0, 0.62, 0.0]), duration)
        _add_bone_rotation_track(animation, left_lower, Vector3.RIGHT, PackedFloat32Array([0.12, 0.42, 0.12, 0.02, 0.12]), duration)
        _add_bone_rotation_track(animation, right_lower, Vector3.RIGHT, PackedFloat32Array([0.12, 0.02, 0.12, 0.42, 0.12]), duration)
        _add_bone_rotation_track(animation, left_arm_index, Vector3.RIGHT, PackedFloat32Array([0.0, -0.35, 0.0, 0.35, 0.0]), duration)
        _add_bone_rotation_track(animation, right_arm_index, Vector3.RIGHT, PackedFloat32Array([0.0, 0.35, 0.0, -0.35, 0.0]), duration)
    elif style == "kick":
        _add_bone_rotation_track(animation, right_upper, Vector3.RIGHT, PackedFloat32Array([0.0, -0.25, -1.05, -0.72, 0.0]), duration)
        _add_bone_rotation_track(animation, right_lower, Vector3.RIGHT, PackedFloat32Array([0.0, 0.12, 0.82, 0.38, 0.0]), duration)
        _add_bone_rotation_track(animation, left_upper, Vector3.RIGHT, PackedFloat32Array([0.0, 0.12, 0.18, 0.08, 0.0]), duration)
        _add_bone_rotation_track(animation, left_arm_index, Vector3.RIGHT, PackedFloat32Array([0.0, -0.18, -0.28, 0.12, 0.0]), duration)
        _add_bone_rotation_track(animation, right_arm_index, Vector3.RIGHT, PackedFloat32Array([0.0, 0.18, 0.25, -0.12, 0.0]), duration)
    return animation

func _find_bone_index(side: String, part: String) -> int:
    if player_skeleton == null:
        return -1
    for bone_index in range(player_skeleton.get_bone_count()):
        var bone_name := player_skeleton.get_bone_name(bone_index).to_lower()
        var compact := bone_name.replace("_", "").replace(".", "").replace("-", "").replace(" ", "")
        var side_match := side.is_empty() or compact.contains(side) or (side == "left" and compact.begins_with("l")) or (side == "right" and compact.begins_with("r"))
        var part_match := false
        if part == "upper_leg":
            part_match = compact.contains("upperleg") or compact.contains("thigh") or compact.contains("upleg")
        elif part == "lower_leg":
            part_match = compact.contains("lowerleg") or compact.contains("shin") or compact.contains("calf")
        elif part == "upper_arm":
            part_match = compact.contains("upperarm") or compact.contains("armupper") or compact.contains("bicep")
        elif part == "spine":
            part_match = compact.contains("spine") or compact.contains("chest") or compact.contains("torso")
        if side_match and part_match:
            return bone_index
    return -1

func _add_bone_rotation_track(animation: Animation, bone_index: int, axis: Vector3, angles: PackedFloat32Array, duration: float) -> void:
    if bone_index < 0 or player_skeleton == null:
        return
    var bone_name := player_skeleton.get_bone_name(bone_index)
    var skeleton_path := model_instance.get_path_to(player_skeleton)
    var track_path := NodePath("%s:%s" % [String(skeleton_path), String(bone_name)])
    var track_index := animation.add_track(Animation.TYPE_ROTATION_3D)
    animation.track_set_path(track_index, track_path)
    animation.track_set_interpolation_type(track_index, Animation.INTERPOLATION_CUBIC)
    var rest_rotation := player_skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
    var key_count := mini(angles.size(), 5)
    for key_index in range(key_count):
        var time := duration * float(key_index) / float(key_count - 1)
        var rotation := rest_rotation * Quaternion(axis, angles[key_index])
        animation.rotation_track_insert_key(track_index, time, rotation)

func _add_animation_transition(machine: AnimationNodeStateMachine, from_state: StringName, to_state: StringName) -> void:
    var transition := AnimationNodeStateMachineTransition.new()
    transition.xfade_time = 0.18
    transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
    machine.add_transition(from_state, to_state, transition)

func set_motion(speed_ratio: float, is_sprinting: bool) -> void:
    move_amount = clampf(speed_ratio, 0.0, 1.0)
    sprinting = is_sprinting
    if kick_time <= 0.0:
        _travel_to(run_state if move_amount > 0.12 else idle_state)

func play_kick() -> void:
    kick_time = 0.55
    if kick_state != &"":
        _travel_to(kick_state)

func _travel_to(state_name: StringName) -> void:
    if state_playback == null or state_name == &"" or not animation_states.has(state_name) or current_state == state_name:
        return
    state_playback.travel(state_name)
    current_state = state_name

func _process(delta: float) -> void:
    if kick_time > 0.0:
        kick_time = maxf(0.0, kick_time - delta)
        if kick_time <= 0.0:
            _travel_to(run_state if move_amount > 0.12 else idle_state)
