extends SceneTree

var failures := 0
var room
var carry

func check(ok: bool, detail: String) -> void:
    if not ok:
        push_error(detail)
        failures += 1

func _initialize() -> void:
    run.call_deferred()

func complete_transition() -> void:
    for i in 450:
        await physics_frame
        if not carry.locked():
            return
    check(false, "Transition timed out")

func run() -> void:
    change_scene_to_file("res://scenes/test_rooms/baby_movement_test_room.tscn")
    await scene_changed
    room = current_scene
    carry = room.carry
    var baby = room.actor
    var frames := 0
    for fit in carry.manifest.fits:
        carry.options.fit = fit.id
        carry.textures.clear()
        for view in ["front", "back"]:
            baby.set_facing(view)
            for id in carry.view_data().frames:
                carry.display_frame(id)
                frames += 1
                var count := 0
                for layer in carry.sprites:
                    if not layer.visible:
                        continue
                    count += 1
                    check(layer.texture != null, "Missing sprite " + id)
                    var rect: Rect2 = layer.texture.get_image().get_used_rect()
                    check(rect.end.y + layer.position.y <= 12 and rect.position.y + layer.position.y >= -136, "Out of bounds " + id)
                check(count > 10, "Missing layers " + id)
    print(frames, " carrier frames checked")
    carry.options.fit = "adult_f"
    room._reset()
    var grid = room.appearance.get_child(0)
    for i in [1,3,5,7,9,11,13,15]:
        var menu = grid.get_child(i)
        menu.select(1)
        menu.item_selected.emit(1)
    check(not baby.has_hair and baby.skin_id == "fair_gold", "Appearance")
    for source in ["pickup", "back", "tummy", "crawl"]:
        if source == "crawl":
            room._toggle()
            await complete_transition()
        carry.interact()
        check(carry.clip == source, "Start " + source)
        carry.interact()
        check(carry.clip == source, "Double input")
        await complete_transition()
        check(carry.held() and not baby.visible, "Hold")
        var start: Vector2 = baby.position
        Input.action_press("ui_up")
        for i in 42: await physics_frame
        Input.action_release("ui_up")
        check(carry.clip == "walk" and baby.position.y < start.y and baby.facing == "back", "Walk")
        for i in 4: await physics_frame
        check(carry.clip == "rest", "Idle")
        room._turn()
        check(baby.facing == "front", "Turn")
        carry.drop = {"pickup":"lay","back":"prone","tummy":"place","crawl":"place"}[source]
        if carry.drop == "lay": room._turn()
        carry.interact()
        await complete_transition()
        check(carry.clip == "" and baby.visible and not carry.visible and not baby.is_reserved(), "Drop")
        check(baby.facing == "front" and baby.skin_id == "fair_gold", "Appearance after drop")
        baby.position = room.START
    carry.interact()
    for i in 90: await physics_frame
    room._reset()
    check(baby.visible and not carry.visible and carry.clip == "", "Reset")
    print("Carry failures: ", failures)
    quit(1 if failures else 0)
