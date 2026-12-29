extends Node3D

const FIELD_LENGTH := 104.0
const FIELD_WIDTH := 68.0
const PLAYER_SPEED := 8.0
const SPRINT_SPEED := 12.5
const TacticalAI = preload("res://Scripts/FootballTacticalAI.gd")

var home_score := 0
var away_score := 0
var match_time := 0.0
var match_running := true
var sprinting := false
var player: CharacterBody3D
var opponent: CharacterBody3D
var ball: RigidBody3D
var score_label: Label
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var joystick_finger := -1
var home_player: CharacterBody3D
var away_player: CharacterBody3D
var network_status_label: Label
var host_ip_input: LineEdit
var snapshot_clock := 0.0
var state_clock := 0.0
var local_player_id := 1
var ball_action_cooldown := 0.0
var ai_difficulty := 1.0
var joystick_base: Panel
var joystick_knob: Panel
var hud_layer: CanvasLayer
var menu_layer: CanvasLayer
var match_camera: Camera3D
var commentator_enabled := true
var commentator_language := "en"
var commentary_cooldown := 0.0
var world_ready := false
var matchmaking_active := false
var matchmaking_elapsed := 0.0
var matchmaking_banner: Label
var match_event_banner: Label
var event_banner_time := 0.0
var home_team_name := "LUQ FC"
var away_team_name := "NORTHBRIDGE FC"
var league_name := "LUQ PREMIER LEAGUE"
var match_duration_seconds := 300.0
var kickoff_countdown := 0.0
var kickoff_active := false
var replay_frames: Array[Dictionary] = []
var replay_active := false
var replay_elapsed := 0.0
var replay_camera_origin := Vector3.ZERO
var replay_camera_target := Vector3.ZERO

var world_building := false
var tactical_ai = TacticalAI.new()
var home_formation := "4-3-3"
var away_formation := "4-3-3"
var startup_status_label: Label
var network_signals_connected := false

func _ready() -> void:
    match_running = false
    _build_main_menu()
    startup_status_label = Label.new()
    startup_status_label.name = "StartupStatus"
    startup_status_label.anchor_left = 0.18
    startup_status_label.anchor_right = 0.82
    startup_status_label.anchor_top = 0.88
    startup_status_label.anchor_bottom = 0.96
    startup_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    startup_status_label.add_theme_font_size_override("font_size", 17)
    startup_status_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.72))
    startup_status_label.visible = false
    menu_layer.add_child(startup_status_label)

func _ensure_world_ready() -> bool:
    if world_ready:
        return true
    if world_building:
        return false
    world_building = true
    if is_instance_valid(startup_status_label):
        startup_status_label.text = "PREPARING STADIUM — PLEASE WAIT"
        startup_status_label.visible = true
    await get_tree().process_frame
    await _build_world()
    world_ready = true
    _build_hud()
    _reset_positions()
    ball.freeze = true
    hud_layer.visible = false
    if not network_signals_connected:
        NetworkSession.status_changed.connect(_on_network_status)
        multiplayer.connected_to_server.connect(_on_network_connected)
        multiplayer.peer_connected.connect(_on_network_peer_connected)
        multiplayer.server_disconnected.connect(_on_network_disconnected)
        network_signals_connected = true
    world_building = false
    if is_instance_valid(startup_status_label):
        startup_status_label.visible = false
    return true

func _physics_process(delta: float) -> void:
    if replay_active:
        _update_replay(delta)
        return
    if not match_running:
        return
    if kickoff_active:
        kickoff_countdown = maxf(0.0, kickoff_countdown - delta)
        if is_instance_valid(match_event_banner):
            match_event_banner.text = "KICK OFF  •  " + str(ceili(kickoff_countdown))
            match_event_banner.visible = true
        if kickoff_countdown <= 0.0:
            kickoff_active = false
            if is_instance_valid(match_event_banner):
                match_event_banner.visible = false
            ball.freeze = false
        return
    commentary_cooldown = maxf(0.0, commentary_cooldown - delta)
    if event_banner_time > 0.0:
        event_banner_time = maxf(0.0, event_banner_time - delta)
        if event_banner_time == 0.0 and is_instance_valid(match_event_banner):
            match_event_banner.visible = false
    match_time += delta
    if match_time >= match_duration_seconds:
        match_time = match_duration_seconds
        match_running = false
        if is_instance_valid(ball):
            ball.freeze = true
        _show_match_event("FULL TIME")
        return
    _record_replay_frame()
    _move_player(delta)
    _move_team_ai(delta)
    ball_action_cooldown = maxf(0.0, ball_action_cooldown - delta)
    if NetworkSession.is_online():
        if NetworkSession.is_host():
            _broadcast_snapshot(delta)
            _check_goal()
        else:
            _send_client_state(delta)
    else:
        _check_goal()

func _process(delta: float) -> void:
    _update_match_camera(delta)
    if is_instance_valid(score_label):
        var total := int(match_time)
        var remaining := maxi(0, int(match_duration_seconds) - total)
        score_label.text = "%s   %d  -  %d   %s" % [home_team_name, home_score, away_score, away_team_name]
        var clock := hud_layer.find_child("MatchClock", true, false) as Label
        if clock != null:
            clock.text = "%02d:%02d" % [remaining / 60, remaining % 60]

func _build_world() -> void:
    await get_tree().process_frame
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52, -28, 0)
    sun.light_energy = 1.55
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 120.0
    add_child(sun)

    match_camera = Camera3D.new()
    match_camera.position = Vector3(-15, 11, 19)
    match_camera.current = true
    match_camera.fov = 64
    match_camera.near = 0.08
    match_camera.far = 220.0
    add_child(match_camera)
    match_camera.look_at(Vector3(0, 1, 0), Vector3.UP)

    var world_environment := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.25, 0.42)
    sky_material.sky_horizon_color = Color(0.62, 0.72, 0.82)
    sky_material.ground_bottom_color = Color(0.08, 0.11, 0.08)
    sky_material.ground_horizon_color = Color(0.32, 0.39, 0.3)
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    environment.ambient_light_energy = 0.72
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.55, 0.66, 0.72)
    environment.fog_density = 0.0015
    world_environment.environment = environment
    add_child(world_environment)

    _make_box("Pitch", Vector3(0, -0.3, 0), Vector3(FIELD_LENGTH, 0.6, FIELD_WIDTH), Color(0.045, 0.24, 0.075))
    for stripe in range(8):
        var z := -FIELD_WIDTH / 2.0 + (stripe + 0.5) * FIELD_WIDTH / 8.0
        if stripe % 2 == 0:
            _make_box("GrassStripe", Vector3(0, 0.012, z), Vector3(FIELD_LENGTH, 0.025, FIELD_WIDTH / 8.0), Color(0.09, 0.40, 0.16))
    _build_pitch_markings()
    await get_tree().process_frame
    await _build_stadium()
    await get_tree().process_frame
    _make_goal(-1)
    _make_goal(1)
    await get_tree().process_frame

    var home_slots: Array = TacticalAI.FORMATIONS[home_formation]
    var away_slots: Array = TacticalAI.FORMATIONS[away_formation]
    home_player = _make_player("HomePlayer", home_slots[9], Color(0.08, 0.25, 0.95), true, "outfield", 9)
    away_player = _make_player("AwayPlayer", away_slots[9] * Vector3(-1, 1, -1), Color(0.9, 0.08, 0.07), false, "outfield", 9)
    player = home_player
    opponent = away_player
    for i in range(10):
        var slot := i if i < 9 else 10
        var role := "goalkeeper" if slot == 0 else "outfield"
        var home_pos: Vector3 = home_slots[slot]
        var away_pos: Vector3 = away_slots[slot] * Vector3(-1, 1, -1)
        _make_player("HomeSlot%d" % slot, home_pos, Color(0.08, 0.25, 0.95), false, role, slot)
        _make_player("AwaySlot%d" % slot, away_pos, Color(0.9, 0.08, 0.07), false, role, slot)

    ball = RigidBody3D.new()
    ball.name = "Football"
    ball.position = Vector3(0, 0.13, 0)
    ball.mass = 0.43
    ball.linear_damp = 0.12
    ball.angular_damp = 0.08
    var ball_scene := load("res://Assets/ball.glb") as PackedScene
    if ball_scene != null:
        var ball_visual := ball_scene.instantiate() as Node3D
        ball_visual.scale = Vector3.ONE
        ball.add_child(ball_visual)
    else:
        var ball_mesh := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 0.12
        sphere.height = 0.24
        ball_mesh.mesh = sphere
        ball_mesh.material_override = _material(Color.WHITE)
        ball.add_child(ball_mesh)
    var ball_shape := CollisionShape3D.new()
    var sphere_shape := SphereShape3D.new()
    sphere_shape.radius = 0.12
    ball_shape.shape = sphere_shape
    ball.add_child(ball_shape)
    add_child(ball)


