extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
    call_deferred(&"_run")


func _run() -> void:
    var packed := load("res://scenes/universal_interaction_test_room.tscn") as PackedScene
    _check(packed != null, "Modular bed test room loads")
    if packed == null:
        _finish()
        return

    var room := packed.instantiate()
    root.add_child(room)
    await process_frame
    await physics_frame
    await physics_frame

    var player := room.get_node("Player") as CharacterBody2D
    var detector := player.get_node("InteractionDetector") as PlayerInteractionDetector
    var bed := room.get_node(
        "Interactables/Beds/ApprovedModularToddlerBed"
    ) as BedInteractable
    _check(player != null, "Current toddler player is instanced")
    _check(detector != null, "Reusable detector is present")
    _check(bed != null, "Approved modular toddler bed is present")
    if player == null or detector == null or bed == null:
        _finish()
        return

    _check(bed.has_node("BedBase"), "Bed base is a separate layer")
    _check(bed.has_node("Pillow"), "Pillow is a separate layer")
    _check(bed.has_node("BlanketFront"), "Blanket is a separate front layer")
    _check(
        bed.has_node("OccupantRig/SharedHeadlessBodyAnimation"),
        "One shared headless body animation is installed"
    )
    _check(
        bed.has_node("OccupantRig/HeadAttachment/HumanHead")
        and bed.has_node("OccupantRig/HeadAttachment/ElfHead"),
        "Human head attachment and future Elf attachment are modular"
    )

    player.global_position = bed.global_position + Vector2(150.0, 80.0)
    await _wait_physics_frames(5)
    _check(detector.get_current_target() == bed, "Approved bed is detected")
    _check(
        _action_ids(detector.get_current_interactions()) == [&"sleep"],
        "Clean bed exposes only Sleep"
    )

    _check(detector.execute_option(&"sleep"), "Sleep executes through detector")
    await _wait_seconds(1.4)
    _check(bed.is_occupied(), "Toddler remains in bed after entering")
    _check(bed.get_animation_phase() == "sleeping", "Enter sequence reaches sleeping")
    _check(
        player.has_method(&"is_resting") and bool(player.call(&"is_resting")),
        "Player is movement-locked while sleeping"
    )
    _check(bed.get_bed_state() == "messy", "Sleeping changes blanket state to messy")

    bed.wake_occupant()
    await _wait_seconds(1.4)
    _check(not bed.is_occupied(), "Get-out sequence clears bed occupancy")
    _check(bed.get_animation_phase() == "idle", "Get-out sequence returns to idle")
    _check(bed.get_bed_state() == "messy", "Blanket stays messy after getting out")

    player.global_position = bed.global_position + Vector2(150.0, 80.0)
    await _wait_physics_frames(5)
    _check(
        _action_ids(detector.get_current_interactions()).has(&"make_bed"),
        "Messy bed condition exposes Make Bed"
    )
    _check(detector.execute_option(&"make_bed"), "Make Bed executes")
    await _wait_seconds(0.8)
    _check(bed.get_bed_state() == "clean", "Make Bed finishes on clean frame")

    var original_variants := bed.get_variant_configuration()
    bed.cycle_frame_variant()
    bed.cycle_pillow_variant()
    bed.cycle_blanket_variant()
    var changed_variants := bed.get_variant_configuration()
    _check(
        original_variants != changed_variants,
        "Frame, pillow, and blanket variants are independently switchable"
    )

    player.global_position = Vector2(80.0, 680.0)
    await _wait_physics_frames(5)
    _check(detector.get_current_target() == null, "Walking away clears target")
    _check(detector.get_current_interactions().is_empty(), "Walking away clears prompt")
    _check(
        bed.get_persistent_state().get("bed_state") == "clean",
        "Bed state is save-ready"
    )
    _check(
        bed.get_persistent_state().has("frame_variant")
        and bed.get_persistent_state().has("pillow_variant")
        and bed.get_persistent_state().has("blanket_variant"),
        "Independent variant selection is save-ready"
    )

    room.queue_free()
    _finish()


func _wait_physics_frames(count: int) -> void:
    for _index in range(count):
        await physics_frame


func _wait_seconds(seconds: float) -> void:
    var deadline := Time.get_ticks_msec() + roundi(seconds * 1000.0)
    while Time.get_ticks_msec() < deadline:
        await process_frame


func _action_ids(options: Array[Dictionary]) -> Array[StringName]:
    var ids: Array[StringName] = []
    for option in options:
        ids.append(StringName(option.get("id", &"")))
    return ids


func _check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures.append(message)
        push_error("FAIL: " + message)


func _finish() -> void:
    if failures.is_empty():
        print("MODULAR BED RUNTIME TEST: PASS")
        quit(0)
    else:
        print("MODULAR BED RUNTIME TEST: FAIL (", failures.size(), ")")
        quit(1)
