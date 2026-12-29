extends RefCounted
class_name FootballTacticalAI

const FORMATIONS := {
    "4-3-3": [
        Vector3(-48.0, 1.1, 0.0),
        Vector3(-34.0, 1.1, -24.0),
        Vector3(-39.0, 1.1, -8.0),
        Vector3(-39.0, 1.1, 8.0),
        Vector3(-34.0, 1.1, 24.0),
        Vector3(-21.0, 1.1, 0.0),
        Vector3(-13.0, 1.1, -13.0),
        Vector3(-13.0, 1.1, 13.0),
        Vector3(-2.0, 1.1, -25.0),
        Vector3(-8.0, 1.1, 0.0),
        Vector3(-2.0, 1.1, 25.0)
    ],
    "4-4-2": [
        Vector3(-48.0, 1.1, 0.0),
        Vector3(-34.0, 1.1, -24.0),
        Vector3(-39.0, 1.1, -8.0),
        Vector3(-39.0, 1.1, 8.0),
        Vector3(-34.0, 1.1, 24.0),
        Vector3(-19.0, 1.1, -25.0),
        Vector3(-19.0, 1.1, -8.0),
        Vector3(-19.0, 1.1, 8.0),
        Vector3(-19.0, 1.1, 25.0),
        Vector3(-5.0, 1.1, -8.0),
        Vector3(-5.0, 1.1, 8.0)
    ],
    "4-2-3-1": [
        Vector3(-48.0, 1.1, 0.0),
        Vector3(-34.0, 1.1, -24.0),
        Vector3(-39.0, 1.1, -8.0),
        Vector3(-39.0, 1.1, 8.0),
        Vector3(-34.0, 1.1, 24.0),
        Vector3(-24.0, 1.1, -9.0),
        Vector3(-24.0, 1.1, 9.0),
        Vector3(-11.0, 1.1, -20.0),
        Vector3(-8.0, 1.1, 0.0),
        Vector3(-11.0, 1.1, 20.0),
        Vector3(-2.0, 1.1, 0.0)
    ],
    "3-5-2": [
        Vector3(-48.0, 1.1, 0.0),
        Vector3(-39.0, 1.1, -18.0),
        Vector3(-41.0, 1.1, 0.0),
        Vector3(-39.0, 1.1, 18.0),
        Vector3(-20.0, 1.1, -29.0),
        Vector3(-22.0, 1.1, -14.0),
        Vector3(-17.0, 1.1, 0.0),
        Vector3(-22.0, 1.1, 14.0),
        Vector3(-20.0, 1.1, 29.0),
        Vector3(-5.0, 1.1, -8.0),
        Vector3(-5.0, 1.1, 8.0)
    ]
}

var formation_name := "4-3-3"

func set_formation(value: String) -> bool:
    if not FORMATIONS.has(value):
        return false
    formation_name = value
    return true

func get_formation_position(slot: int, is_home: bool, ball_position: Vector3) -> Vector3:
    var positions: Array = FORMATIONS[formation_name]
    var index := clampi(slot, 0, positions.size() - 1)
    var base: Vector3 = positions[index]
    if not is_home:
        base.x = -base.x
        base.z = -base.z
    if index == 0:
        var goal_x := -48.0 if is_home else 48.0
        var velocity_bias := clampf((ball_position.z) * 0.12, -2.2, 2.2)
        return Vector3(goal_x, 1.1, clampf(ball_position.z * 0.48 + velocity_bias, -3.2, 3.2))
    var attacking_shift := clampf((ball_position.x if is_home else -ball_position.x) * 0.16, -5.0, 7.0)
    base.x += attacking_shift
    var lateral_shift := clampf(ball_position.z * 0.12, -4.0, 4.0)
    base.z += lateral_shift
    return base

func choose_pressing_player(players: Array, ball_position: Vector3, excluded: Node = null) -> Node3D:
    var selected: Node3D
    var nearest := INF
    for value in players:
        var candidate := value as Node3D
        if candidate == null or candidate == excluded or candidate.get_meta("role", "outfield") == "goalkeeper":
            continue
        var distance := candidate.global_position.distance_squared_to(ball_position)
        if distance < nearest:
            nearest = distance
            selected = candidate
    return selected