func _update_match_camera(delta: float) -> void:
    if not is_instance_valid(match_camera):
        return
    var target := Vector3(0, 0.8, 0)
    var desired := Vector3(-8.0, 17.0, 25.0)
    if replay_active:
        target = replay_camera_target
        desired = replay_camera_origin
    elif match_running and is_instance_valid(player) and is_instance_valid(ball):
        var ball_focus := player.global_position.lerp(ball.global_position, 0.42)
        target = ball_focus + Vector3.UP * 0.35
        desired = ball_focus + Vector3(0.0, 10.0, 16.0)
    var blend := 1.0 - exp(-3.2 * delta)
    match_camera.global_position = match_camera.global_position.lerp(desired, blend)
    match_camera.look_at(target, Vector3.UP)

func _build_pitch_markings() -> void:
    var white := Color(0.91, 0.94, 0.88)
    _line("TouchlineNorth", Vector3(0, 0.035, -FIELD_WIDTH / 2.0), Vector3(FIELD_LENGTH, 0.035, 0.12), white)
    _line("TouchlineSouth", Vector3(0, 0.035, FIELD_WIDTH / 2.0), Vector3(FIELD_LENGTH, 0.035, 0.12), white)
    _line("GoalLineWest", Vector3(-FIELD_LENGTH / 2.0, 0.035, 0), Vector3(0.12, 0.035, FIELD_WIDTH), white)
    _line("GoalLineEast", Vector3(FIELD_LENGTH / 2.0, 0.035, 0), Vector3(0.12, 0.035, FIELD_WIDTH), white)
    _line("HalfwayLine", Vector3(0, 0.04, 0), Vector3(0.12, 0.04, FIELD_WIDTH), white)
    _circle_lines("CenterCircle", Vector3(0, 0.045, 0), 9.15, 64, white, 0.11)
    _circle_lines("CenterSpotRing", Vector3(0, 0.05, 0), 0.22, 20, white, 0.08)
    for side in [-1.0, 1.0]:
        var penalty_x: float = float(side) * (FIELD_LENGTH / 2.0 - 16.5)
        var six_x: float = float(side) * (FIELD_LENGTH / 2.0 - 5.5)
        _line("PenaltyBoxSideA", Vector3(side * (FIELD_LENGTH / 2.0 - 8.25), 0.04, -20.16), Vector3(16.5, 0.04, 0.11), white)
        _line("PenaltyBoxSideB", Vector3(side * (FIELD_LENGTH / 2.0 - 8.25), 0.04, 20.16), Vector3(16.5, 0.04, 0.11), white)
        _line("PenaltyBoxFront", Vector3(side * (FIELD_LENGTH / 2.0 - 16.5), 0.04, 0), Vector3(0.11, 0.04, 40.32), white)
        _line("GoalAreaSideA", Vector3(side * (FIELD_LENGTH / 2.0 - 2.75), 0.045, -9.16), Vector3(5.5, 0.045, 0.1), white)
        _line("GoalAreaSideB", Vector3(side * (FIELD_LENGTH / 2.0 - 2.75), 0.045, 9.16), Vector3(5.5, 0.045, 0.1), white)
        _line("GoalAreaFront", Vector3(side * (FIELD_LENGTH / 2.0 - 5.5), 0.045, 0), Vector3(0.1, 0.045, 18.32), white)
        _circle_lines("PenaltySpot", Vector3(side * (FIELD_LENGTH / 2.0 - 11.0), 0.05, 0), 0.18, 16, white, 0.08)
        _circle_arc("PenaltyArc", Vector3(side * (FIELD_LENGTH / 2.0 - 11.0), 0.05, 0), 9.15, 24, white, 0.1, -0.82 if side < 0 else PI - 0.82, 0.82 if side < 0 else PI + 0.82)
    for corner_x in [-FIELD_LENGTH / 2.0, FIELD_LENGTH / 2.0]:
        for corner_z in [-FIELD_WIDTH / 2.0, FIELD_WIDTH / 2.0]:
            var corner_start := 0.0 if corner_x < 0.0 and corner_z < 0.0 else PI * 0.5 if corner_x > 0.0 and corner_z < 0.0 else PI if corner_x > 0.0 else PI * 1.5
            _circle_arc("CornerArc", Vector3(corner_x, 0.05, corner_z), 1.0, 12, white, 0.08, corner_start, corner_start + PI / 2.0)

func _line(label: String, center: Vector3, size: Vector3, color: Color) -> void:
    var mesh := MeshInstance3D.new()
    mesh.name = label
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    mesh.position = center
    mesh.material_override = _material(color)
    add_child(mesh)

func _circle_lines(label: String, center: Vector3, radius: float, segments: int, color: Color, width: float) -> void:
    _circle_arc(label, center, radius, segments, color, width, 0.0, TAU)

func _circle_arc(label: String, center: Vector3, radius: float, segments: int, color: Color, width: float, start_angle: float, end_angle: float) -> void:
    for i in range(maxi(2, segments)):
        var a0 := start_angle + (end_angle - start_angle) * float(i) / float(segments)
        var a1 := start_angle + (end_angle - start_angle) * float(i + 1) / float(segments)
        var p0 := Vector3(center.x + cos(a0) * radius, center.y, center.z + sin(a0) * radius)
        var p1 := Vector3(center.x + cos(a1) * radius, center.y, center.z + sin(a1) * radius)
        var segment := MeshInstance3D.new()
        segment.name = label
        var box := BoxMesh.new()
        box.size = Vector3(p0.distance_to(p1) + width, width, width)
        segment.mesh = box
        segment.position = (p0 + p1) * 0.5
        segment.rotation.y = -atan2(p1.z - p0.z, p1.x - p0.x)
        segment.material_override = _material(color)
        add_child(segment)

func _build_stadium() -> void:
    await get_tree().process_frame
    var concrete := Color(0.075, 0.095, 0.12)
    var seat_a := Color(0.08, 0.18, 0.28)
    var seat_b := Color(0.12, 0.24, 0.34)
    for side in [-1.0, 1.0]:
        _make_box("LowerStand", Vector3(0, 3.2, side * 39.5), Vector3(116, 6.4, 5), concrete)
        for row in range(9):
            _make_box("StadiumSeatTier", Vector3(0, 1.2 + row * 0.48, side * (37.2 + row * 0.72)), Vector3(112, 0.42, 0.62), seat_a if row % 2 == 0 else seat_b)
        _make_box("UpperStandRoof", Vector3(0, 9.4, side * 46.5), Vector3(118, 0.7, 7.5), Color(0.055, 0.07, 0.09))
        for x in [-48.0, 48.0]:
            _make_box("RoofSupport", Vector3(x, 6.2, side * 43.5), Vector3(0.55, 12.4, 0.55), Color(0.18, 0.2, 0.22))
        for x in range(-5, 6):
            var floodlight := OmniLight3D.new()
            floodlight.position = Vector3(float(x) * 9.0, 10.0, side * 42.0)
            floodlight.light_color = Color(0.78, 0.86, 1.0)
            floodlight.light_energy = 1.2
            floodlight.omni_range = 22.0
            add_child(floodlight)
    await get_tree().process_frame
    for end in [-1.0, 1.0]:
        _make_box("EndStand", Vector3(end * 55.5, 4.2, 0), Vector3(5, 8.4, 78), concrete)
        for row in range(8):
            _make_box("EndSeatTier", Vector3(end * (53.2 + row * 0.5), 1.0 + row * 0.72, 0), Vector3(0.55, 0.42, 74), seat_b if row % 2 == 0 else seat_a)

