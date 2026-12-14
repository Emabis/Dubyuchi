extends Node
## One shared physical inventory, using the actor's existing pocket rules.
signal inventory_changed
signal mode_changed
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")
const Settings = preload("res://scripts/toys/pickup/toy_settings.gd")
const ToyUI = preload("res://scripts/toys/pickup/toy_inventory_ui.gd")
var actor: CharacterBody2D
var room: Node2D
var hud: CanvasLayer
var ui: Node
var items: Array = []
var slots: Array = [null, null, null, null, null, null]
var active_item: Area2D
var _lock_owned := false
var _play_elapsed := 0.0
var play_motion: Node
var _saved_detector_mode := Node.PROCESS_MODE_INHERIT
var placement_valid := false
var placement_reason := ""
var _world_parent: Node2D


func _enter_tree() -> void:
    if is_node_ready():
        call_deferred("_bind_pockets")


func _bind_pockets() -> void:
    actor.pocket_inventory.bind_physical_inventory(self)
    actor.clothing_equipment.capacity_change_allowed = actor.pocket_inventory.can_use_capacity
    if not actor.pocket_inventory.capacity_changed.is_connected(_capacity_changed):
        actor.pocket_inventory.capacity_changed.connect(_capacity_changed)
    actor._refresh_equipment_capacity()
    inventory_changed.emit()


static func install(target: Node2D) -> Node:
    if target.has_node("ToyInventory"):
        return target.get_node("ToyInventory")
    var service = load("res://scripts/toys/pickup/toy_inventory.gd").new()
    service.name = "ToyInventory"
    target.add_child(service)
    return service


func _ready() -> void:
    room = get_parent()
    actor = room.get_node("Player")
    hud = room.get_node("InventoryHUD")
    _bind_pockets()
    process_mode = Node.PROCESS_MODE_PAUSABLE
    _world_parent = Node2D.new()
    _world_parent.name = "PickupToys"
    room.add_child(_world_parent)
    for definition in Settings.TOYS:
        var toy = Toy.new()
        toy.name = String(definition.id).capitalize().replace(" ", "")
        toy.definition = definition
        toy.item_id = "test_room.pickup." + definition.id + ".001"
        toy.controller = self
        toy.position = definition.start
        _world_parent.add_child(toy)
        items.append(toy)
    play_motion = preload("res://scripts/toys/pickup/seated_toy_play.gd").new()
    play_motion.name = "SeatedToyPlay"
    play_motion.service = self
    add_child(play_motion)
    play_motion.phase_changed.connect(func(): mode_changed.emit())
    ui = ToyUI.new()
    ui.name = "ToyInventoryUI"
    ui.service = self
    hud.add_child(ui)
    hud.visibility_changed.connect(_hud_visibility_changed)


func _capacity_changed() -> void:
    inventory_changed.emit()


func usable_slot_count() -> int:
    return actor.pocket_inventory.get_usable_slot_count()


func first_free_pocket_slot() -> int:
    for index in usable_slot_count():
        if slots[index] == null:
            return index
    return -1


func has_occupied_slot_after(limit: int) -> bool:
    for index in range(limit, slots.size()):
        if slots[index] != null:
            return true
    return false


func get_pocket_item_types() -> Array[String]:
    var result: Array[String] = []
    var seen: Dictionary = {}
    for item in slots:
        if not is_instance_valid(item) or seen.has(item.get_instance_id()):
            continue
        if item.state not in [Toy.State.INVENTORY, Toy.State.IN_USE, Toy.State.DROP_PREVIEW]:
            continue
        seen[item.get_instance_id()] = true
        result.append(String(item.definition.get("inventory_item_id", "")))
    return result


func pocket_rejection(item: Node) -> String:
    if not is_instance_valid(item) or not items.has(item):
        return "ITEM UNAVAILABLE"
    return actor.pocket_inventory.get_pickup_rejection(
        String(item.definition.get("inventory_item_id", ""))
    )


func pick_up_by_catalog_id(id: String) -> bool:
    for item in items:
        if (
            item.state == Toy.State.WORLD
            and item.definition.get("inventory_item_id", "") == id
            and can_pick_up(item, actor)
        ):
            return pick_up(item, actor)
    return false


func available() -> bool:
    if not is_instance_valid(actor) or not is_inside_tree() or get_tree().paused:
        return false
    if is_instance_valid(play_motion) and play_motion.phase != play_motion.IDLE:
        return false
    if active_item != null or actor.is_external_interaction_locked():
        return false
    if not actor.can_start_toddler_interaction() or not actor.movement_enabled:
        return false
    if not hud.visible:
        return false
    var prompt = room.get_node("Interface/InteractionUI")
    return not prompt.is_action_menu_open()


func actor_floor_position() -> Vector2:
    return actor.body_collision.global_position


func can_pick_up(toy: Area2D, who: Node) -> bool:
    if who != actor or not available() or not items.has(toy):
        return false
    if toy.state != Toy.State.WORLD:
        return false
    var detector = actor.get_node("InteractionDetector")
    if not detector.get_overlapping_areas().has(toy):
        return false
    return (
        actor_floor_position().distance_to(toy.global_position) <= Settings.PICKUP_DISTANCE
        and _clear_line(toy.global_position, toy)
    )


