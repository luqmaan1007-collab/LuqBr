extends RigidBody3D

func _ready() -> void:
    var ball_material := StandardMaterial3D.new()
    ball_material.albedo_color = Color(0.96, 0.96, 0.91)
    ball_material.roughness = 0.38
    var sphere := SphereMesh.new()
    sphere.radius = 0.28
    sphere.height = 0.56
    var visual := MeshInstance3D.new()
    visual.mesh = sphere
    visual.material_override = ball_material
    add_child(visual)
    var seam_material := StandardMaterial3D.new()
    seam_material.albedo_color = Color(0.08, 0.08, 0.075)
    for angle in range(5):
        var seam := MeshInstance3D.new()
        var torus := TorusMesh.new()
        torus.inner_radius = 0.274
        torus.outer_radius = 0.281
        seam.mesh = torus
        seam.rotation = Vector3(deg_to_rad(90.0), deg_to_rad(angle * 36.0), deg_to_rad(angle * 27.0))
        seam.material_override = seam_material
        add_child(seam)
    var collision := CollisionShape3D.new()
    var shape := SphereShape3D.new()
    shape.radius = 0.28
    collision.shape = shape
    add_child(collision)
    mass = 0.43
    linear_damp = 0.48
    angular_damp = 0.28
    var physics := PhysicsMaterial.new()
    physics.bounce = 0.42
    physics.friction = 0.58
    physics_material_override = physics