func _make_player(label: String, pos: Vector3, color: Color, controllable := true, role := "outfield", formation_slot := 9) -> CharacterBody3D:
    var body := CharacterBody3D.new()
    body.name = label
    body.position = pos
    body.set_script(load("res://Scripts/PlayerCharacter.gd"))
    body.set("team_color", color)
    body.set("role", role)
    var shape := CollisionShape3D.new()
    var capsule_shape := CapsuleShape3D.new()
    capsule_shape.radius = 0.52
    capsule_shape.height = 2.0
    shape.shape = capsule_shape
    body.add_child(shape)
    body.set_meta("controllable", controllable)
    body.set_meta("home_team", label.begins_with("Home"))
    body.set_meta("role", role)
    body.set_meta("formation_slot", formation_slot)
    body.set_meta("ai_action_cooldown", 0.0)
    body.set_meta("spawn_position", pos)
    body.add_to_group("footballers")
    add_child(body)
    return body

func _make_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    if label == "Pitch":
        var grass_shader := load("res://Assets/Shaders/pitch_grass.gdshader") as Shader
        if grass_shader != null:
            var grass_material := ShaderMaterial.new()
            grass_material.shader = grass_shader
            mesh.material_override = grass_material
        else:
            mesh.material_override = _material(color)
    else:
        mesh.material_override = _material(color)
    body.add_child(mesh)
    var shape := CollisionShape3D.new()
    var box_shape := BoxShape3D.new()
    box_shape.size = size
    shape.shape = box_shape
    body.add_child(shape)
    add_child(body)

func _make_cylinder(label: String, pos: Vector3, radius: float, height: float, color: Color) -> void:
    var mesh := MeshInstance3D.new()
    mesh.name = label
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = radius
    cylinder.bottom_radius = radius
    cylinder.height = height
    mesh.mesh = cylinder
    mesh.position = pos
    mesh.material_override = _material(color)
    add_child(mesh)

func _make_goal(side: int) -> void:
    var x := side * 52.0
    for z in [-3.66, 3.66]:
        _make_box("GoalPost", Vector3(x, 1.22, z), Vector3(0.18, 2.44, 0.18), Color(0.96, 0.97, 0.95))
    _make_box("GoalBar", Vector3(x, 2.44, 0), Vector3(0.18, 0.18, 7.32), Color(0.96, 0.97, 0.95))
    _make_box("GoalNetBack", Vector3(x + side * 2.5, 1.22, 0), Vector3(0.08, 2.44, 7.32), Color(0.68, 0.78, 0.83, 0.35))
    _make_box("GoalNetSide", Vector3(x + side * 1.25, 1.22, -3.66), Vector3(2.5, 2.44, 0.08), Color(0.68, 0.78, 0.83, 0.28))
    _make_box("GoalNetSide", Vector3(x + side * 1.25, 1.22, 3.66), Vector3(2.5, 2.44, 0.08), Color(0.68, 0.78, 0.83, 0.28))


func _material(color: Color) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.78
    return mat

func _move_player(delta: float) -> void:
    if not is_instance_valid(player):
        return
    var input := Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )
    var wasd_input := Vector2(
        float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
        float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
    )
    if wasd_input.length() > input.length():
        input = wasd_input.limit_length(1.0)
    if joystick_vector.length() > input.length():
        input = joystick_vector
    var camera_right := Vector3.RIGHT
    var camera_forward := Vector3.BACK
    if is_instance_valid(match_camera):
        camera_right = match_camera.global_transform.basis.x
        camera_forward = -match_camera.global_transform.basis.z
    camera_right.y = 0.0
    camera_forward.y = 0.0
    var direction := (camera_right.normalized() * input.x + camera_forward.normalized() * input.y).normalized()
    var speed := SPRINT_SPEED if sprinting or Input.is_key_pressed(KEY_SHIFT) else PLAYER_SPEED
    player.velocity.x = direction.x * speed
    player.velocity.z = direction.z * speed
    player.velocity.y -= 24.0 * delta
    player.move_and_slide()
    player.position.x = clampf(player.position.x, -FIELD_LENGTH / 2.0 + 1, FIELD_LENGTH / 2.0 - 1)
    player.position.z = clampf(player.position.z, -FIELD_WIDTH / 2.0 + 1, FIELD_WIDTH / 2.0 - 1)
    if direction.length() > 0.1:
        player.rotation.y = atan2(-direction.x, -direction.z)
    if player.has_method("set_motion"):
        player.set_motion(direction.length(), speed > PLAYER_SPEED)

func _move_team_ai(delta: float) -> void:
    if not is_instance_valid(ball) or NetworkSession.is_online():
        return
    var home_players: Array = []
    var away_players: Array = []
    for value in get_tree().get_nodes_in_group("footballers"):
        var footballer := value as CharacterBody3D
        if footballer == null:
            continue
        if footballer.get_meta("home_team", false):
            home_players.append(footballer)
        else:
            away_players.append(footballer)
    _update_ai_team(home_players, true, delta)
    _update_ai_team(away_players, false, delta)

func _update_ai_team(team_players: Array, is_home: bool, delta: float) -> void:
    var chaser := tactical_ai.choose_pressing_player(team_players, ball.global_position, player if is_home else null)
    for value in team_players:
        var footballer := value as CharacterBody3D
        if footballer == null or footballer == player:
            continue
        var cooldown := maxf(0.0, float(footballer.get_meta("ai_action_cooldown", 0.0)) - delta)
        footballer.set_meta("ai_action_cooldown", cooldown)
        var slot := int(footballer.get_meta("formation_slot", 9))
        var is_goalkeeper: bool = footballer.get_meta("role", "outfield") == "goalkeeper"
        var target: Vector3 = tactical_ai.get_formation_position(slot, is_home, ball.global_position)
        var is_pressing := footballer == chaser
        if is_pressing:
            target = ball.global_position
            target.y = 1.1
        var offset := target - footballer.global_position
        offset.y = 0.0
        var distance := offset.length()
        var speed := 6.2 if is_pressing else 4.5
        if is_goalkeeper:
            speed = 5.0
        if distance > (0.55 if is_goalkeeper else 1.0):
            var movement := offset.normalized()
            footballer.velocity.x = movement.x * speed
            footballer.velocity.z = movement.z * speed
            footballer.velocity.y = 0.0
            footballer.move_and_slide()
            footballer.rotation.y = atan2(-movement.x, -movement.z)
            if footballer.has_method("set_motion"):
                footballer.set_motion(clampf(distance / 3.0, 0.0, 1.0), speed > 5.5)
        elif footballer.has_method("set_motion"):
            footballer.set_motion(0.0, false)
        if is_goalkeeper:
            _update_goalkeeper(footballer, is_home, cooldown)
        elif is_pressing and footballer.global_position.distance_to(ball.global_position) < 2.0 and cooldown <= 0.0:
            _ai_play_ball(footballer, team_players, is_home)
            footballer.set_meta("ai_action_cooldown", 0.9)