func pick_up(toy: Area2D, who: Node) -> bool:
    if not can_pick_up(toy, who):
        return false
    var reason := pocket_rejection(toy)
    if not reason.is_empty():
        ui.show_feedback(reason)
        return false
    var index := first_free_pocket_slot()
    slots[index] = toy
    toy.set_state(Toy.State.INVENTORY)
    inventory_changed.emit()
    return true


func start_play(index: int) -> bool:
    if not _can_select(index):
        return false
    if not play_motion.begin(slots[index]):
        return false
    active_item = slots[index]
    active_item.set_state(Toy.State.IN_USE)
    active_item.sprite.hide()
    room.get_node("Interface/InteractionUI/PromptPanel").hide()
    _play_elapsed = 0
    inventory_changed.emit()
    mode_changed.emit()
    return true


func stop_play() -> void:
    if active_item == null or active_item.state != Toy.State.IN_USE:
        return
    active_item.set_state(Toy.State.INVENTORY)
    active_item = null
    _play_elapsed = 0
    play_motion.request_stop()
    inventory_changed.emit()
    mode_changed.emit()


func _can_select(index: int) -> bool:
    return (
        index >= 0
        and index < usable_slot_count()
        and slots[index] != null
        and slots[index].state == Toy.State.INVENTORY
        and available()
    )


func begin_drop(index: int) -> bool:
    if not _can_select(index):
        return false
    active_item = slots[index]
    active_item.set_state(Toy.State.DROP_PREVIEW)
    _begin_lock()
    update_drop_position(room.get_global_mouse_position())
    inventory_changed.emit()
    mode_changed.emit()
    return true


func update_drop_position(point: Vector2) -> void:
    if active_item == null or active_item.state != Toy.State.DROP_PREVIEW:
        return
    active_item.global_position = point.round()
    placement_reason = drop_rejection(active_item.global_position, active_item)
    placement_valid = placement_reason.is_empty()
    active_item.sprite.modulate = (
        Color(1, 1, 1, 0.55) if placement_valid else Color(1, 0.25, 0.25, 0.6)
    )
    mode_changed.emit()


func confirm_drop() -> bool:
    if active_item == null or active_item.state != Toy.State.DROP_PREVIEW:
        return false
    update_drop_position(active_item.global_position)
    if not placement_valid:
        return false
    var toy = active_item
    var index := slots.find(toy)
    if index < 0:
        return false
    slots[index] = null
    toy.set_state(Toy.State.WORLD)
    active_item = null
    _end_lock()
    inventory_changed.emit()
    mode_changed.emit()
    return true


func cancel_drop() -> void:
    if active_item == null or active_item.state != Toy.State.DROP_PREVIEW:
        return
    active_item.set_state(Toy.State.INVENTORY)
    active_item = null
    placement_valid = false
    _end_lock()
    inventory_changed.emit()
    mode_changed.emit()


func _begin_lock() -> void:
    actor.begin_external_interaction()
    _lock_owned = true
    var detector = actor.get_node("InteractionDetector")
    _saved_detector_mode = detector.process_mode
    detector.process_mode = Node.PROCESS_MODE_DISABLED
    room.get_node("Interface/InteractionUI").cancel_action_menu()
    room.get_node("Interface/InteractionUI/PromptPanel").hide()


func _end_lock() -> void:
    if not is_instance_valid(actor) or not _lock_owned:
        return
    actor.end_external_interaction()
    _lock_owned = false
    var detector = actor.get_node("InteractionDetector")
    detector.process_mode = _saved_detector_mode
    detector._refresh_target()
    detector.interactions_changed.emit(
        detector.get_current_target(), detector.get_current_interactions()
    )


func _process(delta: float) -> void:
    if active_item == null:
        return
    if not actor.get_node("CharacterNeeds").is_simulating():
        return
    if active_item.state == Toy.State.IN_USE:
        _advance_play(delta)
    elif active_item.state == Toy.State.DROP_PREVIEW:
        update_drop_position(active_item.global_position)


func _advance_play(delta: float) -> void:
    if active_item == null or active_item.state != Toy.State.IN_USE:
        return
    var needs = actor.get_node("CharacterNeeds")
    if (
        not needs.is_simulating()
        or not play_motion.is_playing()
        or not actor.is_external_interaction_locked()
    ):
        return
    if not is_finite(delta) or delta <= 0:
        return
    _play_elapsed += delta
    while _play_elapsed >= Settings.PLAY_FUN_INTERVAL:
        _play_elapsed -= Settings.PLAY_FUN_INTERVAL
        needs.add_need(&"fun", Settings.PLAY_FUN_GAIN)


