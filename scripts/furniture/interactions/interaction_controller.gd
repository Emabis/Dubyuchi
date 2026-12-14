extends Node
## Limited Phase 4 state machine. Claim -> approach -> enter -> use -> exit.
## Every character travels through a world anchor; furniture geometry is fixed.
signal phase_changed(phase: String)
signal completed(record: Dictionary)
const CHILD_POSE = preload("res://scripts/furniture/interactions/child_pose_adapter.gd")
const TODDLER_POSE = preload("res://scripts/furniture/interactions/toddler_pose_adapter.gd")
var actor: CharacterBody2D
var age: String
var adapter: RefCounted
var fixture: Node2D
var profile: Dictionary
var phase := "IDLE"
var busy := false
var phase_time := 0.0
var elapsed := 0.0
var from: Vector2
var target: Vector2
var stand: Vector2
var use: Vector2
var exit_point: Vector2
var collision_mask_before := 1
var overlay: Node2D
var stool: Sprite2D
var cover_top: Sprite2D
var cover_fill: Sprite2D
var cover_origin := Vector2.ZERO
var max_step := 0.0
var previous_foot: Vector2
var requested_finish := false
var completed_records: Array = []


func setup(base: CharacterBody2D, life_stage: String, motor: Node = null):
    actor = base
    age = life_stage
    adapter = (TODDLER_POSE.new(actor) if age == "toddler" else CHILD_POSE.new(actor, motor))


func request(item: Node2D, sleep_side: String = "left") -> bool:
    if sleep_side == "LEFT_SLEEP_SLOT":
        sleep_side = "left"
    if sleep_side == "RIGHT_SLEEP_SLOT":
        sleep_side = "right"
    if busy or (item.has_meta("occupant") and item.get_meta("occupant") != null):
        return false
    if (
        age == "child"
        and str(item.definition.id) == "BED_01"
        and sleep_side not in ["left", "right"]
    ):
        return false
    profile = item.interaction_profile(age)
    if not profile.available:
        return false
    fixture = item
    fixture.set_meta("occupant", actor)
    busy = true
    requested_finish = false
    elapsed = 0
    max_step = 0
    adapter.begin()
    collision_mask_before = actor.collision_mask
    stand = fixture.anchor_position(profile.entry_anchor, age)
    exit_point = fixture.anchor_position(profile.exit_anchor, age)
    use = fixture.anchor_position(profile.anchor, age) + profile.use_offset * 4
    # Child standard-bed pose only: one pillow-side anchor, same lowered tuck.
    if age == "child" and str(fixture.definition.id) == "BED_01":
        var side_anchor = "SleepLeftPoint" if sleep_side == "left" else "SleepRightPoint"
        use.x = fixture.anchor_position(side_anchor, age).x
        use.y += 16 * fixture.world_factor
        # Enter and leave beside the chosen mattress half, not across the other side.
        if sleep_side == "left":
            stand.x = fixture.global_position.x - absf(stand.x - fixture.global_position.x)
            exit_point.x = stand.x
    previous_foot = adapter.foot_position()
    from = previous_foot
    target = stand
    _phase("APPROACH")
    return true


func _phase(value: String):
    phase = value
    phase_time = 0
    phase_changed.emit(value)


