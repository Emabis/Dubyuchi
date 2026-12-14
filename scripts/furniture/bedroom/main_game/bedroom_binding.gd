extends Node
## Actor-side registration of existing approved controllers, not a new animation system.
var actor: CharacterBody2D
var age: String
var motor: Node
var bed: Node
var kid_bed: Node
var use: Node
var pending_toggle: Node2D
var desired_open := false


func setup(base: CharacterBody2D, stage: String, movement: Node = null):
    actor = base
    age = stage
    motor = movement
    bed = preload("res://scripts/furniture/interactions/interaction_controller.gd").new()
    actor.get_parent().add_child(bed)
    bed.setup(actor, age, motor)
    kid_bed = preload("res://scripts/furniture/bedroom/bed_interaction.gd").new()
    actor.get_parent().add_child(kid_bed)
    kid_bed.setup(actor, age, motor)
    use = preload("res://scripts/furniture/bedroom/furniture_use.gd").new()
    actor.get_parent().add_child(use)
    use.setup(actor, age, motor)


func busy() -> bool:
    return bed.busy or kid_bed.busy or use.busy


func request(item: Node2D, action: StringName) -> bool:
    if busy():
        return false
    if item.furniture_id == "BED_01":
        return bed.request(item, "left" if action == &"sleep_left" else "right")
    if item.furniture_id == "BED_KID_01":
        return kid_bed.request(item)
    if item.definition.get("bedroom_action", "") == "desk_link":
        item = item.get_node_or_null(item.paired_furniture)
        if item == null:
            return false
    use.keep_open_after_use = null
    if action == &"toggle":
        desired_open = item.get_meta("physical_animation").target == 0
        # Approved approach/reach/exit sequence; retain chosen state afterward.
        use.keep_open_after_use = desired_open
    var ok = use.request(item)
    if ok and action == &"toggle":
        pending_toggle = item
    if not ok:
        use.keep_open_after_use = null
    return ok


func _process(_dt):
    if pending_toggle and not use.busy:
        pending_toggle.interaction.notify_interactions_changed()
        pending_toggle = null


func _unhandled_input(event: InputEvent):
    if event.is_action_pressed("interact") and busy():
        if bed.busy:
            bed.requested_finish = true
        elif kid_bed.busy:
            kid_bed.requested_finish = true
        get_viewport().set_input_as_handled()


func _exit_tree():
    for controller in [bed, kid_bed, use]:
        if is_instance_valid(controller):
            controller.queue_free()
