extends "res://scripts/furniture/interactions/interaction_controller.gd"
## Kid-bed extension only; the approved double bed retains its own controller.
var sleep_slot := "SleepPoint"


func request(item: Node2D, slot: String = "SleepPoint") -> bool:
    if str(item.definition.id) != "BED_KID_01":
        return false
    if not item.definition.bed_slots.has(slot):
        return false
    if not super.request(item):
        return false
    sleep_slot = slot
    var data: Dictionary = item.definition.bed_slots[slot]
    var offset: Array = data.age_offsets.get(age, [0, 0])
    use = (
        item.global_position
        + (
            (Vector2(data.point[0], data.point[1]) + Vector2(offset[0], offset[1]))
            * item.world_factor
        )
    )
    return true


func _physics_process(dt: float):
    if not busy:
        return
    if phase not in ["ENTER", "EXIT", "FINISH"]:
        super._physics_process(dt)
        return
    if phase == "FINISH":
        phase_time += dt
        elapsed += dt
        adapter.pose("idle", 0, dt)
        if phase_time >= 0.8:
            from = adapter.foot_position()
            target = stand
            _phase("EXIT")
        return
    phase_time += dt
    elapsed += dt
    var t = clampf(phase_time / 2.4, 0, 1)
    var progress = t if phase == "ENTER" else 1.0 - t
    var u = smoothstep(0, 1, progress)
    # Normal mattress entry with the original connected arms, no climb pose.
    var point = stand.lerp(use, u)
    adapter.pose("sleep" if progress > 0.94 and phase == "ENTER" else "idle", 1, dt)
    if progress > 0.45 and overlay == null:
        _make_foreground()
    if progress <= 0.45 and overlay != null:
        _clear_foreground()
    adapter.set_foot_position(point.round())
    var foot = adapter.foot_position()
    max_step = maxf(max_step, foot.distance_to(previous_foot))
    previous_foot = foot
    if t >= 1:
        if phase == "ENTER":
            adapter.set_foot_position(use)
            adapter.pose("sleep", 1, dt)
            _phase("USE")
        else:
            adapter.pose("idle", 0)
            actor.collision_mask = collision_mask_before
            from = adapter.foot_position()
            target = exit_point
            _phase("RETURN")


func _make_foreground():
    if overlay != null:
        return
    overlay = Node2D.new()
    get_parent().add_child(overlay)
    overlay.global_position = fixture.global_position
    var r: Array = fixture.definition.foreground.rect
    var rect = Rect2(r[0], r[1], r[2], r[3])
    var source: Sprite2D = fixture.sprites[0]
    var atlas: AtlasTexture = source.texture.duplicate()
    atlas.region = Rect2(atlas.region.position + rect.position, rect.size)
    var sprite = Sprite2D.new()
    sprite.texture = atlas
    sprite.centered = false
    sprite.position = source.position + rect.position * fixture.world_factor
    sprite.scale = source.scale
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    overlay.add_child(sprite)


func _finish(success: bool, reason: String):
    super._finish(success, reason)
    completed_records.back()["sleep_slot"] = sleep_slot
    completed_records.back()["entry_mode"] = "normal_bed"
