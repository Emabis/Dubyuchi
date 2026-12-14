extends SceneTree
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")
const Catalog = preload("res://scripts/modular_clothing_catalog.gd")
var room: Node
var actor: Node
var service: Node
var needs: Node
var sitting: Node
var checks = []


func _initialize():
    call_deferred("run")


func check(ok: bool, label: String):
    checks.append({"check": label, "passed": ok})
    if not ok:
        push_error(label)


func delay(t := 0.12):
    await create_timer(t, true, false, true).timeout


func key(code: int):
    var e = InputEventKey.new()
    e.keycode = code
    e.physical_keycode = code
    e.pressed = true
    root.push_input(e, true)
    e = e.duplicate()
    e.pressed = false
    root.push_input(e, true)


func click_stop():
    var e = InputEventMouseButton.new()
    e.position = service.ui.stop_button.get_global_rect().get_center()
    e.button_index = MOUSE_BUTTON_LEFT
    e.pressed = true
    root.push_input(e, true)
    e = e.duplicate()
    e.pressed = false
    root.push_input(e, true)


func snapshot() -> Dictionary:
    var result = {
        "items": actor.clothing_equipment.get_equipped_items().duplicate(true),
        "skin": actor.toddler_body_animation.self_modulate,
        "layers": {}
    }
    for node in actor.clothing_equipment.find_children("*", "AnimatedSprite2D", true, false):
        result.layers[node.get_instance_id()] = {
            "transform": node.transform,
            "z": node.z_index,
            "frames": node.sprite_frames.get_instance_id() if node.sprite_frames != null else 0,
            "visible": node.visible
        }
    for node in actor.skeleton.find_children("*Hair*", "Sprite2D", true, false):
        result.layers[node.get_instance_id()] = {
            "transform": node.transform,
            "z": node.z_index,
            "texture": node.texture.get_instance_id() if node.texture != null else 0,
            "color": node.modulate,
            "visible": node.visible
        }
    return result


func check_mesh(mesh: Polygon2D, base: PackedVector2Array, label: String):
    var feet_fixed = true
    var moves = false
    var head_shift = Vector2.INF
    var head_rigid = true
    for i in mesh.uv.size():
        if mesh.uv[i].y >= 60 and mesh.polygon[i] != base[i]:
            feet_fixed = false
        if mesh.uv[i].y > 40 and mesh.uv[i].y < 60 and mesh.polygon[i] != base[i]:
            moves = true
        if mesh.uv[i].y <= 40:
            var offset = mesh.polygon[i] - base[i]
            if head_shift == Vector2.INF:
                head_shift = offset
            elif offset != head_shift:
                head_rigid = false
    check(feet_fixed, label + " waist, legs, socks and shoe vertices unchanged")
    check(moves, label + " upper-body/hand vertices animate")
    check(head_rigid, label + " whole head/hair region translates together")
    var intact = true
    for polygon in mesh.polygons:
        for i in polygon.size():
            var a = mesh.polygon[polygon[i]]
            var b = mesh.polygon[polygon[(i + 1) % polygon.size()]]
            var c = mesh.polygon[polygon[(i + 2) % polygon.size()]]
            if (b - a).cross(c - b) <= 0:
                intact = false
    check(intact, label + " mesh cells do not fold or invert")


func seed_one_toy(toy_index: int):
    # Animation fixtures reserve one valid pocket, not five items in every outfit.
    for i in service.slots.size():
        service.slots[i] = null
    for i in service.items.size():
        var item = service.items[i]
        # Unused world fixtures stay away from the sitting/standing foot collider.
        item.position = Vector2(60 + i * 45, 650)
        item.set_state(Toy.State.WORLD)
    if toy_index >= 0:
        service.slots[0] = service.items[toy_index]
        service.items[toy_index].set_state(Toy.State.INVENTORY)
    service.inventory_changed.emit()


