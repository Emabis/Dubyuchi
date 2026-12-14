extends SceneTree
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")
const Storage = preload("res://scripts/storage/storage_container.gd")
const Settings = preload("res://scripts/toys/pickup/toy_settings.gd")
var room: Node
var actor: Node
var service: Node
var box: Node
var ui: Node
var data: RefCounted
var needs: Node
var checks: Array = []
var serial := 0
var baseline_count := 0


func _initialize():
    call_deferred("run")


func check(ok: bool, label: String):
    checks.append({"passed": ok, "check": label})
    if not ok:
        push_error(label)


func delay(t := 0.12):
    await create_timer(t, true, false, true).timeout


func key(code: int):
    var e := InputEventKey.new()
    e.keycode = code
    e.physical_keycode = code
    e.pressed = true
    root.push_input(e, true)
    e = e.duplicate()
    e.pressed = false
    root.push_input(e, true)


func click(button: Control):
    var e := InputEventMouseButton.new()
    e.position = button.get_global_rect().get_center()
    e.button_index = MOUSE_BUTTON_LEFT
    e.pressed = true
    root.push_input(e, true)
    e = e.duplicate()
    e.pressed = false
    root.push_input(e, true)


func approach_box():
    var offset: Vector2 = actor.body_collision.global_position - actor.global_position
    actor.global_position = box.global_position + Vector2(0, 35) - offset
    await delay(0.25)


func open_box():
    await approach_box()
    key(KEY_E)
    await delay(0.55)
    ui = box.storage_ui
    check(
        is_instance_valid(ui) and ui.phase == "open",
        "E opens real toy-box storage through existing detector"
    )


func invariants(label: String):
    var seen: Dictionary = {}
    for toy in service.items:
        check(is_instance_valid(toy), label + ": item still exists")
        if not is_instance_valid(toy):
            continue
        check(not seen.has(toy.item_id), label + ": unique ID " + toy.item_id)
        seen[toy.item_id] = true
        var in_inventory: int = service.slots.count(toy)
        var in_box: int = data.slots.count(toy)
        match toy.state:
            Toy.State.INVENTORY:
                check(
                    (
                        in_inventory == 1
                        and in_box == 0
                        and toy.storage_container == null
                        and not toy.sprite.visible
                    ),
                    label + ": inventory ownership " + toy.item_id
                )
            Toy.State.STORED:
                check(
                    (
                        in_inventory == 0
                        and in_box == 1
                        and toy.storage_container == data
                        and not toy.sprite.visible
                    ),
                    label + ": stored ownership " + toy.item_id
                )
            Toy.State.WORLD:
                check(
                    in_inventory == 0 and in_box == 0 and toy.sprite.visible,
                    label + ": world ownership " + toy.item_id
                )
        check(
            toy.get_parent() == room.get_node("PickupToys"),
            label + ": original world parent retained " + toy.item_id
        )


func fixture() -> Node:
    # Extra physical toys exist only in this capacity test; never in game startup.
    serial += 1
    var toy = Toy.new()
    toy.definition = Settings.TOYS[serial % Settings.TOYS.size()]
    toy.item_id = "storage_test.unique.%03d" % serial
    toy.controller = service
    room.get_node("PickupToys").add_child(toy)
    service.items.append(toy)
    var slot = service.slots.find(null)
    assert(slot >= 0)
    service.slots[slot] = toy
    toy.set_state(Toy.State.INVENTORY)
    service.inventory_changed.emit()
    return toy


func transfer_from_inventory(toy: Node):
    click(ui.inventory_buttons[service.slots.find(toy)])
    await delay(0.03)
    check(ui.menu.visible and ui.action.text == "STORE", "inventory item offers STORE")
    click(ui.action)
    await delay(0.04)