func _ai_play_ball(actor: CharacterBody3D, team_players: Array, is_home: bool) -> void:
    var attack_sign := 1.0 if is_home else -1.0
    var goal_distance := absf((52.0 * attack_sign) - ball.global_position.x)
    var shot_lane := absf(ball.global_position.z) < 17.0
    if goal_distance < 25.0 and shot_lane:
        var shot_direction := Vector3(attack_sign, 0.22, -ball.global_position.z * 0.012)
        ball.apply_central_impulse(shot_direction.normalized() * 18.0)
        if actor.has_method("play_kick"):
            actor.play_kick()
        _commentate("A chance from the edge of the box!")
        return
    var receiver: CharacterBody3D
    var best_score := -INF
    for value in team_players:
        var candidate := value as CharacterBody3D
        if candidate == null or candidate == actor or candidate.get_meta("role", "outfield") == "goalkeeper":
            continue
        var forward_distance := (candidate.global_position.x - actor.global_position.x) * attack_sign
        if forward_distance < 2.0:
            continue
        var score := forward_distance - actor.global_position.distance_to(candidate.global_position) * 0.28
        if score > best_score:
            best_score = score
            receiver = candidate
    var direction := Vector3(attack_sign, 0.08, 0.0)
    if receiver != null:
        direction = receiver.global_position - ball.global_position
        direction.y = 0.12
    ball.apply_central_impulse(direction.normalized() * (10.5 if receiver != null else 7.5))
    if actor.has_method("play_kick"):
        actor.play_kick()

func _update_goalkeeper(keeper: CharacterBody3D, is_home: bool, cooldown: float) -> void:
    if not is_instance_valid(ball):
        return
    var attack_sign := 1.0 if is_home else -1.0
    var goal_x := -51.0 if is_home else 51.0
    var ball_velocity := ball.linear_velocity
    var predicted_z := ball.global_position.z
    if absf(ball_velocity.x) > 0.1:
        var time_to_line := (goal_x - ball.global_position.x) / ball_velocity.x
        if time_to_line > 0.0 and time_to_line < 2.0:
            predicted_z += ball_velocity.z * time_to_line
    var save_z := clampf(predicted_z, -3.0, 3.0)
    if keeper.global_position.distance_to(ball.global_position) < 2.25 and ball.global_position.y < 2.1 and cooldown <= 0.0:
        var clear_direction := Vector3(attack_sign, 0.22, signf(ball.global_position.z - keeper.global_position.z) * 0.2)
        ball.apply_central_impulse(clear_direction.normalized() * 7.0)
        keeper.set_meta("ai_action_cooldown", 1.15)
        if keeper.has_method("play_kick"):
            keeper.play_kick()

func _kick(direction: Vector3, power: float, lift: float) -> void:
    if is_instance_valid(ball):
        ball.apply_central_impulse((direction.normalized() + Vector3.UP * lift).normalized() * power)

func tackle_ball() -> void:
    if not is_instance_valid(player) or not is_instance_valid(ball):
        return
    if player.global_position.distance_to(ball.global_position) <= 3.2:
        var attack_direction := -player.global_transform.basis.z.normalized()
        ball.apply_central_impulse(attack_direction * 5.5 + Vector3.UP * 0.8)
        if player.has_method("play_kick"):
            player.play_kick()
    elif is_instance_valid(opponent) and player.global_position.distance_to(opponent.global_position) <= 2.2:
        var push_direction := (opponent.global_position - player.global_position).normalized()
        opponent.velocity += push_direction * 6.5

func _return_to_menu() -> void:
    match_running = false
    kickoff_active = false
    replay_active = false
    matchmaking_active = false
    if NetworkSession.is_online() or multiplayer.multiplayer_peer != null:
        NetworkSession.close_session()
    if is_instance_valid(ball):
        ball.freeze = true
    if is_instance_valid(hud_layer):
        hud_layer.visible = false
    if is_instance_valid(menu_layer):
        menu_layer.visible = true

func pass_ball() -> void:
    if NetworkSession.is_online() and not NetworkSession.is_host():
        rpc_id(1, "request_ball_action", "pass")
        if player.has_method("play_kick"):
            player.play_kick()
        return
    _perform_ball_action(player, "pass")

func shoot_ball() -> void:
    if NetworkSession.is_online() and not NetworkSession.is_host():
        rpc_id(1, "request_ball_action", "shoot")
        if player.has_method("play_kick"):
            player.play_kick()
        return
    _perform_ball_action(player, "shoot")

func through_ball() -> void:
    if NetworkSession.is_online() and not NetworkSession.is_host():
        rpc_id(1, "request_ball_action", "through")
        if player.has_method("play_kick"):
            player.play_kick()
        return
    _perform_ball_action(player, "through")

func _switch_player() -> void:
    if not is_instance_valid(ball) or not is_instance_valid(player):
        return
    var next_player: CharacterBody3D
    var nearest_distance := INF
    for node in get_tree().get_nodes_in_group("footballers"):
        var candidate := node as CharacterBody3D
        if candidate == null or candidate == player or not candidate.get_meta("home_team", false):
            continue
        if candidate.get_meta("role", "outfield") == "goalkeeper":
            continue
        var distance := candidate.global_position.distance_to(ball.global_position)
        if distance < nearest_distance:
            nearest_distance = distance
            next_player = candidate
    if next_player != null:
        player.set_meta("controllable", false)
        next_player.set_meta("controllable", true)
        player = next_player

func _perform_ball_action(actor: CharacterBody3D, action: String) -> void:
    if ball_action_cooldown > 0.0 or not is_instance_valid(actor) or not is_instance_valid(ball):
        return
    var max_distance := 3.8 if action == "pass" else 4.2
    if actor.global_position.distance_to(ball.global_position) > max_distance:
        return
    if action == "pass":
        _kick(-actor.global_transform.basis.z, 8.0, 0.08)
    elif action == "through":
        _kick(-actor.global_transform.basis.z, 11.5, 0.18)
    elif action == "shoot":
        if match_running and not kickoff_active:
            _commentate("He lines it up and takes the shot!")
        var is_home: bool = actor.get_meta("home_team", true)
        var goal_direction := Vector3(1, 0.28, 0.12) if is_home else Vector3(-1, 0.28, -0.12)
        _kick(goal_direction, 19.0, 0.24)
    ball_action_cooldown = 0.32
    if actor.has_method("play_kick"):
        actor.play_kick()

func _check_goal() -> void:
    var inside_goal_mouth := absf(ball.global_position.z) <= 3.55 and ball.global_position.y <= 2.44
    if ball.global_position.x > 53.0 and inside_goal_mouth:
        home_score += 1
        _commentate("What a finish! The home side finds the net!")
        _show_match_event("GOAL!  " + home_team_name)
        _reset_positions()
        _begin_kickoff(2.5)
    elif ball.global_position.x < -53.0 and inside_goal_mouth:
        away_score += 1
        _commentate("Goal for the away team! Brilliant football!")
        _show_match_event("GOAL!  " + away_team_name)
        _reset_positions()
        _begin_kickoff(2.5)

func _begin_kickoff(seconds: float) -> void:
    kickoff_active = true
    kickoff_countdown = seconds
    if is_instance_valid(ball):
        ball.freeze = true
    if is_instance_valid(match_event_banner):
        match_event_banner.text = "KICK OFF  •  " + str(ceili(seconds))
        match_event_banner.visible = true

func _show_match_event(message: String) -> void:
    if not is_instance_valid(match_event_banner):
        return
    match_event_banner.text = message
    match_event_banner.visible = true
    event_banner_time = 3.0

func _reset_positions() -> void:
    if is_instance_valid(ball):
        ball.linear_velocity = Vector3.ZERO
        ball.angular_velocity = Vector3.ZERO
        ball.global_position = Vector3(0, 0.24, 0)
    if is_instance_valid(home_player):
        home_player.global_position = Vector3(-12, 1.1, 0)
        home_player.velocity = Vector3.ZERO
    if is_instance_valid(away_player):
        away_player.global_position = Vector3(12, 1.1, 0)
        away_player.velocity = Vector3.ZERO
    for node in get_tree().get_nodes_in_group("footballers"):
        var footballer := node as CharacterBody3D
        if footballer == null or footballer == home_player or footballer == away_player:
            continue
        footballer.global_position = footballer.get_meta("spawn_position", footballer.global_position)
        footballer.velocity = Vector3.ZERO


