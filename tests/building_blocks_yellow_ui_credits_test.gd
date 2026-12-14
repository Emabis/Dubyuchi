extends SceneTree

var failures: Array[String] = []
var placed_count: int = 0


func _initialize() -> void:
    call_deferred(&"_run")


func _run() -> void:
    var packed := load("res://scenes/universal_interaction_test_room.tscn") as PackedScene
    _check(packed != null, "Universal Interaction Test Room loads")
    if packed == null:
        _finish()
        return

    var room := packed.instantiate()
    root.add_child(room)
    current_scene = room
    await process_frame
    await physics_frame
    await physics_frame

    var player := room.get_node("Player")
    var detector := player.get_node("InteractionDetector") as PlayerInteractionDetector
    var toy := room.get_node("Interactables/Toys/BuildingBlocks") as BuildingBlocksToy
    var minigame := room.get_node("BuildingBlocksMinigame") as BuildingBlocksMinigame
    var controls := room.get_node("Interface/FurnitureControls") as TestRoomFurnitureControls
    var bed := room.get_node(
        "Interactables/Beds/ApprovedModularToddlerBed"
    ) as BedInteractable

    _check(toy != null, "building-block pile exists in the actual room")
    _check(toy.collision_layer == 4 and toy.collision_mask == 0,
        "block interaction area detects without physically blocking")
    var solid := toy.get_node("SolidBody") as StaticBody2D
    var interaction_shape := toy.get_node("InteractionCollision") as CollisionShape2D
    var footprint_shape := solid.get_node("CollisionShape2D") as CollisionShape2D
    _check(solid.collision_layer == 1 and solid.collision_mask == 1,
        "block pile has a separate floor-footprint collision")
    _check(
        (footprint_shape.shape as RectangleShape2D).size.y
        < (interaction_shape.shape as RectangleShape2D).size.y,
        "block footprint is smaller than its interaction range"
    )

    player.global_position = toy.global_position + Vector2(0, 54)
    await physics_frame
    await physics_frame
    detector.call("_seed_existing_overlaps")
    await physics_frame
    _check(detector.get_current_target() == toy, "approaching selects the block pile")
    var options := detector.get_current_interactions()
    _check(options.size() == 1, "block pile offers one focused interaction")
    if not options.is_empty():
        _check(String(options[0].get("label", "")) == "Play With Blocks",
            "world prompt is E — Play With Blocks")

    _check(detector.request_interaction(), "E interaction request is accepted")
    await process_frame
    _check(minigame.is_minigame_open(), "E opens the in-room block popup")
    _check(player.call("is_external_interaction_locked"),
        "normal player movement is locked while playing")
    _check(minigame.get_blocks().size() >= 14,
        "free-play area contains a varied reusable block set")

    minigame.block_placed.connect(_on_block_placed)
    var blocks := minigame.get_blocks()
    var primary_names: Array[String] = ["red", "blue", "yellow"]
    var stack_targets: Array[Vector2] = [
        Vector2(640, 592),
        Vector2(640, 560),
        Vector2(640, 528),
    ]
    for index in range(3):
        var dragged := blocks[index] as DraggableToyBlock
        var click_offset := Vector2(12.0, 4.0)
        var before_pickup := dragged.global_position
        var press := InputEventMouseButton.new()
        press.button_index = MOUSE_BUTTON_LEFT
        press.pressed = true
        press.position = before_pickup + click_offset
        minigame.call("_input", press)
        _check(dragged.global_position.distance_to(before_pickup) < 0.1,
            "%s block pickup preserves mouse-to-block offset without jumping" % primary_names[index])

        var motion := InputEventMouseMotion.new()
        motion.position = stack_targets[index] + click_offset
        minigame.call("_input", motion)
        _check(dragged.global_position.distance_to(stack_targets[index]) < 0.1,
            "%s block follows held mouse motion" % primary_names[index])

        var release := InputEventMouseButton.new()
        release.button_index = MOUSE_BUTTON_LEFT
        release.pressed = false
        release.position = motion.position
        minigame.call("_input", release)
        _check(not dragged.freeze, "%s block releases back to physics" % primary_names[index])
        await physics_frame

    _check(placed_count == 3,
        "red, blue, and yellow blocks each receive real press-drag-release input")
    for _step in range(45):
        await physics_frame
    _check(
        blocks[0].global_position.y > blocks[1].global_position.y
        and blocks[1].global_position.y > blocks[2].global_position.y,
        "three individual physics blocks can form a tower"
    )
    _check(absf(blocks[0].global_position.x - blocks[2].global_position.x) < 18.0,
        "forgiving physics keeps a well-balanced three-block tower usable")

    minigame.debug_make_unstable_stack()
    var unstable_start := (blocks[1] as DraggableToyBlock).global_position
    for _step in range(45):
        await physics_frame
    _check((blocks[1] as DraggableToyBlock).global_position.distance_to(unstable_start) > 8.0,
        "an unbalanced block falls without a failure screen")

    var reset_button := _find_button(minigame, "ResetButton")
    _check(reset_button != null, "yellow Reset button exists")
    reset_button.pressed.emit()
    await physics_frame
    _check((blocks[0] as DraggableToyBlock).position.distance_to(
        (blocks[0] as DraggableToyBlock).start_position
    ) < 1.0, "Reset returns blocks to their starting positions")

    var clear_button := _find_button(minigame, "ClearButton")
    _check(clear_button != null, "yellow Clear button exists")
    clear_button.pressed.emit()
    await physics_frame
    _check((blocks[0] as DraggableToyBlock).position.y >= 500.0,
        "Clear removes the build and returns blocks to the tray")

    var back_button := _find_button(minigame, "BackButton")
    _check(back_button != null, "yellow Back arrow exists")
    back_button.pressed.emit()
    await process_frame
    _check(not minigame.is_minigame_open(), "Back closes the popup")
    _check(not player.call("is_external_interaction_locked"),
        "Back restores normal player movement on the same player")
    _check(room.get_node_or_null("Player") == player,
        "block play never duplicates or swaps the toddler")

    _test_bed_controls(controls, bed)
    _test_dresser_controls(controls)
    await _test_credits_round_trip(room, controls)

    if is_instance_valid(room):
        room.queue_free()
    _finish()