func _input(event: InputEvent) -> void:
    if play_motion.phase != play_motion.IDLE:
        if event is InputEventKey and event.echo:
            if (
                event.is_action(&"interact")
                or event.is_action(&"ui_cancel")
                or event.is_action(&"sit_floor")
            ):
                get_viewport().set_input_as_handled()
            return
        if (
            event.is_action_pressed(&"interact")
            or event.is_action_pressed(&"ui_cancel")
            or event.is_action_pressed(&"sit_floor")
        ):
            stop_play()
            get_viewport().set_input_as_handled()
        elif (
            event is InputEventMouseButton
            and event.pressed
            and event.button_index == MOUSE_BUTTON_LEFT
        ):
            # The original sitting state consumes mouse events before GUI dispatch.
            # Route only the visible STOP hit here; other sitting input stays unchanged.
            if (
                ui.stop_button.is_visible_in_tree()
                and ui.stop_button.get_global_rect().has_point(event.position)
            ):
                stop_play()
                get_viewport().set_input_as_handled()
        return
    if active_item == null:
        return
    if active_item.state == Toy.State.DROP_PREVIEW and event is InputEventMouseMotion:
        update_drop_position(room.get_canvas_transform().affine_inverse() * event.position)
        return
    if event is InputEventKey and event.echo:
        if event.is_action(&"interact") or event.is_action(&"ui_cancel"):
            get_viewport().set_input_as_handled()
        return
    if event.is_action_pressed(&"ui_cancel"):
        if active_item.state == Toy.State.IN_USE:
            stop_play()
        else:
            cancel_drop()
        get_viewport().set_input_as_handled()
    elif active_item.state == Toy.State.IN_USE and event.is_action_pressed(&"interact"):
        stop_play()
        get_viewport().set_input_as_handled()
    elif (
        active_item.state == Toy.State.DROP_PREVIEW
        and event is InputEventMouseButton
        and event.pressed
    ):
        if event.button_index == MOUSE_BUTTON_RIGHT:
            cancel_drop()
            get_viewport().set_input_as_handled()
        elif event.button_index == MOUSE_BUTTON_LEFT:
            if not _over_interface(event.position):
                update_drop_position(room.get_canvas_transform().affine_inverse() * event.position)
                confirm_drop()
            get_viewport().set_input_as_handled()


func _over_interface(screen: Vector2) -> bool:
    for control in room.find_children("*", "Control", true, false):
        if (
            control.is_visible_in_tree()
            and control.mouse_filter != Control.MOUSE_FILTER_IGNORE
            and control.get_global_rect().has_point(screen)
        ):
            return true
    return false


func _clear_line(point: Vector2, toy: Area2D) -> bool:
    var query := PhysicsRayQueryParameters2D.create(actor_floor_position(), point, 1)
    query.exclude = [actor.get_rid(), toy.solid.get_rid()]
    return room.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func drop_rejection(point: Vector2, toy: Area2D) -> String:
    if actor_floor_position().distance_to(point) > Settings.DROP_DISTANCE:
        return "Too far away"
    var floor_node: Polygon2D = room.get_node("Floor")
    var half: Vector2 = toy.footprint / 2.0 + Vector2(3, 3)
    for offset in [
        Vector2(-half.x, -half.y),
        Vector2(half.x, -half.y),
        Vector2(half.x, half.y),
        Vector2(-half.x, half.y)
    ]:
        if not Geometry2D.is_point_in_polygon(
            floor_node.to_local(point + offset), floor_node.polygon
        ):
            return "Outside the floor"
    if not _clear_line(point, toy):
        return "Blocked by furniture or wall"
    var query := PhysicsShapeQueryParameters2D.new()
    query.shape = toy.body_shape.shape
    query.transform = Transform2D(0, point)
    query.margin = 3
    query.collision_mask = 1
    query.exclude = [toy.solid.get_rid()]
    if not room.get_world_2d().direct_space_state.intersect_shape(query).is_empty():
        return "Space is occupied"
    # Existing furniture often uses a narrow foot collider. Its visual base still
    # occupies floor space; exclude the art bounds as well without changing it.
    var footprint_rect := Rect2(point - half, half * 2)
    for object in room.get_node("Interactables").find_children("*", "Area2D", true, false):
        for graphic in object.find_children("*", "Sprite2D", true, false):
            if not graphic.is_visible_in_tree():
                continue
            var rect: Rect2 = graphic.get_global_transform() * graphic.get_rect()
            if footprint_rect.intersects(rect):
                return "Inside furniture"
    return ""


func _hud_visibility_changed() -> void:
    if hud.visible:
        return
    stop_play()
    if play_motion.phase != play_motion.IDLE:
        play_motion.abort_immediate()
    cancel_drop()


func _exit_tree() -> void:
    if (
        is_instance_valid(actor)
        and actor.pocket_inventory.capacity_changed.is_connected(_capacity_changed)
    ):
        actor.pocket_inventory.capacity_changed.disconnect(_capacity_changed)
        actor.clothing_equipment.capacity_change_allowed = Callable()
    if is_instance_valid(active_item):
        active_item.set_state(Toy.State.INVENTORY)
    active_item = null
    if is_instance_valid(play_motion):
        play_motion.abort_immediate()
    if is_instance_valid(ui):
        ui.close_menu()
    _end_lock()
    inventory_changed.emit()
    mode_changed.emit()
