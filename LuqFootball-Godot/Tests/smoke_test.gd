extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed := load("res://Scenes/Main.tscn") as PackedScene
    if packed == null:
        _fail("Main.tscn did not load.")
        return
    var game := packed.instantiate()
    root.add_child(game)
    await process_frame
    await game._start_match()
    await process_frame
    if not game.world_ready:
        _fail("World did not finish loading.")
        return
    var footballers := game.get_tree().get_nodes_in_group("footballers")
    if footballers.size() != 22:
        _fail("Expected 22 footballers, found %d." % footballers.size())
        return
    var tactical_ai = load("res://Scripts/FootballTacticalAI.gd").new()
    for formation in ["4-3-3", "4-4-2", "4-2-3-1", "3-5-2"]:
        if not tactical_ai.set_formation(formation):
            _fail("Formation was not accepted: " + formation)
            return
        var home_target: Vector3 = tactical_ai.get_formation_position(9, true, Vector3.ZERO)
        var away_target: Vector3 = tactical_ai.get_formation_position(9, false, Vector3.ZERO)
        if home_target.x >= 0.0 or away_target.x <= 0.0:
            _fail("Formation did not mirror the two teams correctly: " + formation)
            return
    tactical_ai.set_formation("4-3-3")
    var goalkeeper_count := 0
    for footballer in footballers:
        if footballer.get_meta("role", "outfield") == "goalkeeper":
            goalkeeper_count += 1
    if goalkeeper_count != 2:
        _fail("Expected one goalkeeper per team, found %d." % goalkeeper_count)
        return
    var away_team: Array = []
    for footballer in footballers:
        if not footballer.get_meta("home_team", false):
            away_team.append(footballer)
    var pressing_player: Node3D = tactical_ai.choose_pressing_player(away_team, game.away_player.global_position)
    if pressing_player != game.away_player:
        _fail("Pressing AI did not select the closest available outfield player.")
        return
    var grass_shader := load("res://Assets/Shaders/pitch_grass.gdshader") as Shader
    if grass_shader == null:
        _fail("Procedural pitch grass shader did not load.")
        return
    if not is_instance_valid(game.ball):
        _fail("Football rigid body was not created.")
        return
    var model := game.player.get("model_instance") as Node3D
    if model == null or model.get_child_count() == 0:
        _fail("Rigged player model did not instantiate.")
        return
    var animation_tree := game.player.get("animation_tree") as AnimationTree
    if animation_tree == null or not animation_tree.active:
        _fail("Player AnimationTree is missing or inactive.")
        return
    game.ball.freeze = false
    game.ball.sleeping = false
    await process_frame
    game._kick(Vector3.RIGHT, 7.0, 0.12)
    for frame_index in range(5):
        await physics_frame
    if game.ball.linear_velocity.length() < 0.1:
        _fail("Ball impulse did not produce movement.")
        return
    game.ball.linear_velocity = Vector3.ZERO
    game.ball.angular_velocity = Vector3.ZERO
    game.ball.global_position = game.away_player.global_position + Vector3(0.0, 0.4, 0.0)
    game._ai_play_ball(game.away_player, away_team, false)
    await physics_frame
    if game.ball.linear_velocity.length() < 0.1:
        _fail("Autonomous AI passing decision did not move the ball.")
        return
    game.ball.global_position = Vector3(54.0, 1.0, 0.0)
    game._check_goal()
    if game.home_score != 1 or not game.kickoff_active:
        _fail("Goal detection or kickoff reset failed.")
        return
    game._return_to_menu()
    if game.match_running:
        _fail("Return-to-menu did not stop the match.")
        return
    print("LUQFOOTBALL_SMOKE_TEST_OK")
    quit(0)

func _fail(message: String) -> void:
    push_error("LUQFOOTBALL_SMOKE_TEST_FAILED: " + message)
    quit(1)
