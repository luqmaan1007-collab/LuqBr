extends Node3D

const FIELD_LENGTH := 104.0
const FIELD_WIDTH := 68.0
const PLAYER_SPEED := 8.0
const SPRINT_SPEED := 12.5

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

func _ready() -> void:
    _build_world()
    _build_hud()
    _reset_positions()

func _physics_process(delta: float) -> void:
    if match_running:
        match_time += delta
    _move_player(delta)
    _move_opponent(delta)
    _check_goal()

func _process(_delta: float) -> void:
    if is_instance_valid(score_label):
        var total := int(match_time)
        score_label.text = "%d  -  %d     %02d:%02d" % [home_score, away_score, total / 60, total % 60]

func _build_world() -> void:
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52, -28, 0)
    sun.light_energy = 1.25
    add_child(sun)

    var camera := Camera3D.new()
    camera.position = Vector3(0, 68, -82)
    camera.rotation_degrees = Vector3(-38, 0, 0)
    camera.current = true
    camera.fov = 52
    add_child(camera)

    _make_box("Pitch", Vector3(0, -0.3, 0), Vector3(FIELD_LENGTH, 0.6, FIELD_WIDTH), Color(0.07, 0.34, 0.13))
    for stripe in range(8):
        var z := -FIELD_WIDTH / 2.0 + (stripe + 0.5) * FIELD_WIDTH / 8.0
        if stripe % 2 == 0:
            _make_box("GrassStripe", Vector3(0, 0.012, z), Vector3(FIELD_LENGTH, 0.025, FIELD_WIDTH / 8.0), Color(0.09, 0.40, 0.16))
    _make_box("HalfwayLine", Vector3(0, 0.025, 0), Vector3(0.12, 0.035, FIELD_WIDTH), Color.WHITE)
    _make_cylinder("CenterCircle", Vector3(0, 0.035, 0), 9.15, 0.035, Color.WHITE)
    _make_box("NorthStand", Vector3(0, 4, 37), Vector3(112, 8, 3), Color(0.12, 0.15, 0.2))
    _make_box("SouthStand", Vector3(0, 4, -37), Vector3(112, 8, 3), Color(0.12, 0.15, 0.2))
    _make_goal(-1)
    _make_goal(1)

    player = _make_player("HomePlayer", Vector3(-12, 1.1, 0), Color(0.08, 0.25, 0.95))
    opponent = _make_player("AwayPlayer", Vector3(12, 1.1, 0), Color(0.9, 0.08, 0.07))
    for i in range(9):
        _make_player("HomeTeammate", Vector3(-25 + (i % 3) * 8, 1.1, -24 + (i / 3) * 12), Color(0.08, 0.25, 0.95), false)
        _make_player("AwayTeammate", Vector3(25 - (i % 3) * 8, 1.1, 24 - (i / 3) * 12), Color(0.9, 0.08, 0.07), false)

    ball = RigidBody3D.new()
    ball.name = "Football"
    ball.position = Vector3(0, 1.2, 0)
    ball.mass = 0.43
    ball.linear_damp = 0.12
    ball.angular_damp = 0.08
    var ball_mesh := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.36
    sphere.height = 0.72
    ball_mesh.mesh = sphere
    ball_mesh.material_override = _material(Color.WHITE)
    ball.add_child(ball_mesh)
    var ball_shape := CollisionShape3D.new()
    var sphere_shape := SphereShape3D.new()
    sphere_shape.radius = 0.36
    ball_shape.shape = sphere_shape
    ball.add_child(ball_shape)
    add_child(ball)

func _make_player(label: String, pos: Vector3, color: Color, controllable := true) -> CharacterBody3D:
    var body := CharacterBody3D.new()
    body.name = label
    body.position = pos
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.52
    capsule.height = 2.0
    var mesh := MeshInstance3D.new()
    mesh.mesh = capsule
    mesh.material_override = _material(color)
    body.add_child(mesh)
    var shape := CollisionShape3D.new()
    var capsule_shape := CapsuleShape3D.new()
    capsule_shape.radius = 0.52
    capsule_shape.height = 2.0
    shape.shape = capsule_shape
    body.add_child(shape)
    body.set_meta("controllable", controllable)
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
    for z in [-7.0, 7.0]:
        _make_box("GoalPost", Vector3(x, 2, z), Vector3(0.25, 4, 0.25), Color.WHITE)
    _make_box("GoalBar", Vector3(x, 4, 0), Vector3(0.25, 0.25, 14), Color.WHITE)
    _make_box("GoalNetBack", Vector3(x + side * 2, 1.8, 0), Vector3(0.12, 3.6, 14), Color(0.8, 0.85, 0.9, 0.25))

func _material(color: Color) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.78
    return mat