func _record_replay_frame() -> void:
    if replay_active or not is_instance_valid(ball) or not is_instance_valid(home_player) or not is_instance_valid(away_player):
        return
    replay_frames.append({
        "home": home_player.global_position,
        "away": away_player.global_position,
        "ball": ball.global_position,
        "time": match_time
    })
    if replay_frames.size() > 240:
        replay_frames.pop_front()

func _play_replay() -> void:
    if replay_frames.size() < 2 or not is_instance_valid(match_camera):
        _show_match_event("REPLAY NOT AVAILABLE YET")
        return
    replay_active = true
    replay_elapsed = 0.0
    replay_camera_origin = match_camera.global_position
    replay_camera_target = ball.global_position
    if is_instance_valid(match_event_banner):
        match_event_banner.text = "INSTANT REPLAY"
        match_event_banner.visible = true

func _update_replay(delta: float) -> void:
    replay_elapsed += delta
    var index := mini(int(replay_elapsed * 30.0), replay_frames.size() - 1)
    var frame: Dictionary = replay_frames[index]
    home_player.global_position = frame["home"]
    away_player.global_position = frame["away"]
    ball.global_position = frame["ball"]
    replay_camera_target = ball.global_position
    replay_camera_origin = ball.global_position + Vector3(0.0, 8.0, 13.0)
    if index >= replay_frames.size() - 1:
        replay_active = false
        _reset_positions()
        if is_instance_valid(match_event_banner):
            match_event_banner.visible = false

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    hud_layer = layer
    add_child(layer)

    var scoreboard := PanelContainer.new()
    scoreboard.anchor_left = 0.23
    scoreboard.anchor_right = 0.77
    scoreboard.anchor_top = 0.015
    scoreboard.anchor_bottom = 0.125
    var scoreboard_style := StyleBoxFlat.new()
    scoreboard_style.bg_color = Color(0.025, 0.055, 0.075, 0.96)
    scoreboard_style.border_color = Color(0.16, 0.88, 0.57, 0.95)
    scoreboard_style.set_border_width_all(2)
    scoreboard_style.set_corner_radius_all(22)
    scoreboard_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
    scoreboard_style.shadow_size = 12
    scoreboard.add_theme_stylebox_override("panel", scoreboard_style)
    layer.add_child(scoreboard)
    var score_row := HBoxContainer.new()
    score_row.alignment = BoxContainer.ALIGNMENT_CENTER
    score_row.add_theme_constant_override("separation", 14)
    scoreboard.add_child(score_row)

    var league_badge := Label.new()
    league_badge.text = "🏆"
    league_badge.name = "LeagueBadge"
    league_badge.add_theme_font_size_override("font_size", 25)
    score_row.add_child(league_badge)

    var home_name := Label.new()
    home_name.text = home_team_name
    home_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    home_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    home_name.add_theme_font_size_override("font_size", 17)
    score_row.add_child(home_name)

    score_label = Label.new()
    score_label.custom_minimum_size.x = 205
    score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    score_label.add_theme_font_size_override("font_size", 25)
    score_row.add_child(score_label)

    var away_name := Label.new()
    away_name.text = away_team_name
    away_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    away_name.add_theme_font_size_override("font_size", 17)
    score_row.add_child(away_name)

    var clock_panel := PanelContainer.new()
    clock_panel.anchor_left = 0.79
    clock_panel.anchor_right = 0.91
    clock_panel.anchor_top = 0.025
    clock_panel.anchor_bottom = 0.115
    var clock_style := StyleBoxFlat.new()
    clock_style.bg_color = Color(0.025, 0.12, 0.09, 0.98)
    clock_style.border_color = Color(0.25, 0.95, 0.61, 1.0)
    clock_style.set_border_width_all(2)
    clock_style.set_corner_radius_all(20)
    clock_panel.add_theme_stylebox_override("panel", clock_style)
    layer.add_child(clock_panel)
    var clock := Label.new()
    clock.name = "MatchClock"
    clock.text = "05:00"
    clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    clock.add_theme_font_size_override("font_size", 25)
    clock_panel.add_child(clock)

    var league_label := Label.new()
    league_label.text = league_name
    league_label.anchor_left = 0.37
    league_label.anchor_right = 0.63
    league_label.anchor_top = 0.13
    league_label.anchor_bottom = 0.17
    league_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    league_label.add_theme_font_size_override("font_size", 11)
    league_label.add_theme_color_override("font_color", Color(0.75, 0.86, 0.82))
    layer.add_child(league_label)

    matchmaking_banner = Label.new()
    matchmaking_banner.name = "MatchmakingBanner"
    matchmaking_banner.anchor_left = 0.2
    matchmaking_banner.anchor_right = 0.8
    matchmaking_banner.anchor_top = 0.19
    matchmaking_banner.anchor_bottom = 0.25
    matchmaking_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    matchmaking_banner.add_theme_font_size_override("font_size", 18)
    matchmaking_banner.add_theme_color_override("font_color", Color(0.55, 1.0, 0.72))
    matchmaking_banner.visible = false
    layer.add_child(matchmaking_banner)

    match_event_banner = Label.new()
    match_event_banner.name = "MatchEventBanner"
    match_event_banner.anchor_left = 0.25
    match_event_banner.anchor_right = 0.75
    match_event_banner.anchor_top = 0.27
    match_event_banner.anchor_bottom = 0.35
    match_event_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    match_event_banner.add_theme_font_size_override("font_size", 30)
    match_event_banner.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
    match_event_banner.visible = false
    layer.add_child(match_event_banner)

    var pass_button := _make_round_button("PASS", Color(0.10, 0.48, 0.98), 88)
    _place_round_button(pass_button, 0.72, 0.86)
    pass_button.pressed.connect(pass_ball)
    layer.add_child(pass_button)

    var through_button := _make_round_button("THRU", Color(0.12, 0.62, 0.86), 78)
    _place_round_button(through_button, 0.60, 0.86)
    through_button.pressed.connect(through_ball)
    layer.add_child(through_button)

    var replay_button := _make_round_button("REPLAY", Color(0.10, 0.62, 0.78), 76)
    _place_round_button(replay_button, 0.60, 0.70)
    replay_button.pressed.connect(_play_replay)
    layer.add_child(replay_button)

    var shoot_button := _make_round_button("SHOOT", Color(0.05, 0.78, 0.42), 108)
    _place_round_button(shoot_button, 0.88, 0.79)
    shoot_button.pressed.connect(shoot_ball)
    layer.add_child(shoot_button)

    joystick_base = Panel.new()
    joystick_base.name = "VirtualJoystickBase"
    joystick_base.anchor_left = 0.0
    joystick_base.anchor_right = 0.0
    joystick_base.anchor_top = 1.0
    joystick_base.anchor_bottom = 1.0
    joystick_base.offset_left = 28
    joystick_base.offset_top = -208
    joystick_base.offset_right = 208
    joystick_base.offset_bottom = -28
    joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var joystick_style := StyleBoxFlat.new()
    joystick_style.bg_color = Color(0.025, 0.08, 0.13, 0.76)
    joystick_style.border_color = Color(0.22, 0.94, 0.70, 1.0)
    joystick_style.set_border_width_all(3)
    joystick_style.set_corner_radius_all(90)
    joystick_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
    joystick_style.shadow_size = 12
    joystick_base.add_theme_stylebox_override("panel", joystick_style)
    layer.add_child(joystick_base)

    joystick_knob = Panel.new()
    joystick_knob.position = Vector2(58, 58)
    joystick_knob.size = Vector2(64, 64)
    joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var knob_style := StyleBoxFlat.new()
    knob_style.bg_color = Color(0.16, 0.98, 0.62, 1.0)
    knob_style.border_color = Color(1.0, 1.0, 1.0, 1.0)
    knob_style.set_border_width_all(3)
    knob_style.set_corner_radius_all(32)
    knob_style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
    knob_style.shadow_size = 8
    joystick_knob.add_theme_stylebox_override("panel", knob_style)
    joystick_base.add_child(joystick_knob)

    var joystick_hint := Label.new()
    joystick_hint.text = "●  MOVE  ●"
    joystick_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    joystick_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    joystick_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    joystick_hint.add_theme_font_size_override("font_size", 11)
    joystick_hint.add_theme_color_override("font_color", Color(0.78, 0.9, 0.9, 0.72))
    joystick_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_base.add_child(joystick_hint)

    var tackle_button := _make_round_button("TACKLE", Color(0.98, 0.39, 0.12), 88)
    _place_round_button(tackle_button, 0.77, 0.65)
    tackle_button.pressed.connect(tackle_ball)
    layer.add_child(tackle_button)

    var menu_button := _make_round_button("Ⅱ", Color(0.16, 0.22, 0.31), 58)
    _place_round_button(menu_button, 0.95, 0.12)
    menu_button.add_theme_font_size_override("font_size", 24)
    menu_button.pressed.connect(_return_to_menu)
    layer.add_child(menu_button)

    var sprint_button := _make_round_button("SPRINT", Color(0.62, 0.28, 0.96), 82)
    _place_round_button(sprint_button, 0.95, 0.61)
    sprint_button.toggle_mode = true
    sprint_button.toggled.connect(func(value: bool): sprinting = value)
    layer.add_child(sprint_button)

    network_status_label = Label.new()
    network_status_label.text = "OFFLINE"
    network_status_label.anchor_left = 0.02
    network_status_label.anchor_right = 0.38
    network_status_label.anchor_top = 0.14
    network_status_label.anchor_bottom = 0.19
    network_status_label.add_theme_font_size_override("font_size", 14)
    layer.add_child(network_status_label)

