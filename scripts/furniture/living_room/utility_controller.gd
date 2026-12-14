extends "res://scripts/furniture/living_room/interaction_controller.gd"


func request(item: Node2D, side: String = "") -> bool:
    if item.definition.kind not in ["lamp", "cabinet"]:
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
    use = item.anchor_position("UsePoint", age)
    exit_point = item.anchor_position("ExitPoint", age)
    previous_foot = adapter.foot_position()
    target = stand
    _phase("APPROACH")
    return true


func _physics_process(dt: float):
    if not busy:
        return
    if fixture.definition.kind not in ["lamp", "cabinet"]:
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
            _phase("SWITCH_ON" if fixture.definition.kind == "lamp" else "OPEN")
            fixture.set_object_state(1)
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
        if phase in ["SWITCH_ON", "OPEN"] and phase_time > .65:
            _phase("ON" if fixture.definition.kind == "lamp" else "INSPECT")
        elif phase in ["ON", "INSPECT"] and requested_finish:
            fixture.set_object_state(0)
            _phase("SWITCH_OFF" if fixture.definition.kind == "lamp" else "CLOSE")
        elif phase in ["SWITCH_OFF", "CLOSE"] and phase_time > .65:
            target = exit_point
            _phase("EXIT")
    var foot = adapter.foot_position()
    max_step = maxf(max_step, foot.distance_to(previous_foot))
    previous_foot = foot


func _finish(success: bool, reason: String):
    var utility = fixture.definition.kind in ["lamp", "cabinet"]
    if utility:
        fixture.set_object_state(0)
    super._finish(success, reason)
    if utility:
        completed_records.back().erase("seated_foot_anchor")
        completed_records.back()["use_foot_anchor"] = str(use)
