extends Node3D

const PLAYER_SCRIPT = preload("res://Scripts/Player.gd")
const BALL_SCRIPT = preload("res://Scripts/Ball.gd")
const TEAM_BLUE := Color(0.035, 0.19, 0.86)
const TEAM_RED := Color(0.78, 0.045, 0.035)

var score_home := 0
var score_away := 0
var clock := 0.0
var match_running := false
var hud: CanvasLayer
var score_label: Label
var clock_label: Label
var message_label: Label
var ball: RigidBody3D
var controlled_player: CharacterBody3D
var home_players: Array[CharacterBody3D] = []
var away_players: Array[CharacterBody3D] = []

func _ready() -> void:
    _build_world()
    _build_hud()
    _show_menu()

func _mat(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    return m

func _build_world() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.025, 0.055, 0.04)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.68, 0.76, 0.72)
    env.ambient_light_energy = 0.78
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.glow_enabled = false
    world.environment = env
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 55.0
    add_child(sun)

    _make_pitch()
    _make_goals()
    _make_stands()

    var home_positions := [
        Vector3(-11, 0, 7), Vector3(-5.5, 0, 7), Vector3(0, 0, 1.7),
        Vector3(5.5, 0, 7), Vector3(11, 0, 7)
    ]
    var away_positions := [
        Vector3(-11, 0, -7), Vector3(-5.5, 0, -7), Vector3(0, 0, -1.7),
        Vector3(5.5, 0, -7), Vector3(11, 0, -7)
    ]
    for i in range(5):
        var home := _spawn_player(home_positions[i], TEAM_BLUE, true, i + 1)
        home_players.append(home)
        var away := _spawn_player(away_positions[i], TEAM_RED, false, i + 6)
        away_players.append(away)
    controlled_player = home_players[2]

    ball = RigidBody3D.new()
    ball.name = "Ball"
    ball.set_script(BALL_SCRIPT)
    ball.position = Vector3(0, 0.3, 0)
    add_child(ball)

    var camera := Camera3D.new()
    camera.name = "MatchCamera"
    camera.position = Vector3(0, 14, 20)
    camera.rotation_degrees = Vector3(-34, 0, 0)
    camera.current = true
    add_child(camera)
    camera.set_script(preload("res://Scripts/FollowCamera.gd"))
    camera.set("target_path", NodePath("../" + controlled_player.name))

func _make_pitch() -> void:
    var grass := _mat(Color(0.075, 0.34, 0.13), 0.96)
    var field := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(36, 24)
    field.mesh = plane
    field.material_override = grass
    field.position.y = -0.08
    add_child(field)

    for i in range(12):
        var stripe := MeshInstance3D.new()
        var strip_mesh := PlaneMesh.new()
        strip_mesh.size = Vector2(3.0, 24)
        stripe.mesh = strip_mesh
        stripe.material_override = _mat(Color(0.09, 0.39, 0.15) if i % 2 == 0 else Color(0.065, 0.31, 0.12), 0.98)
        stripe.position = Vector3(-16.5 + i * 3.0, -0.06, 0)
        add_child(stripe)

    var white := _mat(Color(0.93, 0.94, 0.88), 0.8)
    _line(Vector3(0, 0.012, 0), Vector2(0.075, 24), white)
    _line(Vector3(0, 0.012, 0), Vector2(36, 0.075), white)
    _line(Vector3(-17.8, 0.012, 0), Vector2(0.075, 24), white)
    _line(Vector3(17.8, 0.012, 0), Vector2(0.075, 24), white)
    _line(Vector3(0, 0.012, -11.8), Vector2(36, 0.075), white)
    _line(Vector3(0, 0.012, 11.8), Vector2(36, 0.075), white)
    _line(Vector3(-12, 0.012, -11.8), Vector2(0.055, 7.0), white)
    _line(Vector3(12, 0.012, -11.8), Vector2(0.055, 7.0), white)
    _line(Vector3(-12, 0.012, 11.8), Vector2(0.055, 7.0), white)
    _line(Vector3(12, 0.012, 11.8), Vector2(0.055, 7.0), white)
    _line(Vector3(0, 0.012, -8.3), Vector2(24, 0.055), white)
    _line(Vector3(0, 0.012, 8.3), Vector2(24, 0.055), white)

    var circle := MeshInstance3D.new()
    var torus := TorusMesh.new()
    torus.inner_radius = 2.92
    torus.outer_radius = 2.99
    circle.mesh = torus
    circle.position.y = 0.018
    circle.material_override = white
    add_child(circle)

    var spot := MeshInstance3D.new()
    var spot_mesh := CylinderMesh.new()
    spot_mesh.top_radius = 0.09
    spot_mesh.bottom_radius = 0.09
    spot_mesh.height = 0.025
    spot.mesh = spot_mesh
    spot.position.y = 0.025
    spot.material_override = white
    add_child(spot)

func _line(pos: Vector3, size: Vector2, material: Material) -> void:
    var line := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(size.x, 0.025, size.y)
    line.mesh = mesh
    line.position = pos
    line.material_override = material
    add_child(line)