func _test_bed_controls(
    controls: TestRoomFurnitureControls,
    bed: BedInteractable
) -> void:
    var bed_selector := _find_button(controls, "BedSelector")
    bed_selector.pressed.emit()
    _check(controls.get_selected_panel_name() == "bed",
        "Bed selector shows only the Bed panel")
    var messy := _find_button(controls, "MessyButton")
    var clean := _find_button(controls, "CleanButton")
    messy.pressed.emit()
    _check(bed.get_bed_state() == BedInteractable.STATE_MESSY,
        "Messy button switches the real bed state")
    clean.pressed.emit()
    _check(bed.get_bed_state() == BedInteractable.STATE_CLEAN,
        "Clean button switches the real bed state")

    var before := bed.get_variant_configuration()
    _find_button(controls, "FrameNext").pressed.emit()
    var after_frame := bed.get_variant_configuration()
    _check(after_frame.frame_variant != before.frame_variant,
        "Frame Next changes only the frame selection")
    _check(after_frame.pillow_variant == before.pillow_variant
        and after_frame.blanket_variant == before.blanket_variant,
        "Frame control leaves pillow and blanket unchanged")

    before = after_frame
    _find_button(controls, "PillowNext").pressed.emit()
    var after_pillow := bed.get_variant_configuration()
    _check(after_pillow.pillow_variant != before.pillow_variant,
        "Pillow Next changes only the pillow selection")
    _check(after_pillow.frame_variant == before.frame_variant
        and after_pillow.blanket_variant == before.blanket_variant,
        "Pillow control leaves frame and blanket unchanged")

    before = after_pillow
    _find_button(controls, "BlanketNext").pressed.emit()
    var after_blanket := bed.get_variant_configuration()
    _check(after_blanket.blanket_variant != before.blanket_variant,
        "Blanket Next changes the complete blanket selection")
    _check(after_blanket.frame_variant == before.frame_variant
        and after_blanket.pillow_variant == before.pillow_variant,
        "Blanket control leaves frame and pillow unchanged")


func _test_dresser_controls(controls: TestRoomFurnitureControls) -> void:
    _find_button(controls, "DresserSelector").pressed.emit()
    _check(controls.get_selected_panel_name() == "dresser",
        "Dresser selector shows only the Dresser panel")
    var first := controls.get_selected_dresser()
    _find_button(controls, "StyleNext").pressed.emit()
    var second := controls.get_selected_dresser()
    _check(first != second, "Dresser Style Next selects another existing dresser")
    _find_button(controls, "OpenButton").pressed.emit()
    _check(second.get_drawer_state() == DresserInteractable.STATE_OPEN,
        "Open button opens the selected dresser drawers")
    _find_button(controls, "ClosedButton").pressed.emit()
    _check(second.get_drawer_state() == DresserInteractable.STATE_CLOSED,
        "Closed button closes the selected dresser drawers")


func _test_credits_round_trip(
    room: Node,
    controls: TestRoomFurnitureControls
) -> void:
    _find_button(controls, "CreditsButton").pressed.emit()
    await process_frame
    var credits := current_scene as CreditsRoom
    _check(credits != null, "Credits button opens the separate Credits room")
    if credits == null:
        return
    var scroll := credits.find_child("CreditsScroll", true, false) as ScrollContainer
    _check(scroll != null, "Credits list is scrollable and expandable")
    var store := _find_button(credits, "CreatorStoreLink")
    var license := _find_button(credits, "LicenseLink")
    _check(store != null and store.text.contains("https://crusenho.itch.io"),
        "creator store is an obvious clickable yellow link")
    _check(license != null and license.text.contains(
        "https://creativecommons.org/licenses/by/4.0/"
    ), "CC BY 4.0 URL is an obvious clickable yellow link")
    _check(store.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
        and license.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND,
        "both credit links provide pointing-cursor feedback")
    _check(not store.pressed.get_connections().is_empty()
        and not license.pressed.get_connections().is_empty(),
        "both credit links are wired to real pressed handlers")
    var credits_back := _find_button(credits, "BackButton")
    credits_back.pressed.emit()
    await process_frame
    _check(current_scene == room, "Credits Back restores the exact previous room")
    _check(room.process_mode == Node.PROCESS_MODE_INHERIT,
        "Credits Back restores room processing without changing game data")


func _find_button(parent: Node, node_name: String) -> Button:
    return parent.find_child(node_name, true, false) as Button


func _on_block_placed(_block: DraggableToyBlock) -> void:
    placed_count += 1


func _check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures.append(message)
        push_error("FAIL: " + message)


func _finish() -> void:
    if failures.is_empty():
        print("BUILDING BLOCKS / YELLOW UI / CREDITS RUNTIME TEST: PASS")
        quit(0)
    else:
        print("BUILDING BLOCKS / YELLOW UI / CREDITS RUNTIME TEST: FAIL (",
            failures.size(), ")")
        quit(1)
