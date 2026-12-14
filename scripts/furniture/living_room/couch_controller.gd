extends "res://scripts/furniture/interactions/interaction_controller.gd"
## Living Room seating. Existing Child seated contour and Toddler mesh remain unchanged.
var phases: Array = []
var lip: Vector2
var pose_amount := 0.0


func setup(base: CharacterBody2D, life_stage: String, movement: Node = null):
    actor = base
    age = life_stage
    adapter = (
        preload("res://scripts/furniture/bedroom/bedroom_pose.gd").new(actor, movement)
        if age == "child"
        else preload("res://scripts/furniture/interactions/toddler_pose_adapter.gd").new(actor)
    )


func request(item: Node2D, _side: String = "") -> bool:
    if (
        busy
        or item.definition.kind not in ["couch", "chair"]
        or age not in item.definition.test_ages
    ):
        return false
    if item.has_meta("occupant") and item.get_meta("occupant") != null:
        return false
    fixture = item
    fixture.set_meta("occupant", actor)
    busy = true
    requested_finish = false
    elapsed = 0
    max_step = 0
    phases = []
    adapter.begin()
    collision_mask_before = actor.collision_mask
    stand = item.anchor_position("StandPoint", age)
    exit_point = item.anchor_position("ExitPoint", age)
    var offset = item.definition.seat_offsets[age]
    use = item.anchor_position("SitPoint", age) + Vector2(offset[0], offset[1]) * item.world_factor
    lip = use - Vector2(0, 24)
    previous_foot = adapter.foot_position()
    target = stand
    _phase("APPROACH")
    return true


func _phase(value: String):
    super._phase(value)
    from = adapter.foot_position()
    if value != "IDLE":
        phases.append(value)


func sit(amount: float, dt: float):
    pose_amount = amount
    adapter.pose("bedroom_sit" if age == "child" else "sit", amount, dt)


func walk(dt: float, back: bool):
    adapter.pose("walk", 1, dt)
    if age == "child":
        adapter.motor._hair.set_back_view(back)
    else:
        actor.set_human_hair_back_view_enabled(back)


func _physics_process(dt: float):
    if not busy:
        return
    elapsed += dt
    phase_time += dt
    if phase in ["APPROACH", "EXIT"]:
        var delta = target - adapter.foot_position()
        if delta.length() < 1:
            actor.velocity = Vector2.ZERO
            if phase == "EXIT":
                _finish(true, "")
                return
            _phase("ALIGN")
            return
        var step = (
            delta.normalized() * minf((40.0 if age == "child" else 52.0) * dt, delta.length())
        )
        actor.velocity = step / dt
        var hit = actor.move_and_collide(step)
        walk(dt, phase == "APPROACH")
        if hit:
            _finish(false, "Path blocked")
            return
    elif phase == "ALIGN":
        adapter.pose("idle", 0, dt)
        if age == "toddler":
            actor.set_human_hair_back_view_enabled(false)
        if phase_time > .3:
            actor.collision_mask = 0
            _phase("SIT_DOWN")
    elif phase == "SIT_DOWN":
        var t = clampf(phase_time / (2.4 if age == "child" else 2.8), 0, 1)
        if t < .52:
            adapter.set_foot_position(from.lerp(lip, smoothstep(0, 1, t / .52)))
            sit(t * .9, dt)
        else:
            adapter.set_foot_position(lip.lerp(use, smoothstep(0, 1, (t - .52) / .48)))
            sit(.47 + .53 * (t - .52) / .48, dt)
        if t >= 1:
            _phase("SEATED_IDLE")
    elif phase == "SEATED_IDLE":
        adapter.set_foot_position(use)
        sit(1, dt)
        if phase_time > 3.5 or requested_finish:
            _phase("STAND_UP")
    elif phase == "STAND_UP":
        var t = clampf(phase_time / (2.4 if age == "child" else 2.8), 0, 1)
        if t < .48:
            adapter.set_foot_position(from.lerp(lip, smoothstep(0, 1, t / .48)))
            sit(1 - .53 * t / .48, dt)
        else:
            adapter.set_foot_position(lip.lerp(stand, smoothstep(0, 1, (t - .48) / .52)))
            sit(.47 * (1 - (t - .48) / .52), dt)
        if t >= 1:
            actor.collision_mask = collision_mask_before
            target = exit_point
            _phase("EXIT")
    var foot = adapter.foot_position()
    max_step = maxf(max_step, foot.distance_to(previous_foot))
    previous_foot = foot


func _process(_dt: float):
    if busy:
        actor.z_index = fixture.z_index + 24


func _finish(success: bool, reason: String):
    super._finish(success, reason)
    completed_records.back()["phases"] = phases.duplicate()
    completed_records.back()["world_scale"] = fixture.world_factor
    completed_records.back()["seated_foot_anchor"] = str(use)
    pose_amount = 0
