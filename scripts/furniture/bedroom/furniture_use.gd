extends Node
## Bedroom-only use controller; approved movement, needs, inventory and save code are untouched.
const CHILD_POSE = preload("res://scripts/furniture/bedroom/bedroom_pose.gd")
const TODDLER_POSE = preload("res://scripts/furniture/interactions/toddler_pose_adapter.gd")
var actor: CharacterBody2D
var adapter: RefCounted
var age: String
var fixture: Node2D
var busy := false
var phase := "IDLE"
var time := 0.0
var entry: Vector2
var use: Vector2
var exit_point: Vector2
var start: Vector2
var previous_collision: int
var action: String
var completed_records: Array = []
var phases: Array = []
var chair_front: Sprite2D
# Main-game state retention; null preserves the approved debug-room cycle.
var keep_open_after_use: Variant = null


func setup(base: CharacterBody2D, life_stage: String, motor: Node = null):
    actor = base
    age = life_stage
    adapter = CHILD_POSE.new(base, motor) if age == "child" else TODDLER_POSE.new(base)


func request(item: Node2D) -> bool:
    if busy or not item.definition.has("bedroom_action") or age not in item.definition.test_ages:
        return false
    fixture = item
    action = str(item.definition.bedroom_action)
    if action in ["static", "divider", "desk_link"]:
        return false
    if item.has_meta("occupant") and item.get_meta("occupant") != null:
        return false
    busy = true
    phases = []
    item.set_meta("occupant", actor)
    adapter.begin()
    previous_collision = actor.collision_mask
    entry = item.anchor_position("StandPoint", age)
    exit_point = item.anchor_position("ExitPoint", age)
    use = entry
    if action in ["sit", "desk_sit"]:
        use = (
            item.anchor_position("SitPoint", age)
            + Vector2(0, 13 if age == "child" else 19) * item.world_factor
        )
    if action == "walk_over":
        use = entry - Vector2(0, 440)
    if action == "sit" and age == "child" and str(fixture.definition.id) == "BEDROOM_CHAIR_01":
        entry = fixture.global_position + Vector2(0, 16) * fixture.world_factor
        use = fixture.anchor_position("SitPoint", age) + Vector2(0, 19) * fixture.world_factor
    _phase("APPROACH")
    return true


func _phase(value: String):
    phase = value
    time = 0
    phases.append(value)
    start = adapter.foot_position()


func _physics_process(dt: float):
    if not busy:
        return
    time += dt
    if phase == "APPROACH":
        var delta = entry - adapter.foot_position()
        if delta.length() < 1:
            actor.velocity = Vector2.ZERO
            _phase("ENTER")
            return
        var hit = actor.move_and_collide(delta.normalized() * minf(60 * dt, delta.length()))
        adapter.pose("walk", 1, dt)
        if hit:
            _finish(false, "Approach blocked")
    elif phase == "ENTER":
        var t = clampf(
            (
                time
                / (
                    2.4
                    if (
                        action == "sit"
                        and age == "child"
                        and str(fixture.definition.id) == "BEDROOM_CHAIR_01"
                    )
                    else 1.2
                )
            ),
            0,
            1
        )
        if action in ["sit", "desk_sit"]:
            actor.collision_mask = 0
            adapter.set_foot_position(start.lerp(use, smoothstep(0, 1, t)))
            if (
                action == "sit"
                and age == "child"
                and str(fixture.definition.id) == "BEDROOM_CHAIR_01"
            ):
                var lip = use - Vector2(0, 24)
                if t < 0.48:
                    adapter.set_foot_position(start.lerp(lip, t / 0.48))
                    adapter.pose("walk", 1, dt)
                else:
                    var settle = (t - 0.48) / 0.52
                    adapter.set_foot_position(lip.lerp(use, smoothstep(0, 1, settle)))
                    _sit(settle, dt)
            else:
                _sit(t, dt)
            if t > 0.5:
                _chair_layer()
        else:
            _use_pose(dt)
        if t >= 1:
            _open(true)
            _phase("OPEN")
    elif phase == "OPEN":
        _use_pose(dt)
        if time >= 0.8:
            _phase("USE")
    elif phase == "USE":
        if action == "walk_over":
            var delta = use - adapter.foot_position()
            var hit = actor.move_and_collide(delta.normalized() * minf(80 * dt, delta.length()))
            adapter.pose("walk", 1, dt)
            if hit:
                _finish(false, "Rug blocks passage")
                return
            if delta.length() > 1:
                return
        else:
            _use_pose(dt)
        if (
            time
            >= (
                2.7
                if (
                    action == "sit"
                    and age == "child"
                    and str(fixture.definition.id) == "BEDROOM_CHAIR_01"
                )
                else 1.7
            )
        ):
            _open(false)
            _phase("CLOSE")
    elif phase == "CLOSE":
        _use_pose(dt)
        if time >= 0.8:
            _phase("EXIT")
    elif phase == "EXIT":
        var t = clampf(
            (
                time
                / (
                    2.4
                    if (
                        action == "sit"
                        and age == "child"
                        and str(fixture.definition.id) == "BEDROOM_CHAIR_01"
                    )
                    else 1.2
                )
            ),
            0,
            1
        )
        if action in ["sit", "desk_sit"]:
            adapter.set_foot_position(start.lerp(entry, smoothstep(0, 1, t)))
            _sit(1 - t, dt)
            if (
                action == "sit"
                and age == "child"
                and str(fixture.definition.id) == "BEDROOM_CHAIR_01"
            ):
                var lip = use - Vector2(0, 24)
                if t < 0.52:
                    adapter.set_foot_position(start.lerp(lip, smoothstep(0, 1, t / 0.52)))
                    _sit(1 - t / 0.52, dt)
                else:
                    adapter.set_foot_position(lip.lerp(entry, (t - 0.52) / 0.48))
                    adapter.pose("walk", 1, dt)
            if t > 0.5:
                _clear_chair()
        else:
            adapter.pose("idle", 0, dt)
        if t >= 1:
            actor.collision_mask = previous_collision
            _phase("RETURN")
    elif phase == "RETURN":
        var delta = exit_point - adapter.foot_position()
        if delta.length() < 1:
            _finish(true, "")
            return
        var hit = actor.move_and_collide(delta.normalized() * minf(70 * dt, delta.length()))
        adapter.pose("walk", 1, dt)
        if hit:
            _finish(false, "Exit blocked")


