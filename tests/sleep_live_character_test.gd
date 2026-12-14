extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
    call_deferred(&"_run")


func _run() -> void:
    var packed := load("res://scenes/universal_interaction_test_room.tscn") as PackedScene
    var room := packed.instantiate()
    root.add_child(room)
    await process_frame
    await physics_frame
    var player := room.get_node("Player") as CharacterBody2D
    var bed := room.get_node("Interactables/Beds/ApprovedModularToddlerBed") as BedInteractable
    var body := player.get_node("ToddlerBodyAnimation") as AnimatedSprite2D
    var clothes := player.get_node("ClothingLayers") as ClothingEquipment
    var skeleton := player.get_node("Skeleton") as Node2D
    var head := skeleton.get_node("HeadJoint") as Node2D
    var eyes := head.get_node("Eyes") as AnimatedSprite2D
    var shirt := clothes.get_node("ShirtLayer/Front") as AnimatedSprite2D
    var original_order := player.get_children()
    var original_scale := body.global_scale
    var original_shirt_frames := shirt.sprite_frames
    var equipped_ids: Array = clothes.get_equipped_items().map(
        func(item: Dictionary) -> String: return String(item["id"])
    )
    # Two complete cycles catch lost nodes, stale locks and repeated attachments.
    for cycle in range(2):
        player.call(&"apply_skin_tone", Color("593824") if cycle == 0 else Color("b97950"))
        var skin: Color = player.get(&"skin_tone")
        player.global_position = bed.global_position + Vector2(150, 80)
        var resume_position := player.global_position
        _check(bed._begin_sleep(player), "Sleep starts")
        var visited: Array[int] = []
        while bed.animation_phase == BedInteractable.ANIMATION_ENTERING:
            _check_live_frame(bed, body, clothes, head, skin, original_scale)
            if not visited.has(body.frame):
                visited.append(body.frame)
            await process_frame
        _check(visited.size() >= 4, "Entry changes the matching body/clothing poses")
        _check(bed.animation_phase == BedInteractable.ANIMATION_SLEEPING, "Entry reaches sleep")
        _check_live_frame(bed, body, clothes, head, skin, original_scale)
        _check(bool(player.call(&"is_resting")), "Sleeping locks movement")
        _check(bool(player.get("_eyes_forced_closed")), "Eyes close while sleeping")
        _check(eyes.animation == &"blink" and not eyes.is_playing(), "Closed eyes stay closed")
        _check(shirt.sprite_frames == original_shirt_frames, "Same equipped shirt resource in bed")
        _check(shirt.is_visible_in_tree(), "Equipped shirt stays visible")
        _check(shirt.frame == body.frame, "Shirt and body share the sleeping pose")
        await create_timer(0.30).timeout
        bed.wake_occupant()
        while bed.animation_phase == BedInteractable.ANIMATION_EXITING:
            _check_live_frame(bed, body, clothes, head, skin, original_scale)
            await process_frame
        _check(bed.animation_phase == BedInteractable.ANIMATION_IDLE, "Exit finishes")
        _check(not bed.is_occupied(), "Bed clears its occupant")
        _check(not bool(player.call(&"is_external_interaction_locked")), "Movement unlocks")
        _check(not bool(player.get("_eyes_forced_closed")), "Eyes reopen on waking")
        _check(player.get_children() == original_order, "Same visual nodes return in original order")
        _check(head.get_parent() == skeleton, "Head remains connected to its skeleton")
        _check(body.global_scale.is_equal_approx(original_scale), "Actor size is restored")
        _check(player.global_position.is_equal_approx(resume_position), "Actor returns beside bed")
        _check(body.animation == &"idle" and body.is_playing(), "Normal idle resumes")
        _check(clothes.get_equipped_items().map(
            func(item: Dictionary) -> String: return String(item["id"])
        ) == equipped_ids, "Equipped items survive the complete sleep cycle")
        await process_frame
        _check(bed.head_attachment.get_child_count() == 2, "Temporary visual holder is removed")
    room.queue_free()
    await process_frame
    print("SLEEP LIVE CHARACTER TEST: ", "PASS" if failures.is_empty() else "FAIL")
    quit(0 if failures.is_empty() else 1)


func _check_live_frame(
    bed: BedInteractable, body: AnimatedSprite2D, clothes: ClothingEquipment,
    head: Node2D, skin: Color, expected_scale: Vector2
) -> void:
    _check(not bed.body_animation.is_visible_in_tree(), "White preview body is never drawn")
    _check(body.is_visible_in_tree(), "Player body is drawn")
    _check(clothes.is_visible_in_tree(), "Player clothing is drawn")
    _check(body.self_modulate == skin, "Body keeps the player's skin color")
    _check(body.global_scale.is_equal_approx(expected_scale), "Body keeps the player's size")
    _check(head.global_position.is_equal_approx(bed.head_attachment.global_position), "Neck stays attached")
    for layer: Node in clothes.get_children():
        for sprite: Node in layer.get_children():
            if sprite is AnimatedSprite2D and sprite.is_visible_in_tree() and layer.name != &"HoodLayer":
                _check(sprite.animation == body.animation and sprite.frame == body.frame,
                    "Visible garment follows the body pose")


func _check(condition: bool, message: String) -> void:
    if not condition and not failures.has(message):
        failures.append(message)
        push_error("FAIL: " + message)