func play_case(index: int, outfit: String, stop_code: int):
    seed_one_toy(index)
    index = 0
    var toy = service.slots[index]
    var tag = outfit + " / " + String(toy.definition.id)
    var original = snapshot()
    var body = actor.toddler_body_animation
    var skeleton = actor.skeleton
    var clothes = actor.clothing_equipment
    var body_parent = body.get_parent()
    var skeleton_parent = skeleton.get_parent()
    var clothes_parent = clothes.get_parent()
    var sprite_id = toy.sprite.get_instance_id()
    var origin = actor.global_position
    var collider_state = actor.body_collision.disabled
    var start = needs.get_need(&"fun")
    check(service.start_play(index), tag + " PLAY accepted")
    check(
        sitting.active and sitting.context == "floor" and sitting.transitioning,
        tag + " reuses actual approved floor sit-down"
    )
    check(
        actor._external_interaction_lock_count == 1 and not service._lock_owned,
        tag + " only existing sitting lock is acquired"
    )
    check(
        toy.state == Toy.State.IN_USE and not toy.sprite.visible,
        tag + " same item reserved during sit-down"
    )
    check(service.play_motion.phase == &"sitting_down", tag + " entry phase is explicit")
    service._advance_play(2)
    check(needs.get_need(&"fun") == start, tag + " sit-down gives no Fun")
    await delay(0.85)
    check(
        service.play_motion.is_playing() and not sitting.transitioning,
        tag + " seated play loop begins"
    )
    check(
        body.get_parent() != body_parent and body.get_viewport() == sitting.viewport,
        tag + " same live body moves into existing sitting viewport"
    )
    check(
        (
            actor.toddler_body_animation == body
            and actor.skeleton == skeleton
            and actor.clothing_equipment == clothes
        ),
        tag + " original modular character nodes reused"
    )
    check(
        sitting.appearance.visual.mesh_node.texture == sitting.viewport.get_texture(),
        tag + " mesh samples live clothed character"
    )
    check(
        snapshot() == original,
        tag + " equipped choices, skin, hair, layer order and local alignment preserved"
    )
    check(
        toy.sprite.visible and toy.sprite.get_instance_id() == sprite_id,
        tag + " original separate toy sprite visible"
    )
    check(
        actor.get_node("ToyPlayAnchor") == service.play_motion.anchor,
        tag + " reusable anchor belongs to same actor"
    )
    check(
        (
            (toy.global_position + toy.sprite.position).distance_to(
                service.play_motion.anchor.global_position
            )
            < 0.01
        ),
        tag + " toy follows anchor"
    )
    var mesh = sitting.appearance.visual.mesh_node
    var uv = mesh.uv.duplicate()
    var base = service.play_motion._rest_points.duplicate()
    var first = mesh.polygon.duplicate()
    var toy_at = toy.global_position
    await delay(0.65)
    check(mesh.polygon != first, tag + " live character pose changes over time")
    check(toy.global_position != toy_at, tag + " live toy motion changes over time")
    service.play_motion.set_process(false)
    for seconds in [0.0, 0.7, 1.4, 2.1]:
        service.play_motion.apply_pose(seconds)
        check_mesh(mesh, base, tag + " phase " + str(seconds))
    check(mesh.uv == uv, tag + " texture mapping preserved")
    service.play_motion.apply_pose(0)
    var cycle_start = mesh.polygon.duplicate()
    service.play_motion.apply_pose(service.play_motion.cycle_seconds)
    check(mesh.polygon == cycle_start, tag + " loop repeats without accumulating drift")
    service.play_motion.set_process(true)
    check(
        not actor.toddler_motion.request_jump(), tag + " jump remains blocked through existing lock"
    )
    var held = actor.global_position
    actor.toddler_motion.step(0.2, Vector2.RIGHT, true)
    check(
        actor.global_position == held and actor.velocity == Vector2.ZERO and not actor.is_fallen,
        tag + " walking/running/falling remain blocked"
    )
    var amount = needs.get_need(&"fun")
    service._play_elapsed = 0
    service._advance_play(1)
    check(needs.get_need(&"fun") == amount + 1, tag + " real Fun increases during active animation")
    check(
        room.get_node("NeedsHUD").visible and room.get_node("NeedsHUD").component == needs,
        tag + " existing Needs HUD visible with same data"
    )
    amount = needs.get_need(&"fun")
    paused = true
    service._advance_play(5)
    await delay(0.1)
    check(needs.get_need(&"fun") == amount, tag + " pause stops Fun")
    paused = false
    if stop_code == 0:
        click_stop()
    else:
        key(stop_code)
    check(
        toy.state == Toy.State.INVENTORY and not toy.sprite.visible and service.slots[index] == toy,
        tag + " stop immediately returns original toy to original slot"
    )
    check(
        service.play_motion.phase == &"standing_up" and sitting.active,
        tag + " existing stand-up transition begins"
    )
    check(
        sitting.appearance.visual.mesh_node.polygon == base,
        tag + " animated mesh resets before standing"
    )
    service._advance_play(10)
    check(needs.get_need(&"fun") == amount, tag + " Fun stops immediately during stand-up")
    check(
        actor.is_external_interaction_locked(),
        tag + " movement stays locked until standing finishes"
    )
    await delay(0.9)
    check(not sitting.active and service.play_motion.phase == &"idle", tag + " stand-up finishes")
    check(
        actor.global_position.distance_to(origin) < 0.01,
        tag + " original standing position restored"
    )
    check(
        (
            body.get_parent() == body_parent
            and skeleton.get_parent() == skeleton_parent
            and clothes.get_parent() == clothes_parent
        ),
        tag + " original body/clothing parents restored"
    )
    check(snapshot() == original, tag + " outfit and appearance retained after play")
    check(
        (
            actor.body_collision.disabled == collider_state
            and not actor.is_external_interaction_locked()
        ),
        tag + " collision and control restored"
    )
    check(
        actor.can_start_toddler_interaction() and not actor.is_fallen,
        tag + " no stuck or fallen state"
    )
    check(room.get_node("PickupToys").get_child_count() == 5, tag + " no duplicated toys")
    check(
        actor.find_children("ToyPlayAnchor", "Marker2D", true, false).size() == 1,
        tag + " one reusable anchor only"
    )