func _sit(t: float, dt: float):
    adapter.pose(
        ("desk_sit" if action == "desk_sit" else "bedroom_sit") if age == "child" else "sit", t, dt
    )
    if age == "toddler" and action == "desk_sit":
        actor.set_human_hair_back_view_enabled(true)


func _use_pose(dt: float):
    if action in ["sit", "desk_sit"]:
        _sit(1, dt)
    elif action == "walk_over":
        adapter.pose("idle", 0, dt)
    elif action in ["mirror", "browse"]:
        adapter.pose("idle", 0, dt)
        if age == "child":
            adapter.motor._hair.set_back_view(true)
        else:
            actor.set_human_hair_back_view_enabled(true)
    else:
        adapter.pose("reach" if age == "child" else "wash", 1, dt)


func _open(value: bool):
    if fixture.has_meta("physical_animation"):
        fixture.get_meta("physical_animation").set_open(
            value if keep_open_after_use == null else bool(keep_open_after_use)
        )
    elif fixture.has_meta("bedroom_storage"):
        fixture.get_meta("bedroom_storage").set_open(value)


func _chair_layer():
    if chair_front or not fixture.definition.has("chair_front"):
        return
    var r = fixture.definition.chair_front
    var source = fixture.sprites[0]
    chair_front = Sprite2D.new()
    chair_front.centered = false
    chair_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var tex = source.texture.duplicate()
    tex.region = Rect2(tex.region.position + Vector2(r[0], r[1]), Vector2(r[2], r[3]))
    chair_front.texture = tex
    chair_front.scale = source.scale
    get_parent().add_child(chair_front)
    chair_front.global_position = (
        fixture.global_position + source.position + Vector2(r[0], r[1]) * fixture.world_factor
    )


func _clear_chair():
    if chair_front:
        chair_front.queue_free()
        chair_front = null


func _process(_dt: float):
    if busy:
        actor.z_index = fixture.z_index + 24
        if fixture.definition.has("interaction_depth_peer"):
            var peer = fixture.get_parent().get_node_or_null(
                str(fixture.definition.interaction_depth_peer)
            )
            if peer:
                actor.z_index = maxi(actor.z_index, peer.z_index + 24)
        if chair_front:
            chair_front.z_index = actor.z_index + 24


func _finish(success: bool, reason: String):
    _clear_chair()
    actor.velocity = Vector2.ZERO
    actor.collision_mask = previous_collision
    adapter.finish()
    _open(false)
    fixture.set_meta("occupant", null)
    var record = {
        "age": age,
        "object": str(fixture.name),
        "action": action,
        "success": success,
        "reason": reason,
        "exit_anchor_error": adapter.foot_position().distance_to(exit_point),
        "phases": phases.duplicate(),
        "source_scale": fixture.world_factor
    }
    if fixture.has_meta("physical_animation"):
        record.visible_states = fixture.get_meta("physical_animation").observed.duplicate()
    if action == "desk_sit":
        record.facing = "toward_desk_back_view"
    completed_records.append(record)
    busy = false
    phase = "IDLE"
    keep_open_after_use = null


func cancel():
    if busy:
        _finish(false, "Cancelled")


func _exit_tree():
    if busy and is_instance_valid(actor):
        _finish(false, "Room exit")
