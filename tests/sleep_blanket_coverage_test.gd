extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
    call_deferred(&"_run")

func _run() -> void:
    var packed := load("res://scenes/universal_interaction_test_room.tscn") as PackedScene
    var room := packed.instantiate()
    root.add_child(room)
    await process_frame
    var player := room.get_node("Player") as CharacterBody2D
    var body := player.get_node("ToddlerBodyAnimation") as AnimatedSprite2D
    var clothes := player.get_node("ClothingLayers") as Node2D
    var head := player.get_node("Skeleton/HeadJoint") as Node2D
    var bed := room.get_node("Interactables/Beds/ApprovedModularToddlerBed") as BedInteractable
    player.global_position = bed.global_position + Vector2(150, 80)
    await create_timer(0.5).timeout
    bed._begin_sleep(player)
    await create_timer(1.4).timeout
    var resting_head := head.global_transform
    var resting_body := body.global_transform
    var resting_bed := bed.global_transform
    for variant: String in bed.BLANKET_VARIANTS:
        bed.set_variants(bed.frame_variant, bed.pillow_variant, variant)
        for state: String in ["clean", "messy"]:
            bed.set_bed_state(state)
            await process_frame
            await RenderingServer.frame_post_draw
            var with_body := root.get_texture().get_image()
            if variant == "cream":
                await create_timer(1.5).timeout
            body.visible = false
            clothes.visible = false
            await process_frame
            await RenderingServer.frame_post_draw
            var without_body := root.get_texture().get_image()
            _check(with_body.get_data() == without_body.get_data(), "%s %s: zero body/clothing pixels visible" % [variant, state])
            body.visible = true
            clothes.visible = true
            _check(head.global_transform == resting_head, "head position unchanged")
            _check(body.global_transform == resting_body, "body position unchanged")
            _check(bed.global_transform == resting_bed, "bed size/position unchanged")
            _check(bool(player.get("_eyes_forced_closed")), "sleeping eyes stay closed")
    bed.set_variants(bed.frame_variant, bed.pillow_variant, "cream")
    bed.set_bed_state("messy")
    bed.wake_occupant()
    _check(bed.blanket_front.material == null, "original blanket restored before exit")
    await create_timer(1.5).timeout
    _check(not bool(player.call(&"is_resting")), "original exit sequence completes")
    print("BLANKET COVERAGE: ", "PASS" if failures.is_empty() else "FAIL")
    quit(0 if failures.is_empty() else 1)

func _check(ok: bool, message: String) -> void:
    if ok:
        print("PASS: ", message)
    elif not failures.has(message):
        failures.append(message)
        push_error("FAIL: " + message)
