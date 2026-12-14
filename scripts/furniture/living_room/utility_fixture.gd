extends "res://scripts/furniture/furniture_fixture.gd"
## Reuse the existing supplied-face cabinet and lamp state renderer.
var state_renderer: Node2D
var pool: Polygon2D


func setup(spec: Dictionary, common_scale: float) -> void:
    super.setup(spec, common_scale)
    if spec.get("no_collision", false):
        collision.disabled = true
        collision.get_parent().collision_layer = 0
    if spec.get("ground_layer", false):
        z_index = 1
    if spec.get("wall_layer", false):
        z_index = 3
    if spec.kind in ["lamp", "cabinet"]:
        state_renderer = preload("res://scripts/furniture/bedroom/fixture_animation.gd").new()
        add_child(state_renderer)
        state_renderer.setup(self)
        if spec.kind == "lamp":
            state_renderer.glow.color = Color(1.0, .85, .49, .38)
            pool = Polygon2D.new()
            pool.color = Color(1.0, .85, .49, .26)
            pool.z_index = -1
            var points = PackedVector2Array()
            for i in 16:
                points.append(Vector2.from_angle(TAU * i / 16.0) * Vector2(150, 65))
            pool.polygon = points
            add_child(pool)
            pool.hide()


func set_object_state(index: int) -> void:
    object_state = clampi(index, 0, 1)
    if state_renderer:
        state_renderer.set_open(object_state == 1)
    if pool:
        pool.visible = object_state == 1