func _build_main_menu() -> void:
    menu_layer = CanvasLayer.new()
    menu_layer.layer = 20
    add_child(menu_layer)

    var backdrop := ColorRect.new()
    backdrop.color = Color(0.012, 0.025, 0.045, 1.0)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_layer.add_child(backdrop)

    var glow := ColorRect.new()
    glow.color = Color(0.025, 0.13, 0.10, 0.28)
    glow.anchor_left = 0.62
    glow.anchor_right = 1.0
    glow.anchor_top = 0.0
    glow.anchor_bottom = 1.0
    menu_layer.add_child(glow)

    var root := HBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    menu_layer.add_child(root)

    var sidebar := PanelContainer.new()
    sidebar.custom_minimum_size.x = 224
    var side_style := StyleBoxFlat.new()
    side_style.bg_color = Color(0.018, 0.045, 0.065, 0.98)
    side_style.border_width_right = 1
    side_style.border_color = Color(0.10, 0.35, 0.29)
    sidebar.add_theme_stylebox_override("panel", side_style)
    root.add_child(sidebar)

    var side_col := VBoxContainer.new()
    side_col.add_theme_constant_override("separation", 12)
    side_col.add_theme_constant_override("margin_left", 20)
    side_col.add_theme_constant_override("margin_right", 16)
    side_col.add_theme_constant_override("margin_top", 22)
    side_col.add_theme_constant_override("margin_bottom", 18)
    sidebar.add_child(side_col)

    var brand := Label.new()
    brand.text = "⚽  LUQFOOTBALL"
    brand.add_theme_font_size_override("font_size", 25)
    brand.add_theme_color_override("font_color", Color(0.45, 0.94, 0.68))
    side_col.add_child(brand)
    var edition := Label.new()
    edition.text = "THE BEAUTIFUL GAME  •  SEASON 01"
    edition.add_theme_font_size_override("font_size", 10)
    edition.add_theme_color_override("font_color", Color(0.53, 0.66, 0.70))
    side_col.add_child(edition)
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    side_col.add_child(gap)

    var menu_items := [
        ["HOME", "HOME"],
        ["EXHIBITION MATCH", "EXHIBITION"],
        ["CAREER", "CAREER"],
        ["PLAYER CAREER", "PLAYER CAREER"],
        ["TEAM CAREER", "TEAM CAREER"],
        ["COACH CAREER", "COACH"],
        ["CLUBS & TEAMS", "TEAMS"],
        ["ONLINE 1V1", "ONLINE"],
        ["SETTINGS", "SETTINGS"]
    ]
    for item in menu_items:
        var nav := _make_button(item[0])
        nav.custom_minimum_size = Vector2(0, 48)
        nav.add_theme_font_size_override("font_size", 15)
        nav.pressed.connect(_show_menu_page.bind(item[1]))
        side_col.add_child(nav)

    var bottom := Label.new()
    bottom.text = "BUILT FOR THE LOVE OF FOOTBALL"
    bottom.add_theme_font_size_override("font_size", 10)
    bottom.add_theme_color_override("font_color", Color(0.42, 0.55, 0.59))
    side_col.add_child(bottom)

    var content_panel := PanelContainer.new()
    content_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var content_style := StyleBoxFlat.new()
    content_style.bg_color = Color(0.015, 0.035, 0.052, 0.82)
    content_panel.add_theme_stylebox_override("panel", content_style)
    root.add_child(content_panel)

    var content := VBoxContainer.new()
    content.name = "MenuContent"
    content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    content.add_theme_constant_override("separation", 18)
    content_panel.add_child(content)
    _show_menu_page("HOME")