func equip_outfit(ids: Array, dress := false):
    seed_one_toy(-1)
    actor.clothing_equipment.clear_all_equipment()
    var catalog = Catalog.new()
    for id in ids:
        check(
            actor.clothing_equipment.equip_item(catalog.get_item_data(id)), "equip test item " + id
        )
    if dress:
        var dress_data: Dictionary = actor.pocket_inventory.get_outfit_data(
            "d16_blue_pinafore_pocket"
        )
        dress_data["slot"] = dress_data.render_slot
        dress_data["front_frames"] = "res://assets/clothing/dresses/d16_blue_pinafore_pocket/front_frames.tres"
        dress_data["back_frames"] = "res://assets/clothing/dresses/d16_blue_pinafore_pocket/back_frames.tres"
        check(
            actor.clothing_equipment.equip_item(dress_data),
            "equip existing approved dress with its existing pocket metadata"
        )
    await delay(0.3)


func run():
    room = load("res://scenes/universal_interaction_test_room.tscn").instantiate()
    root.add_child(room)
    current_scene = room
    await delay(0.5)
    service = room.get_node("ToyInventory")
    actor = service.actor
    needs = actor.get_node("CharacterNeeds")
    sitting = actor.get_node("SittingState")
    actor.position = Vector2(800, 490)
    needs.set_need(&"fun", 5)
    # Pickup is covered separately; each play case seeds one real toy into Slot 1.
    var sets = [
        [
            "pants_sneakers",
            ["be01_green_dino_polo", "gp01_navy_drawstring", "gs01_white", "sn01_red_canvas"],
            false
        ],
        [
            "pants_boots_outerwear",
            [
                "be03_blue_stripe_polo",
                "gp03_olive_cargo",
                "gs03_blue",
                "rb03_teal_solid",
                "baj03_mustard_pocket_overshirt"
            ],
            false
        ],
        ["dress_socks_shoes", ["gs02_pink", "sn05_pink_canvas"], true]
    ]
    for set_ in sets:
        await equip_outfit(set_[1], set_[2])
        await play_case(0, set_[0], KEY_E)
        await play_case(1, set_[0], KEY_ESCAPE)
        await play_case(3, set_[0], 0)
    # Every toy-specific trajectory uses the same adapter, with distinct movement.
    var paths = {}
    for id in ["teddy", "car", "dinosaur", "ball", "airplane"]:
        var path = []
        for angle in [0, PI / 2, PI, PI * 1.5]:
            path.append(service.play_motion.toy_motion(id, angle))
        paths[id] = path
    for a in paths:
        for b in paths:
            if a < b:
                check(paths[a] != paths[b], a + " and " + b + " use distinct toy motion")
    # Cancel even before sit-down completes: never play or reward, then stand naturally.
    var amount = needs.get_need(&"fun")
    check(service.start_play(0), "early-cancel play starts")
    await delay(0.1)
    key(KEY_ESCAPE)
    check(
        service.active_item == null and service.play_motion.phase == &"standing_up",
        "early Escape queues stand-up without starting play"
    )
    await delay(1.6)
    check(
        not sitting.active and not actor.is_external_interaction_locked(),
        "early cancellation completes sitting cleanup"
    )
    check(needs.get_need(&"fun") == amount, "early cancel grants no Fun")
    seed_one_toy(1)
    service.start_play(0)
    await delay(0.9)
    key(KEY_SEMICOLON)
    await delay(0.9)
    check(
        not sitting.active and service.active_item == null,
        "existing floor stand key also stops toy play"
    )
    # Ordinary floor sitting remains available with the unmodified approved pose.
    check(sitting.enter(null), "ordinary floor sit still starts")
    await delay(0.85)
    check(
        sitting.appearance.visual.mesh_node.polygon == sitting.appearance.sitting_vertices,
        "ordinary floor pose unchanged"
    )
    sitting.leave()
    await delay(0.9)
    check(
        not sitting.active and not actor.is_external_interaction_locked(),
        "ordinary floor sitting returns control"
    )
    var failures = checks.filter(func(c): return not c.passed).size()
    var f = FileAccess.open("res://toy_play_tests/results.json", FileAccess.WRITE)
    f.store_string(JSON.stringify({"checks": checks, "failures": failures}, "  "))
    f.close()
    print("SEATED TOY PLAY CHECKS: ", checks.size(), " failures: ", failures)
    room.queue_free()
    await process_frame
    await process_frame
    quit(0 if failures == 0 else 1)