func _move_player(delta: float) -> void:
    if not is_instance_valid(player):
        return
    var input := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
    )
    if joystick_vector.length() > input.length():
        input = joystick_vector
    var direction := Vector3(input.x, 0, input.y).normalized()
    var speed := SPRINT_SPEED if sprinting or Input.is_action_pressed("sprint") else PLAYER_SPEED
    player.velocity.x = direction.x * speed
    player.velocity.z = direction.z * speed
    player.velocity.y -= 24.0 * delta
    player.move_and_slide()
    player.position.x = clampf(player.position.x, -FIELD_LENGTH / 2.0 + 1, FIELD_LENGTH / 2.0 - 1)
    player.position.z = clampf(player.position.z, -FIELD_WIDTH / 2.0 + 1, FIELD_WIDTH / 2.0 - 1)
    if direction.length() > 0.1:
        player.rotation.y = atan2(direction.x, direction.z)

func _move_opponent(delta: float) -> void:
    if not is_instance_valid(opponent) or not is_instance_valid(ball):
        return
    var target := ball.global_position
    target.y = opponent.global_position.y
    var direction := target - opponent.global_position
    if direction.length() > 2.0:
        opponent.velocity.x = direction.normalized().x * 5.2
        opponent.velocity.z = direction.normalized().z * 5.2
        opponent.move_and_slide()
    if direction.length() < 2.5 and ball.global_position.x < 49:
        _kick(Vector3.RIGHT, 10.5, 0.16)
    if direction.length() > 0.1:
        opponent.rotation.y = atan2(direction.x, direction.z)

func _kick(direction: Vector3, power: float, lift: float) -> void:
    if is_instance_valid(ball):
        ball.apply_central_impulse((direction.normalized() + Vector3.UP * lift).normalized() * power)

func pass_ball() -> void:
    if player.global_position.distance_to(ball.global_position) < 3.5:
        _kick(-player.global_transform.basis.z, 8.0, 0.08)

func shoot_ball() -> void:
    if player.global_position.distance_to(ball.global_position) < 4.0:
        _kick(Vector3(1, 0.28, 0.12), 19.0, 0.24)

func _check_goal() -> void:
    if ball.global_position.x > 53:
        home_score += 1
        _reset_positions()
    elif ball.global_position.x < -53:
        away_score += 1
        _reset_positions()

func _reset_positions() -> void:
    if is_instance_valid(ball):
        ball.linear_velocity = Vector3.ZERO
        ball.angular_velocity = Vector3.ZERO
        ball.global_position = Vector3(0, 1.2, 0)
    if is_instance_valid(player):
        player.global_position = Vector3(-12, 1.1, 0)
    if is_instance_valid(opponent):
        opponent.global_position = Vector3(12, 1.1, 0)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.anchor_left = 0.37
    panel.anchor_right = 0.63
    panel.offset_top = 12
    panel.offset_bottom = 70
    layer.add_child(panel)
    score_label = Label.new()
    score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    score_label.add_theme_font_size_override("font_size", 28)
    panel.add_child(score_label)

    var pass_button := _make_button("PASS")
    pass_button.anchor_left = 0.58
    pass_button.anchor_right = 0.72
    pass_button.anchor_top = 0.82
    pass_button.anchor_bottom = 0.96
    pass_button.pressed.connect(pass_ball)
    layer.add_child(pass_button)

    var shoot_button := _make_button("SHOOT")
    shoot_button.anchor_left = 0.74
    shoot_button.anchor_right = 0.89
    shoot_button.anchor_top = 0.78
    shoot_button.anchor_bottom = 0.96
    shoot_button.pressed.connect(shoot_ball)
    layer.add_child(shoot_button)

    var sprint_button := _make_button("SPRINT")
    sprint_button.anchor_left = 0.89
    sprint_button.anchor_right = 0.99
    sprint_button.anchor_top = 0.84
    sprint_button.anchor_bottom = 0.96
    sprint_button.toggle_mode = true
    sprint_button.toggled.connect(func(value: bool): sprinting = value)
    layer.add_child(sprint_button)

func _make_button(label: String) -> Button:
    var button := Button.new()
    button.text = label
    button.add_theme_font_size_override("font_size", 20)
    button.focus_mode = Control.FOCUS_NONE
    return button

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < get_viewport().get_visible_rect().size.x * 0.52:
            joystick_finger = event.index
            joystick_origin = event.position
            joystick_vector = Vector2.ZERO
        elif not event.pressed and event.index == joystick_finger:
            joystick_finger = -1
            joystick_vector = Vector2.ZERO
    elif event is InputEventScreenDrag and event.index == joystick_finger:
        joystick_vector = ((event.position - joystick_origin) / 85.0).limit_length(1.0)