func _make_goals() -> void:
    var post_material := _mat(Color(0.96, 0.96, 0.9), 0.34)
    for z in [-12.15, 12.15]:
        var goal := Node3D.new()
        goal.position.z = z
        add_child(goal)
        for x in [-3.6, 3.6]:
            _post(goal, Vector3(x, 1.2, 0), Vector3(0.12, 2.4, 0.12), post_material)
        _post(goal, Vector3(0, 2.4, 0), Vector3(7.2, 0.12, 0.12), post_material)
        _post(goal, Vector3(0, 1.2, -0.75 if z < 0 else 0.75), Vector3(7.2, 2.4, 0.06), _mat(Color(0.8, 0.84, 0.8, 0.48), 0.9))

func _post(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
    var node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.position = pos
    node.material_override = material
    parent.add_child(node)

func _make_stands() -> void:
    for side in [-1, 1]:
        var stand := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(40, 4.5, 3.2)
        stand.mesh = mesh
        stand.position = Vector3(0, 1.5, side * 14.0)
        stand.material_override = _mat(Color(0.105, 0.13, 0.16), 0.9)
        add_child(stand)
        for row in range(3):
            var tier := MeshInstance3D.new()
            var tier_mesh := BoxMesh.new()
            tier_mesh.size = Vector3(39.5, 0.16, 0.45)
            tier.mesh = tier_mesh
            tier.position = Vector3(0, 0.15 + row * 0.55, side * 12.25)
            tier.material_override = _mat(Color(0.19, 0.22, 0.24), 0.85)
            add_child(tier)

func _spawn_player(pos: Vector3, kit: Color, is_home: bool, number: int) -> CharacterBody3D:
    var player := CharacterBody3D.new()
    player.name = ("HomePlayer_" if is_home else "AwayPlayer_") + str(number)
    player.set_script(PLAYER_SCRIPT)
    player.position = pos
    player.set("kit_color", kit)
    player.set("shirt_number", number)
    var skin_tones := [
        Color(0.88, 0.68, 0.51),
        Color(0.67, 0.43, 0.30),
        Color(0.46, 0.28, 0.19),
        Color(0.76, 0.55, 0.38),
        Color(0.34, 0.21, 0.15)
    ]
    var hair_tones := [
        Color(0.045, 0.025, 0.015),
        Color(0.14, 0.07, 0.025),
        Color(0.075, 0.085, 0.095),
        Color(0.25, 0.12, 0.045)
    ]
    player.set("skin_color", skin_tones[(number * 3) % skin_tones.size()])
    player.set("hair_color", hair_tones[number % hair_tones.size()])
    player.set("body_scale", 0.96 + float(number % 4) * 0.025)
    player.set("is_user", is_home and number == 3)
    add_child(player)
    return player

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var panel := PanelContainer.new()
    panel.position = Vector2(20, 18)
    panel.custom_minimum_size = Vector2(300, 82)
    hud.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    score_label = Label.new()
    score_label.text = "BLUE  0  -  0  RED"
    score_label.add_theme_font_size_override("font_size", 26)
    column.add_child(score_label)
    clock_label = Label.new()
    clock_label.text = "00:00"
    column.add_child(clock_label)
    message_label = Label.new()
    message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    message_label.position.y = -74
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 20)
    hud.add_child(message_label)

func _show_menu() -> void:
    var overlay := ColorRect.new()
    overlay.name = "MenuOverlay"
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.color = Color(0.012, 0.026, 0.02, 0.9)
    hud.add_child(overlay)
    var box := VBoxContainer.new()
    box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    box.custom_minimum_size = Vector2(390, 270)
    overlay.add_child(box)
    var title := Label.new()
    title.text = "LUQFOOTBALL"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 40)
    box.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "MAC EDITION  •  OFFLINE EXHIBITION"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(subtitle)
    var start := Button.new()
    start.text = "KICK OFF"
    start.custom_minimum_size.y = 54
    start.pressed.connect(func():
        overlay.queue_free()
        match_running = true
        message_label.text = "WASD MOVE   •   SHIFT SPRINT   •   SPACE SHOOT   •   F PASS"
        get_tree().create_timer(4.0).timeout.connect(func(): message_label.text = "")
    )
    box.add_child(start)
    var note := Label.new()
    note.text = "Compact 3D models  •  Local offline match"
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(note)

func _process(delta: float) -> void:
    if not match_running:
        return
    clock += delta
    clock_label.text = "%02d:%02d" % [int(clock) / 60, int(clock) % 60]
    score_label.text = "BLUE  %d  -  %d  RED" % [score_home, score_away]
    _update_ai(delta)
    _check_goals()

func _update_ai(delta: float) -> void:
    for player in home_players:
        if player != controlled_player:
            player.call("ai_move", ball.global_position, delta, true)
    for player in away_players:
        player.call("ai_move", ball.global_position, delta, false)

func _check_goals() -> void:
    if ball.global_position.z < -11.9 and absf(ball.global_position.x) < 3.5:
        score_home += 1
        _reset_play("GOAL! BLUE TEAM")
    elif ball.global_position.z > 11.9 and absf(ball.global_position.x) < 3.5:
        score_away += 1
        _reset_play("GOAL! RED TEAM")

func _reset_play(message: String) -> void:
    message_label.text = message
    ball.linear_velocity = Vector3.ZERO
    ball.angular_velocity = Vector3.ZERO
    ball.global_position = Vector3(0, 0.3, 0)
    for player in home_players:
        player.velocity = Vector3.ZERO
    for player in away_players:
        player.velocity = Vector3.ZERO
    get_tree().create_timer(2.0).timeout.connect(func(): message_label.text = "")