func _show_menu_page(page: String) -> void:
    var content := menu_layer.find_child("MenuContent", true, false) as VBoxContainer
    if content == null:
        return
    for child in content.get_children():
        child.queue_free()

    var header := Label.new()
    header.text = "WELCOME BACK, MANAGER" if page == "HOME" else page
    header.add_theme_font_size_override("font_size", 34)
    header.add_theme_color_override("font_color", Color(0.94, 0.98, 0.97))
    content.add_child(header)

    var intro := Label.new()
    intro.text = "Your club. Your story. Your football." if page == "HOME" else _page_description(page)
    intro.add_theme_font_size_override("font_size", 16)
    intro.add_theme_color_override("font_color", Color(0.56, 0.75, 0.72))
    content.add_child(intro)

    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_child(spacer)

    if page == "HOME":
        var hero := PanelContainer.new()
        hero.custom_minimum_size = Vector2(0, 190)
        var hero_style := StyleBoxFlat.new()
        hero_style.bg_color = Color(0.035, 0.18, 0.13, 0.96)
        hero_style.set_corner_radius_all(20)
        hero.add_theme_stylebox_override("panel", hero_style)
        content.add_child(hero)
        var hero_col := VBoxContainer.new()
        hero_col.add_theme_constant_override("separation", 10)
        hero.add_child(hero_col)
        var hero_title := Label.new()
        hero_title.text = "MATCHDAY IS HERE"
        hero_title.add_theme_font_size_override("font_size", 30)
        hero_title.add_theme_color_override("font_color", Color(0.76, 1.0, 0.85))
        hero_col.add_child(hero_title)
        var hero_copy := Label.new()
        hero_copy.text = "Jump straight into a match, build a club, or write your own football story."
        hero_copy.add_theme_font_size_override("font_size", 16)
        hero_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        hero_col.add_child(hero_copy)
        var quick := _make_button("QUICK MATCH  •  PLAY NOW")
        quick.custom_minimum_size.y = 58
        quick.pressed.connect(_start_quick_match)
        hero_col.add_child(quick)
        var exhibition := _make_button("EXHIBITION MATCH")
        exhibition.pressed.connect(_show_menu_page.bind("EXHIBITION"))
        hero_col.add_child(exhibition)
        var features := HBoxContainer.new()
        features.add_theme_constant_override("separation", 12)
        content.add_child(features)
        for feature in ["PLAYER CAREER", "TEAM CAREER", "COACH CAREER"]:
            var tile := _make_button(feature)
            tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            tile.custom_minimum_size.y = 82
            tile.pressed.connect(_show_menu_page.bind(feature.replace(" CAREER", "")))
            features.add_child(tile)
    elif page == "EXHIBITION":
        _add_option_row(content, "MATCH TYPE", ["1 vs 1", "5 vs 5", "11 vs 11"])
        _add_option_row(content, "DIFFICULTY", ["Amateur", "Pro", "Legend"])
        _add_option_row(content, "STADIUM", ["Luq Arena", "Classic Ground"])
        var kick := _make_button("START EXHIBITION")
        kick.custom_minimum_size.y = 60
        kick.pressed.connect(_start_match)
        content.add_child(kick)
    elif page == "ONLINE":
        var code_info := Label.new()
        code_info.text = "Host a match to create a code. Your opponent enters that code to connect on the same local network."
        code_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        content.add_child(code_info)
        var host_code := Label.new()
        host_code.name = "HostCodeDisplay"
        host_code.text = "HOST CODE: —"
        host_code.add_theme_font_size_override("font_size", 28)
        host_code.add_theme_color_override("font_color", Color(0.55, 1.0, 0.72))
        content.add_child(host_code)
        var host := _make_button("CREATE HOST CODE")
        host.pressed.connect(func():
            var code := _create_lan_host_code()
            if code.is_empty():
                host_code.text = "HOST CODE: UNAVAILABLE"
                return
            _start_match()
            var result := NetworkSession.host_game()
            host_code.text = "HOST CODE: " + code if result == OK else "HOST FAILED"
        )
        content.add_child(host)
        var join_input := LineEdit.new()
        join_input.name = "HostCodeInput"
        join_input.placeholder_text = "Enter 10-digit host code"
        join_input.max_length = 10
        join_input.custom_minimum_size.y = 48
        content.add_child(join_input)
        var join := _make_button("JOIN WITH CODE")
        join.pressed.connect(func():
            var address := _decode_lan_host_code(join_input.text)
            if address.is_empty():
                host_code.text = "INVALID CODE — CHECK THE CODE"
                return
            _start_match()
            NetworkSession.join_game(address)
        )
        content.add_child(join)
        var network_note := Label.new()
        network_note.text = "LAN host codes only work when both players are on the same Wi-Fi/network. Internet matchmaking needs a public relay service."
        network_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        network_note.add_theme_font_size_override("font_size", 12)
        content.add_child(network_note)
    elif page == "TEAM CAREER":
        _add_option_row(content, "CLUB", ["Luq FC", "Northbridge", "Royal Madrid", "London City"])
        _add_option_row(content, "LEAGUE", ["Premier Division", "European League", "Custom League"])
        _add_option_row(content, "DIFFICULTY", ["Amateur", "Pro", "Legend"])
        var new_team := _make_button("START TEAM CAREER")
        new_team.custom_minimum_size.y = 58
        new_team.pressed.connect(func(): _show_career_notice("TEAM CAREER", "New team career setup selected"))
        content.add_child(new_team)
        var continue_team := _make_button("CONTINUE TEAM CAREER")
        continue_team.pressed.connect(func(): _show_career_notice("TEAM CAREER", "Continue selected"))
        content.add_child(continue_team)
    elif page == "SETTINGS":
        var commentator := CheckButton.new()
        commentator.text = "LIVE COMMENTATOR"
        commentator.button_pressed = true
        commentator.toggled.connect(func(enabled: bool): commentator_enabled = enabled)
        content.add_child(commentator)
        var language := OptionButton.new()
        language.add_item("English commentary")
        language.add_item("Swedish commentary")
        language.item_selected.connect(func(index: int): commentator_language = "sv" if index == 1 else "en")
        content.add_child(language)
        var back := Label.new()
        back.text = "Touch controls and keyboard controls are enabled automatically."
        back.add_theme_color_override("font_color", Color(0.68, 0.78, 0.78))
        content.add_child(back)
    else:
        var description := Label.new()
        description.text = _page_description(page) + "\n\nChoose your path and start building your football legacy."
        description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        description.add_theme_font_size_override("font_size", 18)
        description.add_theme_color_override("font_color", Color(0.79, 0.87, 0.86))
        content.add_child(description)
        for choice in ["NEW SAVE", "CONTINUE SAVE", "CUSTOMISE"]:
            var action := _make_button(choice)
            action.custom_minimum_size.y = 54
            action.pressed.connect(func(): _show_career_notice(page, choice))
            content.add_child(action)

    var footer := Label.new()
    footer.text = "LUQFOOTBALL  •  TOUCH / CONTROLLER / KEYBOARD"
    footer.add_theme_color_override("font_color", Color(0.42, 0.56, 0.60))
    footer.add_theme_font_size_override("font_size", 11)
    content.add_child(footer)

func _page_description(page: String) -> String:
    var descriptions := {
        "CAREER": "Take a club through seasons, transfers, trophies and rivalries.",
        "PLAYER CAREER": "Create a player, earn your place, train and become a world star.",
        "TEAM CAREER": "Build a squad, sign players and lead your club to silverware.",
        "COACH": "Set tactics, pick your starting eleven and manage every match.",
        "TEAMS": "Explore clubs, kits, formations and team identities.",
        "SETTINGS": "Tune your matchday experience and live commentary."
    }
    return descriptions.get(page, "Choose how you want to play.")

func _show_career_notice(page: String, choice: String) -> void:
    if match_running:
        _commentate("%s selected. %s." % [page, choice])

func _add_option_row(parent: VBoxContainer, title_text: String, choices: Array) -> void:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var label := Label.new()
    label.text = title_text
    label.custom_minimum_size.x = 150
    row.add_child(label)
    var option := OptionButton.new()
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for choice in choices:
        option.add_item(choice)
    row.add_child(option)


func _start_quick_match() -> void:
    matchmaking_active = false
    await _start_match()

func _create_lan_host_code() -> String:
    for address in IP.get_local_addresses():
        if address.contains(".") and not address.begins_with("127.") and not address.begins_with("169.254."):
            var octets := address.split(".")
            if octets.size() != 4:
                continue
            var packed := 0
            var valid := true
            for octet in octets:
                var value := int(octet)
                if value < 0 or value > 255:
                    valid = false
                    break
                packed = (packed << 8) | value
            if valid:
                return "%010d" % packed
    return ""

func _decode_lan_host_code(code: String) -> String:
    var cleaned := code.strip_edges()
    if cleaned.length() != 10 or not cleaned.is_valid_int():
        return ""
    var packed := int(cleaned)
    if packed < 0 or packed > 4294967295:
        return ""
    var a := (packed >> 24) & 255
    var b := (packed >> 16) & 255
    var c := (packed >> 8) & 255
    var d := packed & 255
    return "%d.%d.%d.%d" % [a, b, c, d]

func _start_match() -> void:
    var prepared: bool = await _ensure_world_ready()
    if not prepared:
        return
    home_score = 0
    away_score = 0
    match_time = 0.0
    _reset_positions()
    if is_instance_valid(ball):
        ball.freeze = true
    kickoff_active = true
    kickoff_countdown = 3.0
    replay_active = false
    replay_frames.clear()
    if is_instance_valid(match_event_banner):
        match_event_banner.text = "KICK OFF  •  3"
        match_event_banner.visible = true
    match_running = true
    if is_instance_valid(menu_layer):
        menu_layer.visible = false
    if is_instance_valid(hud_layer):
        hud_layer.visible = true

func _make_button(label: String) -> Button:
    var button := Button.new()
    button.text = label
    button.add_theme_font_size_override("font_size", 16)
    button.custom_minimum_size.y = 50
    button.focus_mode = Control.FOCUS_NONE
    var accent := Color(0.12, 0.82, 0.54)
    var upper_label := label.to_upper()
    if upper_label.contains("QUICK") or upper_label.contains("START") or upper_label.contains("PLAY"):
        accent = Color(0.08, 0.78, 0.43)
    elif upper_label.contains("ONLINE") or upper_label.contains("JOIN"):
        accent = Color(0.12, 0.55, 0.98)
    elif upper_label.contains("CAREER") or upper_label.contains("CLUB"):
        accent = Color(0.58, 0.34, 0.96)
    elif upper_label.contains("SETTING") or upper_label.contains("BACK"):
        accent = Color(0.12, 0.68, 0.82)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.035, 0.055, 0.075, 0.98)
    normal.border_color = Color(0.20, 0.28, 0.31, 0.85)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(14)
    normal.content_margin_left = 18
    normal.content_margin_right = 18
    normal.content_margin_top = 9
    normal.content_margin_bottom = 9
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.08, 0.13, 0.15, 1.0)
    hover.border_color = accent.lightened(0.12)
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = accent.darkened(0.25)
    pressed.border_color = Color(1.0, 1.0, 1.0, 0.95)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", hover)
    button.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0))
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color.WHITE)
    return button

