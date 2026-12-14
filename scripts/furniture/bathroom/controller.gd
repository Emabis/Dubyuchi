extends "res://scripts/furniture/interactions/interaction_controller.gd"
## Reuses the existing claim, adapter, cleanup and record architecture.
## Bathroom transitions use furniture-local anchors and explicit support phases.
var action := ""
var trace: Array = []
var sit_amount := 0.0
var shadow_before := true


func setup(base: CharacterBody2D, life_stage: String, motor: Node = null):
    actor = base
    age = life_stage
    adapter = (
        preload("res://scripts/furniture/interactions/toddler_pose_adapter.gd").new(actor)
        if age == "toddler"
        else preload("res://scripts/furniture/bathroom/child_pose.gd").new(actor, motor)
    )


func request(item: Node2D, _slot: String = "") -> bool:
    profile = preload("res://scripts/furniture/bathroom/profile.gd").get_profile(item, age)
    if (
        busy
        or not profile.available
        or (item.has_meta("occupant") and item.get_meta("occupant") != null)
    ):
        return false
    fixture = item
    action = "storage" if _slot == "storage" else item.definition.bathroom_action
    fixture.set_meta("occupant", actor)
    busy = true
    requested_finish = false
    elapsed = 0
    max_step = 0
    trace = []
    sit_amount = 0
    adapter.begin()
    collision_mask_before = actor.collision_mask
    stand = item.anchor_position(
        "CabinetPoint" if _slot == "storage" and item.markers.has("CabinetPoint") else profile.entry
    )
    exit_point = item.anchor_position(
        (
            "CabinetExitPoint"
            if _slot == "storage" and item.markers.has("CabinetExitPoint")
            else profile.exit
        )
    )
    use = item.anchor_position(profile.use) if item.markers.has(profile.use) else stand
    if action in ["storage", "mirror", "inspect"]:
        use = stand
    from = adapter.foot_position()
    previous_foot = from
    target = stand
    _phase("APPROACH")
    return true


func _phase(value: String):
    super._phase(value)
    trace.append(value)


func _physics_process(dt: float):
    if not busy:
        return
    phase_time += dt
    elapsed += dt
    if phase == "APPROACH" or phase == "RETURN":
        var delta: Vector2 = target - adapter.foot_position()
        actor.velocity = (
            delta.normalized() * minf(40 if age == "child" else 52, delta.length() / dt)
        )
        var hit = actor.move_and_collide(actor.velocity * dt)
        adapter.pose("walk", 1, dt)
        if hit:
            cancel("Blocked approach/exit")
            return
        if delta.length() < 1:
            actor.velocity = Vector2.ZERO
            if phase == "RETURN":
                _finish(true, "")
                return
            from = adapter.foot_position()
            target = use
            actor.collision_mask = 0
            _phase("TURN")
    elif phase == "TURN":
        adapter.pose("mirror" if age == "child" else "wash", 0, dt)
        if phase_time > .45:
            _phase("ENTER")
    elif phase == "ENTER" or phase == "EXIT":
        var entering = phase == "ENTER"
        var duration = 2.0 if action in ["sink", "bath", "shower"] else 1.4
        if action == "shower":
            duration = maxf(.1, from.distance_to(target) / 40.0)
        var t = clampf(phase_time / duration, 0, 1)
        var smooth = t if action == "shower" else t * t * (3 - 2 * t)
        var p = from.lerp(target, smooth)
        adapter.set_foot_position(p)
        if action == "toilet":
            adapter.pose("toilet_sit", smooth if entering else 1 - smooth, dt)
        elif action == "sink":
            adapter.pose("climb" if age == "toddler" else "walk", t if entering else 1 - t, dt)
        elif action == "bath":
            adapter.pose(
                "sit" if age == "toddler" else "toilet_sit", smooth if entering else 1 - smooth, dt
            )
            _cover(true)
        elif action == "shower":
            adapter.pose("walk", 1, dt)
        else:
            adapter.pose("mirror" if age == "child" else "wash", 0, dt)
        if t >= 1:
            if entering:
                _cover(true)
                _water(action in ["sink", "bath", "shower"])
                if action == "storage" and fixture.has_meta("physical_animation"):
                    fixture.get_meta("physical_animation").set_open(true)
                _phase("USE")
            else:
                _cover(false)
                actor.collision_mask = collision_mask_before
                from = adapter.foot_position()
                target = exit_point
                _phase("RETURN")
    elif phase == "USE":
        _pose_use(dt)
        if phase_time >= 3.0 or requested_finish:
            _water(false)
            if action == "storage" and fixture.has_meta("physical_animation"):
                fixture.get_meta("physical_animation").set_open(false)
            _phase("FINISH")
    elif phase == "FINISH":
        _pose_use(dt)
        if phase_time >= .75:
            from = adapter.foot_position()
            target = stand
            _phase("EXIT")
    var foot: Vector2 = adapter.foot_position()
    max_step = maxf(max_step, foot.distance_to(previous_foot))
    previous_foot = foot


func _pose_use(dt: float):
    var pose_name = (
        {
            "toilet": "toilet_sit",
            "sink": "wash",
            "bath": "bath",
            "shower": "bath",
            "storage": "inspect",
            "mirror": "mirror",
            "inspect": "inspect"
        }
        . get(action, "idle")
    )
    if age == "toddler" and pose_name in ["mirror", "inspect"]:
        pose_name = "wash"
    adapter.pose(pose_name, 1, dt)


func _process(_dt: float):
    if busy:
        actor.z_index = fixture.z_index + 24
        if action == "sink":
            var stool_node = get_parent().get_node_or_null("BathroomLayout/STEP_STOOL_01")
            if stool_node:
                actor.z_index = maxi(actor.z_index, stool_node.z_index + 24)


func _water(value: bool):
    if fixture.has_meta("water"):
        fixture.get_meta("water").set_running(value)


func _cover(value: bool):
    if fixture.has_meta("water"):
        fixture.get_meta("water").set_covered(value, age)


func _finish(success: bool, reason: String):
    _water(false)
    _cover(false)
    if action == "storage" and fixture.has_meta("physical_animation"):
        fixture.get_meta("physical_animation").set_open(false)
    super._finish(success, reason)
    completed_records.back()["phases"] = trace.duplicate()
    completed_records.back()["action"] = action
    completed_records.back()["world_scale"] = fixture.world_factor