func _physics_process(dt: float):
    if not busy:
        return
    phase_time += dt
    elapsed += dt
    var kind: String = fixture.definition.kind
    var duration: float = 1.15 * profile.timing_scale
    if phase == "APPROACH":
        var delta: Vector2 = target - adapter.foot_position()
        var speed = 40.0 if age == "child" else 52.0
        actor.velocity = delta.normalized() * minf(speed, delta.length() / dt)
        var hit = actor.move_and_collide(actor.velocity * dt)
        adapter.pose("walk", 1, dt)
        if hit != null:
            cancel("Approach blocked")
            return
        if delta.length() < 1.0:
            actor.velocity = Vector2.ZERO
            from = adapter.foot_position()
            target = use
            actor.collision_mask = 0
            if profile.requires_stool:
                _create_stool()
            _phase("ENTER")
    elif phase == "ENTER":
        var t = clampf(phase_time / duration, 0, 1)
        var u = t * t * (3 - 2 * t)
        var p = from.lerp(target, u)
        if kind in ["bed", "bath"] or profile.requires_climb or profile.requires_stool:
            p.y -= sin(t * PI) * (20 if age == "child" else 36)
        adapter.set_foot_position(p)
        if t > 0.35 and overlay == null:
            _make_foreground()
        var pose_name = (
            "sit"
            if kind == "chair" and age == "child"
            else (
                "climb" if kind in ["bed", "bath", "chair"] or profile.requires_stool else "reach"
            )
        )
        adapter.pose("idle" if kind == "bed" and age == "child" else pose_name, t, dt)
        if t >= 1:
            _make_foreground()
            _phase("USE")
    elif phase == "USE":
        var name_ = {
            "chair": "sit", "bed": "sleep", "sink": "wash", "fridge": "reach", "bath": "bath"
        }[kind]
        adapter.pose(name_, minf(phase_time * 4, 1), dt)
        if kind == "fridge":
            fixture.set_object_state(mini(3, int(phase_time * 7)))
        if kind == "sink":
            _water_frame(true, int(phase_time * 5) % 3)
        if kind == "bath":
            _water_frame(true, int(phase_time * 4) % 3)
        if phase_time >= 3.0 or requested_finish:
            _phase("FINISH")
    elif phase == "FINISH":
        if kind == "fridge":
            fixture.set_object_state(maxi(0, 3 - int(phase_time * 7)))
        if kind == "sink":
            _water_frame(false, 0)
        adapter.pose(
            {
                "chair": "sit",
                "fridge": "reach",
                "sink": "wash",
                "bath": "bath",
                "bed": "idle" if age == "child" else "sleep"
            }[kind],
            maxf(0, 1 - phase_time * 2),
            dt
        )
        if phase_time >= 0.75:
            from = adapter.foot_position()
            target = stand
            _phase("EXIT")
    elif phase == "EXIT":
        var t = clampf(phase_time / duration, 0, 1)
        var u = t * t * (3 - 2 * t)
        var p = from.lerp(target, u)
        if kind in ["bed", "bath"] or profile.requires_climb or profile.requires_stool:
            p.y -= sin(t * PI) * (20 if age == "child" else 36)
        if t > 0.65:
            _clear_foreground()
        adapter.set_foot_position(p)
        adapter.pose(
            (
                "idle"
                if kind == "bed" and age == "child"
                else ("sit" if kind == "chair" and age == "child" else "climb")
            ),
            1 - t,
            dt
        )
        if t >= 1:
            adapter.pose("idle", 0)
            actor.collision_mask = collision_mask_before
            from = adapter.foot_position()
            target = exit_point
            _phase("RETURN")
    elif phase == "RETURN":
        var delta = target - adapter.foot_position()
        actor.velocity = delta.normalized() * minf(40, delta.length() / dt)
        actor.move_and_collide(actor.velocity * dt)
        adapter.pose("walk", 1, dt)
        if delta.length() < 1:
            _finish(true, "")
    var foot: Vector2 = adapter.foot_position()
    max_step = maxf(max_step, foot.distance_to(previous_foot))
    previous_foot = foot


func _process(_delta: float):
    if busy:
        # Occupants are between the base and an exact supplied-pixel foreground.
        actor.z_index = fixture.z_index + 24
        if overlay:
            overlay.z_index = actor.z_index + 24
        if cover_top:
            var cover_amount = 1.0
            if phase == "ENTER":
                cover_amount = clampf(
                    (phase_time / (1.15 * profile.timing_scale) - 0.35) / 0.65, 0, 1
                )
            if phase == "EXIT":
                cover_amount = 1.0 - clampf(phase_time / (1.15 * profile.timing_scale) / 0.65, 0, 1)
            cover_top.position = cover_origin - Vector2(0, roundf(14 * cover_amount) * 4)
            cover_fill.visible = cover_amount > 0.1


func _make_foreground():
    if overlay != null:
        return
    if fixture.definition.kind not in ["bed", "bath"]:
        return
    overlay = Node2D.new()
    get_parent().add_child(overlay)
    overlay.global_position = fixture.global_position
    if fixture.definition.kind == "bed":
        for i in range(2, fixture.sprites.size()):
            var copy = fixture.sprites[i].duplicate()
            overlay.add_child(copy)
            if age == "toddler" and i == 2:
                cover_top = copy
                cover_origin = copy.position
        if age == "toddler":
            # Pull up the supplied fabric for the smaller sleeper; the bed and
            # its approved resting blanket are restored unchanged on exit.
            cover_fill = fixture.sprites[3].duplicate()
            overlay.add_child(cover_fill)
            cover_fill.position = cover_origin
            var fill_tex = cover_fill.texture.duplicate()
            fill_tex.region.size.y = 18
            cover_fill.texture = fill_tex
            overlay.move_child(cover_top, overlay.get_child_count() - 1)
    else:
        _update_bath_foreground()


