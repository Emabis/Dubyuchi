extends SceneTree
const SlotKeys = preload("res://scripts/interaction/slot_shortcut.gd")
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")


class FourActions:
    extends Interactable
    var selected: StringName

    func _ready():
        super._ready()
        collision_layer = 4
        collision_mask = 0
        var shape = CollisionShape2D.new()
        shape.shape = CircleShape2D.new()
        shape.shape.radius = 20
        add_child(shape)

    func _build_interactions(_actor: Node) -> Array[Dictionary]:
        return [
            make_interaction(&"one", "One"),
            make_interaction(&"two", "Two"),
            make_interaction(&"three", "Three"),
            make_interaction(&"four", "Four")
        ]

    func _execute_interaction(id: StringName, _actor: Node) -> bool:
        selected = id
        return true


var checks: Array = []
var room: Node
var actor: Node
var detector: Node
var prompt: Node
var dresser: Node
var box: Node
var inventory: Node


func _initialize():
    call_deferred("run")


func check(ok: bool, label: String):
    checks.append({"passed": ok, "check": label})
    if not ok:
        push_error(label)


func delay(seconds := 0.12):
    await create_timer(seconds, true, false, true).timeout


func key_event(code: int, shift := false, echo := false) -> InputEventKey:
    var e = InputEventKey.new()
    e.keycode = code
    e.physical_keycode = code
    e.shift_pressed = shift
    e.pressed = true
    e.echo = echo
    return e


func key(code: int, shift := false):
    var e = key_event(code, shift)
    root.push_input(e, true)
    e = e.duplicate()
    e.pressed = false
    root.push_input(e, true)


func goto_dresser():
    actor.position = dresser.get_interaction_anchor_global_position(actor) + Vector2(0, 24)
    await delay(0.25)
    check(detector.get_current_target() == dresser, "existing detector chooses dresser")


func goto_box():
    actor.global_position = (
        box.global_position
        + Vector2(0, 35)
        - (actor.body_collision.global_position - actor.global_position)
    )
    await delay(0.25)
    check(detector.get_current_target() == box, "existing detector chooses Toy Box")


func map_snapshot() -> Dictionary:
    var d = {}
    for action in InputMap.get_actions():
        d[action] = InputMap.action_get_events(action).map(func(e): return var_to_str(e))
    return d