func _make_round_button(label: String, accent: Color, diameter: float) -> Button:
    var button := Button.new()
    button.text = label
    button.custom_minimum_size = Vector2(diameter, diameter)
    button.size = Vector2(diameter, diameter)
    button.focus_mode = Control.FOCUS_NONE
    button.add_theme_font_size_override("font_size", 13 if diameter < 85 else 15)
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(accent.r, accent.g, accent.b, 0.94)
    normal.border_color = Color(0.94, 0.97, 1.0, 0.92)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(int(diameter * 0.5))
    normal.border_blend = true
    normal.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
    normal.shadow_size = 10
    normal.content_margin_left = 4
    normal.content_margin_right = 4
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = accent.lightened(0.16)
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = accent.darkened(0.2)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color.WHITE)
    return button

func _place_round_button(button: Control, x_anchor: float, y_anchor: float) -> void:
    var diameter := button.custom_minimum_size.x
    button.anchor_left = x_anchor
    button.anchor_right = x_anchor
    button.anchor_top = y_anchor
    button.anchor_bottom = y_anchor
    button.offset_left = -diameter * 0.5
    button.offset_right = diameter * 0.5
    button.offset_top = -diameter * 0.5
    button.offset_bottom = diameter * 0.5


func _on_network_status(message: String) -> void:
    if is_instance_valid(network_status_label):
        network_status_label.text = message
    if NetworkSession.is_online():
        local_player_id = 1 if NetworkSession.is_host() else 2
        _refresh_player_roles()
        ball.freeze = not NetworkSession.is_host()
    else:
        local_player_id = 1
        if is_instance_valid(ball):
            ball.freeze = false
        _refresh_player_roles()

func _on_network_connected() -> void:
    local_player_id = 2
    _refresh_player_roles()
    ball.freeze = true

func _on_network_peer_connected(_id: int) -> void:
    _refresh_player_roles()

func _on_network_disconnected() -> void:
    local_player_id = 1
    _refresh_player_roles()
    if is_instance_valid(ball):
        ball.freeze = false

func _refresh_player_roles() -> void:
    if local_player_id == 1:
        player = home_player
        opponent = away_player
    else:
        player = away_player
        opponent = home_player

func _send_client_state(delta: float) -> void:
    state_clock += delta
    if state_clock < 0.04 or not is_instance_valid(player):
        return
    state_clock = 0.0
    rpc_id(1, "submit_client_state", player.global_position, player.rotation.y, player.velocity)

@rpc("any_peer", "call_remote", "unreliable")
func submit_client_state(position: Vector3, yaw: float, velocity: Vector3) -> void:
    if not NetworkSession.is_host() or not is_instance_valid(away_player):
        return
    if not multiplayer.get_peers().has(multiplayer.get_remote_sender_id()):
        return
    var safe_position := Vector3(
        clampf(position.x, -FIELD_LENGTH / 2.0 + 1.0, FIELD_LENGTH / 2.0 - 1.0),
        1.1,
        clampf(position.z, -FIELD_WIDTH / 2.0 + 1.0, FIELD_WIDTH / 2.0 - 1.0)
    )
    away_player.global_position = away_player.global_position.lerp(safe_position, 0.7)
    away_player.rotation.y = yaw
    away_player.velocity = velocity
    if away_player.has_method("set_motion"):
        away_player.set_motion(Vector2(velocity.x, velocity.z).length() / SPRINT_SPEED, Vector2(velocity.x, velocity.z).length() > PLAYER_SPEED)

func _broadcast_snapshot(delta: float) -> void:
    snapshot_clock += delta
    if snapshot_clock < 0.05:
        return
    snapshot_clock = 0.0
    rpc("apply_snapshot", home_player.global_position, home_player.rotation.y, home_player.velocity, away_player.global_position, away_player.rotation.y, away_player.velocity, ball.global_position, ball.linear_velocity, home_score, away_score, match_time)

@rpc("authority", "call_remote", "unreliable")
func apply_snapshot(home_pos: Vector3, home_yaw: float, home_velocity: Vector3, away_pos: Vector3, away_yaw: float, away_velocity: Vector3, ball_pos: Vector3, ball_velocity: Vector3, home_goals: int, away_goals: int, elapsed_time: float) -> void:
    if not NetworkSession.is_online() or NetworkSession.is_host():
        return
    home_player.global_position = home_player.global_position.lerp(home_pos, 0.75)
    home_player.rotation.y = home_yaw
    if home_player.has_method("set_motion"):
        home_player.set_motion(Vector2(home_velocity.x, home_velocity.z).length() / SPRINT_SPEED, Vector2(home_velocity.x, home_velocity.z).length() > PLAYER_SPEED)
    away_player.global_position = away_player.global_position.lerp(away_pos, 0.75)
    away_player.rotation.y = away_yaw
    if away_player.has_method("set_motion"):
        away_player.set_motion(Vector2(away_velocity.x, away_velocity.z).length() / SPRINT_SPEED, Vector2(away_velocity.x, away_velocity.z).length() > PLAYER_SPEED)
    ball.global_position = ball_pos
    ball.linear_velocity = ball_velocity
    home_score = home_goals
    away_score = away_goals
    match_time = elapsed_time

@rpc("any_peer", "call_remote", "reliable")
func request_ball_action(action: String) -> void:
    if not NetworkSession.is_host() or action not in ["pass", "through", "shoot"]:
        return
    if not multiplayer.get_peers().has(multiplayer.get_remote_sender_id()):
        return
    _perform_ball_action(away_player, action)

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and match_running:
        match event.keycode:
            KEY_J:
                shoot_ball()
            KEY_K:
                pass_ball()
            KEY_L:
                through_ball()
            KEY_SPACE:
                tackle_ball()
            KEY_E:
                _switch_player()
    elif event is InputEventScreenTouch:
        if event.pressed and is_instance_valid(joystick_base) and joystick_base.get_global_rect().has_point(event.position):
            joystick_finger = event.index
            joystick_origin = joystick_base.get_global_rect().position + joystick_base.get_global_rect().size * 0.5
            joystick_vector = Vector2.ZERO
        elif not event.pressed and event.index == joystick_finger:
            joystick_finger = -1
            joystick_vector = Vector2.ZERO
            if is_instance_valid(joystick_knob):
                joystick_knob.position = Vector2(58, 58)
    elif event is InputEventScreenDrag and event.index == joystick_finger:
        joystick_vector = ((event.position - joystick_origin) / 55.0).limit_length(1.0)
        if is_instance_valid(joystick_knob):
            joystick_knob.position = Vector2(58, 58) + joystick_vector * 43.0

func _commentate(message: String) -> void:
    if not commentator_enabled or not match_running or kickoff_active or replay_active or commentary_cooldown > 0.0:
        return
    commentary_cooldown = 2.2
    var spoken := message
    if commentator_language == "sv":
        var translations := {
            "What a finish! The home side finds the net!": "Vilket avslut! Hemmalaget gör mål!",
            "Goal for the away team! Brilliant football!": "Mål för bortalaget! Fantastisk fotboll!",
            "He lines it up and takes the shot!": "Han laddar skottet och skjuter!"
        }
        spoken = translations.get(message, message)
    var voices := DisplayServer.tts_get_voices_for_language(commentator_language)
    if voices.is_empty():
        voices = DisplayServer.tts_get_voices_for_language("en")
    if voices.is_empty():
        var all_voices := DisplayServer.tts_get_voices()
        if all_voices.is_empty():
            return
        voices.append(all_voices[0].get("id", ""))
    DisplayServer.tts_speak(spoken, voices[0], 88, 1.0, 0.96, 0, true)