func _update_bath_foreground():
    if overlay == null:
        return
    for node in overlay.get_children():
        node.queue_free()
    var source = fixture.sprites[0]
    var atlas = source.texture.duplicate()
    var waterline = 69 if age == "toddler" else 70
    atlas.region.position.y += waterline
    atlas.region.size.y -= waterline
    var sprite = Sprite2D.new()
    sprite.texture = atlas
    sprite.centered = false
    sprite.position = source.position + Vector2(0, waterline * fixture.world_factor)
    sprite.scale = source.scale
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    overlay.add_child(sprite)
    # A one-source-pixel, water-colored transition softens the clothing boundary.
    # It sits below the face, above any underwater clothing, and never edits assets.
    var veil_tex = source.texture.duplicate()
    veil_tex.region = Rect2(veil_tex.region.position + Vector2(21, waterline - 1), Vector2(51, 1))
    var veil = Sprite2D.new()
    veil.texture = veil_tex
    veil.centered = false
    veil.position = source.position + Vector2(21, waterline - 1) * fixture.world_factor
    veil.scale = source.scale
    veil.modulate.a = 0.88
    veil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    overlay.add_child(veil)


func _clear_foreground():
    if overlay:
        overlay.queue_free()
        overlay = null
    cover_top = null
    cover_fill = null


func _water_frame(running: bool, index: int):
    var anim = fixture.definition.animation
    var row = 0
    if fixture.definition.kind == "sink":
        row = 0 if running else 2
    var frame_index = index if running else 0
    var old = fixture.sprites[0].texture as AtlasTexture
    var rect = Rect2(frame_index * anim.cell[0], row * anim.cell[1], anim.cell[0], anim.cell[1])
    if old.region == rect:
        return
    var texture = old.duplicate()
    texture.region = rect
    fixture.sprites[0].texture = texture
    if fixture.definition.kind == "bath":
        _update_bath_foreground()


func _create_stool():
    if fixture.has_meta("access_stool"):
        stool = fixture.get_meta("access_stool")
        return
    # Complete supplied stool, a separate access object at normal pack scale.
    var atlas = AtlasTexture.new()
    atlas.atlas = load("res://assets/modern_interiors/licensed/Theme_Sorter_MV/Basement_02.png")
    atlas.region = Rect2(624, 288, 48, 96)
    stool = Sprite2D.new()
    stool.texture = atlas
    stool.centered = false
    stool.scale = Vector2.ONE * 4
    stool.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    fixture.add_child(stool)
    stool.position = Vector2(-24, -62) * 4
    stool.z_index = 8
    fixture.set_meta("access_stool", stool)
    var solid = StaticBody2D.new()
    stool.add_child(solid)
    var collision = CollisionShape2D.new()
    var shape = RectangleShape2D.new()
    shape.size = Vector2(28, 4)
    collision.shape = shape
    collision.position = Vector2(24, 82)
    solid.add_child(collision)


func cancel(reason: String):
    if not busy:
        return
    _finish(false, reason)


func _finish(success: bool, reason: String):
    _clear_foreground()
    actor.collision_mask = collision_mask_before
    actor.velocity = Vector2.ZERO
    adapter.finish()
    fixture.set_meta("occupant", null)
    if fixture.definition.kind == "fridge":
        fixture.set_object_state(0)
    var record = {
        "age": age,
        "object": str(fixture.name),
        "success": success,
        "reason": reason,
        "elapsed": elapsed,
        "max_frame_travel": max_step,
        "end_foot": str(adapter.foot_position()),
        "exit_anchor_error": adapter.foot_position().distance_to(exit_point),
        "motor_resumed": true
    }
    completed_records.append(record)
    busy = false
    _phase("IDLE")
    completed.emit(record)


func _exit_tree():
    if busy and is_instance_valid(actor):
        _clear_foreground()
        actor.collision_mask = collision_mask_before
        adapter.finish()
        if is_instance_valid(fixture):
            fixture.set_meta("occupant", null)