func run():
    # Register a pre-existing plain-4 action and prove installation is additive.
    InputMap.add_action(&"existing_four_test")
    var four = InputEventKey.new()
    four.physical_keycode = KEY_4
    InputMap.action_add_event(&"existing_four_test", four)
    var before = map_snapshot()
    SlotKeys.install()
    var after = map_snapshot()
    for action in before:
        check(before[action] == after[action], "existing input binding retained: " + action)
    var event_count = InputMap.action_get_events(SlotKeys.ACTION).size()
    SlotKeys.install()
    check(
        InputMap.action_get_events(SlotKeys.ACTION).size() == event_count,
        "binding installation is idempotent"
    )
    check(SlotKeys.pressed(key_event(KEY_4, true)), "Shift+4 matches dedicated action")
    check(not SlotKeys.matches(key_event(KEY_4)), "plain 4 does not match slot action")
    check(not SlotKeys.pressed(key_event(KEY_4, true, true)), "key repeat is ignored")
    for modifier in ["ctrl_pressed", "alt_pressed", "meta_pressed"]:
        var e = key_event(KEY_4, true)
        e.set(modifier, true)
        check(not SlotKeys.matches(e), "extra modifier does not hijack chord: " + modifier)
    check(SlotKeys.pressed(key_event(KEY_DOLLAR)), "logical dollar key accepted")
    check(SlotKeys.pressed(key_event(KEY_DOLLAR, true)), "shifted logical dollar key accepted")
    room = load("res://scenes/universal_interaction_test_room.tscn").instantiate()
    root.add_child(room)
    current_scene = room
    await delay(0.6)
    actor = room.get_node("Player")
    detector = actor.get_node("InteractionDetector")
    prompt = room.get_node("Interface/InteractionUI")
    dresser = room.get_node("Interactables/Storage/WhiteDresser")
    box = room.get_node("Interactables/OtherInteractables/ToyBox")
    inventory = room.get_node("ToyInventory")
    var outfit_before = actor.get_equipped_clothing_items().duplicate(true)
    await goto_dresser()
    check(
        (
            prompt.prompt_label.text.contains("E —")
            and prompt.prompt_label.text.contains("$ — Open Slots")
        ),
        "dresser prompt retains E and adds small slot hint"
    )
    check(
        prompt.prompt_panel.get_global_rect().encloses(prompt.prompt_label.get_global_rect()),
        "two-line prompt fits existing panel"
    )
    check(
        not prompt.prompt_panel.get_global_rect().intersects(
            room.get_node("NeedsHUD").panel.get_global_rect()
        ),
        "slot hint clears existing Needs HUD"
    )
    key(KEY_4)
    await delay()
    check(dresser.wardrobe == null, "plain 4 does not open dresser")
    key(KEY_4, true)
    check(dresser.wardrobe != null, "dollar creates existing wardrobe session")
    if dresser.wardrobe == null:
        return finish()
    var wardrobe = dresser.wardrobe
    var wardrobe_id = wardrobe.get_instance_id()
    check(
        wardrobe.phase == "approaching" and actor.is_external_interaction_locked(),
        "slot shortcut reuses existing approach and lock"
    )
    for i in 8:
        root.push_input(key_event(KEY_4, true, true), true)
    await delay(0.6)
    check(
        wardrobe.phase == "open" and wardrobe.category == "OUTFITS",
        "dollar opens directly to OUTFITS"
    )
    check(
        wardrobe.cards.size() == 9 and wardrobe.grid.columns == 3,
        "exactly nine existing outfit slots in three columns"
    )
    check(box.storage_ui == null, "dresser shortcut does not open Toy Box")
    var saved_before = wardrobe.outfits.slots.duplicate(true)
    var outfit_service_id = wardrobe.outfits.get_instance_id()
    key(KEY_4, true)
    await delay()
    check(
        (
            wardrobe.get_instance_id() == wardrobe_id
            and wardrobe.outfits.get_instance_id() == outfit_service_id
        ),
        "repeated dollar reuses same wardrobe and outfit data"
    )
    wardrobe.open_slot(0)
    key(KEY_ESCAPE)
    await delay()
    check(
        wardrobe.phase == "closed" and not actor.is_external_interaction_locked(),
        "one Escape closes wardrobe even with outfit action menu open"
    )
    check(
        (
            wardrobe.outfits.slots == saved_before
            and actor.get_equipped_clothing_items() == outfit_before
        ),
        "closing preserves saved outfits and current clothing"
    )
    await goto_dresser()
    key(KEY_E)
    await delay(0.6)
    check(
        wardrobe.phase == "open" and wardrobe.category == "CLOTHES",
        "E still opens normal wardrobe clothing view"
    )
    key(KEY_4, true)
    await delay()
    check(
        (
            wardrobe.phase == "open"
            and wardrobe.category == "OUTFITS"
            and wardrobe.get_instance_id() == wardrobe_id
        ),
        "dollar in active wardrobe switches to existing outfit slots"
    )
    key(KEY_ESCAPE)
    await delay()
    await goto_dresser()
    key(KEY_4, true)
    key(KEY_ESCAPE)
    await delay()
    check(
        wardrobe.phase == "closed" and not actor.is_external_interaction_locked(),
        "Escape during approach safely cancels"
    )
    # Seed real storage through the existing pickup/store APIs, not new data.
    var teddy = inventory.items[0]
    for offset in [Vector2(0, 30), Vector2(-55, 0), Vector2(55, 0), Vector2(0, 55)]:
        actor.global_position = (
            teddy.global_position
            + offset
            - (actor.body_collision.global_position - actor.global_position)
        )
        await delay(0.2)
        if teddy.can_interact(actor):
            break
    check(teddy.perform_interaction(&"pickup_toy", actor), "existing pickup still works")
    check(box.storage_data.store(teddy, inventory), "existing storage accepts original Teddy")
    var storage_id = box.storage_data.get_instance_id()
    var ids = box.storage_data.stored_item_ids()
    await goto_box()
    check(
        (
            prompt.prompt_label.text.contains("E —")
            and prompt.prompt_label.text.contains("$ — Open Slots")
        ),
        "Toy Box prompt includes both controls"
    )
    key(KEY_4)
    await delay()
    check(box.storage_ui == null, "plain 4 does not open Toy Box")
    key(KEY_4, true)
    await delay(0.6)
    var ui = box.storage_ui
    check(ui != null and ui.phase == "open", "dollar opens existing Toy Box storage")
    if ui == null:
        return finish()
    check(
        ui.inventory_buttons.size() == 6 and ui.box_buttons.size() == 12,
        "same player inventory and twelve storage slots"
    )
    check(
        ui.box_icons[0].texture == teddy.sprite.texture and box.storage_data.slots[0] == teddy,
        "stored original toy appears correctly in slot"
    )
    check(wardrobe.phase == "closed", "Toy Box shortcut does not open wardrobe")
    var ui_id = ui.get_instance_id()
    for i in 8:
        root.push_input(key_event(KEY_4, true, true), true)
    key(KEY_4, true)
    await delay()
    check(
        (
            ui.phase == "open"
            and ui.get_instance_id() == ui_id
            and box.storage_data.get_instance_id() == storage_id
        ),
        "holding/repressing dollar does not close duplicate or recreate storage"
    )
    ui.select_stored(0)
    key(KEY_ESCAPE)
    await delay()
    check(
        ui.phase == "closed" and not actor.is_external_interaction_locked(),
        "one Escape closes storage including TAKE submenu and returns control"
    )
    check(
        box.storage_data.stored_item_ids() == ids and teddy.state == Toy.State.STORED,
        "close keeps all stored toys and IDs"
    )
    await goto_box()
    key(KEY_E)
    await delay(0.6)
    check(
        ui.phase == "open" and ui.get_instance_id() == ui_id,
        "normal E still opens existing Toy Box"
    )
    key(KEY_ESCAPE)
    await delay()
    # Test no compatible target and existing four-choice interaction picker.
    actor.position = Vector2(1200, 900)
    await delay(0.3)
    check(detector.get_current_target() == null, "no furniture target when away")
    key(KEY_4, true)
    await delay()
    check(
        (
            ui.phase == "closed"
            and wardrobe.phase == "closed"
            and not actor.is_external_interaction_locked()
        ),
        "dollar with no target does nothing"
    )
    var fake = FourActions.new()
    fake.position = actor.global_position
    fake.interaction_name = "Four-action test fixture"
    room.add_child(fake)
    await delay(0.3)
    check(
        detector.get_current_target() == fake, "existing detector selects unrelated action fixture"
    )
    check(not prompt.prompt_label.text.contains("$ —"), "unrelated prompt gets no storage hint")
    key(KEY_E)
    await delay()
    check(prompt.is_action_menu_open(), "existing E multi-action menu still opens")
    key(KEY_4, true)
    await delay()
    check(
        (
            fake.selected == &""
            and prompt.is_action_menu_open()
            and ui.phase == "closed"
            and wardrobe.phase == "closed"
        ),
        "dollar does not select fourth action or open unrelated furniture"
    )
    var fourth_option: StringName = prompt._menu_options[3].id
    key(KEY_4)
    await delay()
    check(fake.selected == fourth_option, "plain 4 still chooses fourth interaction option")
    fake.queue_free()
    await delay()
    await goto_box()
    paused = true
    key(KEY_4, true)
    await delay()
    paused = false
    check(ui.phase == "closed", "paused simulation does not open storage")
    await goto_box()
    actor.begin_external_interaction()
    key(KEY_4, true)
    await delay()
    check(
        ui.phase == "closed" and actor.is_external_interaction_locked(),
        "unrelated external interaction lock respected"
    )
    actor.end_external_interaction()
    check(
        (
            actor.get_equipped_clothing_items() == outfit_before
            and box.storage_data.stored_item_ids() == ids
        ),
        "complete shortcut test preserves clothing and toy data"
    )
    room.queue_free()
    await delay()
    finish()


func finish():
    var failed = checks.filter(func(c): return not c.passed).size()
    var f = FileAccess.open("res://slot_shortcut_tests/results.json", FileAccess.WRITE)
    f.store_string(JSON.stringify({"checks": checks, "failures": failed}, "  "))
    f.close()
    print("SLOT SHORTCUT CHECKS: ", checks.size(), " failures: ", failed)
    quit(1 if failed else 0)
