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
