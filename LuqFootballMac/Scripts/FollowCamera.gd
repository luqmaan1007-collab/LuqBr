extends Camera3D

@export var target_path: NodePath
var target: Node3D

func _ready() -> void:
    target = get_node_or_null(target_path)
    fov = 52.0

func _process(delta: float) -> void:
    if target:
        var desired := target.global_position + Vector3(0, 13.5, 18.5)
        global_position = global_position.lerp(desired, 2.8 * delta)
        look_at(target.global_position + Vector3(0, 0.85, 0), Vector3.UP)
