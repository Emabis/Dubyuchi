extends "res://scripts/furniture/living_room/couch_controller.gd"


## Standing TV and bookshelf interactions. Approved seating routes continue through the parent.
func request(item: Node2D, side: String = "") -> bool:
    if item.definition.kind not in ["tv", "bookshelf"]:
        return super.request(item, side)
    if busy or age not in item.definition.test_ages:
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
    use = item.anchor_position(
        "BrowsePoint" if item.definition.kind == "bookshelf" else "WatchPoint", age
    )
    exit_point = item.anchor_position("ExitPoint", age)
    previous_foot = adapter.foot_position()
    target = stand
    _phase("APPROACH")
    return true


func _physics_process(dt: float):
    if not busy:
        return
    if fixture.definition.kind not in ["tv", "bookshelf"]:
        super._physics_process(dt)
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
            _phase("BROWSING" if fixture.definition.kind == "bookshelf" else "TURN_ON")
            return
        var step = (
            delta.normalized() * minf((40.0 if age == "child" else 52.0) * dt, delta.length())
        )
        actor.velocity = step / dt
        if actor.move_and_collide(step):
            _finish(false, "Approach path blocked")
            return
        walk(dt, phase == "APPROACH")
    else:
        actor.velocity = Vector2.ZERO
        adapter.pose("idle", 0, dt)
        if age == "child":
            adapter.motor._hair.set_back_view(true)
        else:
            actor.set_human_hair_back_view_enabled(true)
        if phase == "BROWSING" and requested_finish:
            target = exit_point
            _phase("EXIT")
        elif phase == "TURN_ON" and phase_time > .5:
            fixture.set_object_state(1)
            _phase("WATCHING")
        elif phase == "WATCHING" and requested_finish:
            _phase("TURN_OFF")
        elif phase == "TURN_OFF" and phase_time > .5:
            fixture.set_object_state(0)
            target = exit_point
            _phase("EXIT")
    var foot = adapter.foot_position()
    max_step = maxf(max_step, foot.distance_to(previous_foot))
    previous_foot = foot


func _finish(success: bool, reason: String):
    var television = fixture.definition.kind == "tv"
    if television:
        fixture.set_object_state(0)
    super._finish(success, reason)
    if television:
        completed_records.back().erase("seated_foot_anchor")
        completed_records.back()["watch_foot_anchor"] = str(use)
    if fixture.definition.kind == "bookshelf":
        completed_records.back().erase("seated_foot_anchor")
        completed_records.back()["browse_foot_anchor"] = str(use)