func run():
    room = load("res://scenes/universal_interaction_test_room.tscn").instantiate()
    root.add_child(room)
    current_scene = room
    await delay(0.7)
    actor = room.get_node("Player")
    service = room.get_node("ToyInventory")
    needs = actor.get_node("CharacterNeeds")
    box = room.get_node("Interactables/OtherInteractables/ToyBox")
    data = box.storage_data
    baseline_count = service.items.size()
    check(
        box.storage_connected and box.storage_inventory == service,
        "box connects to existing inventory instance"
    )
    check(
        data.capacity == 12 and data.slots.size() == 12 and data.count() == 0,
        "box starts with twelve genuinely empty slots"
    )
    check(data.container_id == box.object_id, "storage ID matches existing toy-box ID")
    check(not box.test_key_enabled, "fake cycling retired after real connection")
    var shape = box.get_node("SolidBody/CollisionShape2D")
    var shape_size = shape.shape.size
    var box_transform = box.transform
    var initial_state = box.get_visual_state()
    box.cycle_test_state()
    box.set_toy_count(99)
    check(
        box.get_visual_state() == initial_state and data.count() == 0 and box.get_toy_count() == 0,
        "fake count and cycle cannot override actual contents"
    )
    var teddy = service.items[0]
    var teddy_id = teddy.item_id
    var teddy_instance = teddy.get_instance_id()
    var sprite_id = teddy.sprite.get_instance_id()
    # Real pickup uses the existing interaction API at a clear floor position.
    for offset in [Vector2(0, 30), Vector2(-55, 0), Vector2(55, 0), Vector2(0, 55)]:
        actor.global_position = (
            teddy.global_position
            + offset
            - (actor.body_collision.global_position - actor.global_position)
        )
        await delay(0.2)
        if teddy.can_interact(actor):
            break
    check(
        teddy.perform_interaction(&"pickup_toy", actor),
        "existing Teddy pickup puts original toy in inventory"
    )
    check(teddy.state == Toy.State.INVENTORY, "Teddy starts in inventory")
    needs.decay_enabled = false
    needs.set_need(&"fun", 7)
    await open_box()
    if not is_instance_valid(ui) or ui.phase != "open":
        return finish()
    check(box.get_visual_state() == box.OPEN_EMPTY, "opening empty storage uses OPEN EMPTY")
    check(
        ui.inventory_buttons.size() == 6 and ui.box_buttons.size() == 12,
        "compact UI shows existing inventory and twelve storage slots"
    )
    check(ui.panel.size == Vector2(480, 324), "storage panel stays compact")
    for button in ui.inventory_buttons + ui.box_buttons:
        check(
            ui.panel.get_global_rect().encloses(button.get_global_rect()), "visible slot fits panel"
        )
    check(
        room.get_node("NeedsHUD").visible and room.get_node("NeedsHUD").component == needs,
        "same Needs HUD and data stay visible"
    )
    check(needs.get_need(&"fun") == 7, "opening box gives no Fun")
    var free_index = service.slots.find(teddy)
    await transfer_from_inventory(teddy)
    check(
        service.slots[free_index] == null and ui.inventory_icons[free_index].texture == null,
        "STORE clears source inventory icon and slot"
    )
    check(
        teddy.state == Toy.State.STORED and data.slots[0] == teddy,
        "STORE puts same physical toy in box"
    )
    check(
        ui.box_icons[0].texture == teddy.sprite.texture,
        "storage slot displays original toy texture"
    )
    check(
        (
            teddy.item_id == teddy_id
            and teddy.get_instance_id() == teddy_instance
            and teddy.sprite.get_instance_id() == sprite_id
        ),
        "STORE preserves ID node and sprite identity"
    )
    check(
        (
            not teddy.sprite.visible
            and teddy.collision_layer == 0
            and teddy.solid.collision_layer == 0
            and teddy.area_shape.disabled
            and teddy.body_shape.disabled
        ),
        "stored toy hidden in world with no interaction/collision"
    )
    check(
        box.get_visual_state() == box.OPEN_WITH_TOYS and box.get_toy_count() == 1,
        "real non-empty contents select OPEN WITH TOYS"
    )
    check(needs.get_need(&"fun") == 7, "storing toy gives no Fun")
    invariants("after storing Teddy")
    click(ui.box_buttons[0])
    await delay()
    check(ui.action.text == "TAKE" and ui.menu.visible, "stored toy offers TAKE")
    click(ui.action)
    await delay()
    check(
        data.count() == 0 and data.slots[0] == null and service.slots.has(teddy),
        "TAKE moves same toy back to free inventory slot"
    )
    check(
        (
            teddy.item_id == teddy_id
            and teddy.get_instance_id() == teddy_instance
            and teddy.sprite.get_instance_id() == sprite_id
        ),
        "TAKE preserves ID node and sprite identity"
    )
    check(
        teddy.state == Toy.State.INVENTORY and teddy.storage_container == null,
        "TAKE clears container ownership"
    )
    check(box.get_visual_state() == box.OPEN_EMPTY, "taking last item selects OPEN EMPTY")
    check(needs.get_need(&"fun") == 7, "retrieving toy gives no Fun")
    check(service.items.size() == baseline_count, "normal store/take never spawns/deletes any toy")
    invariants("after retrieving Teddy")
    # Full container with unique physical fixtures: no new gameplay toys are added.
    await transfer_from_inventory(teddy)
    var originals = [teddy]
    for i in 11:
        var toy = fixture()
        originals.append(toy)
        check(data.store(toy, service), "store capacity item %d" % (i + 2))
    check(
        data.count() == 12 and data.stored_item_ids().size() == 12,
        "capacity is exactly twelve toys"
    )
    var overflow = fixture()
    var index = service.slots.find(overflow)
    var all_before = service.items.duplicate()
    var ids_before = data.stored_item_ids()
    await transfer_from_inventory(overflow)
    check(ui.message.text == "TOY BOX FULL", "full box displays TOY BOX FULL")
    check(
        (
            service.slots[index] == overflow
            and overflow.state == Toy.State.INVENTORY
            and overflow.storage_container == null
        ),
        "full box leaves overflow toy in original inventory slot"
    )
    check(
        data.stored_item_ids() == ids_before and service.items == all_before,
        "failed STORE loses or duplicates nothing"
    )
    # Full player inventory must not remove a stored toy.
    while service.slots.has(null):
        fixture()
    var full_slots = service.slots.duplicate()
    var item = data.slots[0]
    click(ui.box_buttons[0])
    await delay(0.03)
    click(ui.action)
    await delay(0.04)
    check(ui.message.text == "INVENTORY FULL", "full inventory displays INVENTORY FULL")
    check(
        data.slots[0] == item and item.state == Toy.State.STORED and item.storage_container == data,
        "failed TAKE keeps toy safely stored"
    )
    check(
        service.slots == full_slots and data.stored_item_ids() == ids_before,
        "failed TAKE changes neither ownership table"
    )
    invariants("after capacity failures")
    # Non-toys, stale references, duplicate IDs and wrong ownership are rejected.
    overflow.item_category = &"Clothing"
    check(
        not data.store(overflow, service) and data.last_error == "TOYS ONLY",
        "only Toy category accepted"
    )
    overflow.item_category = &"Toy"
    var other = Storage.new("other_box")
    check(not other.store(item, service), "stored item cannot also enter another container")
    check(not other.take(0, service), "wrong container cannot retrieve an item")
    check(not data.store(null, service), "null item rejected")
    var prior_id = overflow.item_id
    overflow.item_id = teddy_id
    check(not other.store(overflow, service), "duplicate item ID rejected")
    overflow.item_id = prior_id
    check(
        not data.take(-1, service) and not data.take(12, service),
        "invalid retrieval indices rejected safely"
    )
    # Close, reopen and repeated transfers retain the exact data object and IDs.
    var data_identity = data.get_instance_id()
    var stored_ids = data.stored_item_ids()
    click(ui.close_button)
    await delay()
    check(
        box.get_visual_state() == box.CLOSED and data.stored_item_ids() == stored_ids,
        "closing box preserves contents and shows CLOSED"
    )
    check(
        not actor.is_external_interaction_locked() and actor.can_start_toddler_interaction(),
        "close releases player control"
    )
    check(
        room.get_node("Interface/FurnitureControls").visible,
        "existing hidden room controls restored"
    )
    await open_box()
    check(
        (
            data.get_instance_id() == data_identity
            and box.storage_ui == ui
            and data.stored_item_ids() == stored_ids
        ),
        "reopen reuses storage data and UI without copies"
    )
    # Move fixture out of inventory solely to open a retrieval slot for the test.
    service.slots[index] = null
    overflow.set_state(Toy.State.WORLD)
    service.inventory_changed.emit()
    var reentrant = []
    var callback = func(): reentrant.append(data.take(0, service))
    data.contents_changed.connect(callback)
    check(data.take(0, service), "retrieval succeeds once space exists")
    data.contents_changed.disconnect(callback)
    check(reentrant == [false], "signal reentrancy cannot perform a second transfer")
    for i in 5:
        check(data.store(teddy, service), "repeat STORE %d" % i)
        check(data.take(data.slots.find(teddy), service), "repeat TAKE %d" % i)
    check(
        teddy.item_id == teddy_id and teddy.get_instance_id() == teddy_instance,
        "repeated transfers preserve original Teddy"
    )
    check(
        data.snapshot().stored_item_ids == data.stored_item_ids(),
        "organized ID snapshot available without save/load"
    )
    check(
        box.transform == box_transform and shape.shape.size == shape_size,
        "box scale position and collider geometry unchanged"
    )
    check(needs.get_need(&"fun") == 7, "all box operations award zero Fun")
    var pos = actor.global_position
    actor.toddler_motion.step(0.1, Vector2.RIGHT, true)
    check(
        actor.global_position == pos and not actor.toddler_motion.request_jump(),
        "existing lock blocks movement/run/jump during storage"
    )
    key(KEY_ESCAPE)
    await delay()
    check(
        ui.phase == "closed" and not actor.is_external_interaction_locked(),
        "Escape closes storage and returns controls"
    )
    # The retired test key no longer changes fake counts; unrelated Needs key survives.
    needs.set_need(&"hygiene", 5)
    key(KEY_0)
    await delay()
    check(
        (
            needs.get_need(&"hygiene") == 100
            and box.get_visual_state() == box.CLOSED
            and data.stored_item_ids() == box.storage_data.stored_item_ids()
        ),
        "0 retains Hygiene refill and cannot override real box state"
    )
    # Test cancellation and releasing only the lock this session acquired.
    await approach_box()
    key(KEY_E)
    key(KEY_ESCAPE)
    await delay()
    check(
        ui.phase == "closed" and not actor.is_external_interaction_locked(),
        "cancel during approach releases controls"
    )
    await open_box()
    actor.begin_external_interaction()
    ui.close()
    check(actor.is_external_interaction_locked(), "storage close preserves another owner's lock")
    actor.end_external_interaction()
    await delay()
    invariants("final ownership")
    # Held transfer is not fabricated: current upload contains no carry API/state.
    check(not Toy.State.has("HELD"), "uploaded baseline's absent carry state was not invented")
    await open_box()
    box.queue_free()
    await delay()
    check(not actor.is_external_interaction_locked(), "removing open box releases player control")
    check(
        is_instance_valid(teddy) and service.items.has(teddy),
        "box UI cleanup does not delete player toys"
    )
    room.queue_free()
    await delay()
    finish()


func finish():
    var failures = checks.filter(func(c): return not c.passed).size()
    var result = {
        "checks": checks,
        "failures": failures,
        "blocked":
        [
            "HELD -> STORED and Hand Slot clearing: uploaded project has no Carry/Hand Slot/Put Away implementation."
        ]
    }
    var f = FileAccess.open("res://storage_tests/results.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(result, "  "))
    f.close()
    print(
        "STORAGE CHECKS: ",
        checks.size(),
        " failures: ",
        failures,
        "; HELD transfer blocked (missing source system)"
    )
    quit(1 if failures else 0)
