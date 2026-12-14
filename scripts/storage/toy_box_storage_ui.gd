extends CanvasLayer
## View/session over existing ToyInventory and one StorageContainer.
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")
const PANEL = preload("res://assets/ui/dubyuchi_needs/panel.png")
const SLOT = preload("res://assets/ui/dubyuchi_inventory/slot_empty.png")
const NORMAL = preload("res://assets/ui/dubyuchi_inventory/button_normal.png")
const HOVER = preload("res://assets/ui/dubyuchi_inventory/button_hover.png")
const PRESSED = preload("res://assets/ui/dubyuchi_inventory/button_pressed.png")
@export var approach_speed := 100.0
var actor: CharacterBody2D
var box: Node2D
var inventory: Node
var container: RefCounted
var phase := "closed"
var owns_lock := false
var target := Vector2.ZERO
var elapsed := 0.0
var hidden_controls: Dictionary = {}
var inventory_buttons: Array[Button] = []
var box_buttons: Array[Button] = []
var inventory_icons: Array[TextureRect] = []
var box_icons: Array[TextureRect] = []
var selected_item: Node
var selected_box_slot := -1
var panel: NinePatchRect
var menu: NinePatchRect
var message: Label
var box_title: Label
var action: Button
var close_button: Button


func _ready() -> void:
    layer = 31
    process_priority = 50
    var root := Control.new()
    root.name = "Root"
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    add_child(root)
    panel = _panel(root, "ToyBoxStorage", Vector2(480, 324))
    panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    panel.offset_left = -496
    panel.offset_right = -16
    panel.offset_top = 176
    panel.offset_bottom = 500
    _label(panel, "TOY BOX STORAGE", Vector2(22, 18), Vector2(350, 26), 17)
    close_button = _button(panel, "X", Vector2(420, 16), Vector2(36, 30))
    close_button.pressed.connect(close)
    _label(panel, "PLAYER INVENTORY", Vector2(22, 58), Vector2(174, 24), 12)
    box_title = _label(panel, "TOY BOX", Vector2(220, 58), Vector2(238, 24), 12)
    message = _label(
        panel, "Choose a toy to store or take.", Vector2(22, 284), Vector2(436, 22), 12
    )
    menu = _panel(panel, "StorageAction", Vector2(192, 112))
    menu.position = Vector2(144, 100)
    menu.z_index = 10
    action = _button(menu, "STORE", Vector2(18, 20), Vector2(156, 32))
    action.pressed.connect(_transfer_selected)
    var cancel := _button(menu, "CANCEL", Vector2(18, 62), Vector2(156, 30))
    cancel.pressed.connect(func(): menu.hide())
    menu.hide()
    panel.hide()


func open_for(player: Node, source: Node2D, service: Node, data: RefCounted) -> bool:
    if phase != "closed" or not player is CharacterBody2D or not is_instance_valid(service):
        return false
    if service.actor != player or not service.available() or not source.can_interact(player):
        return false
    actor = player
    box = source
    inventory = service
    container = data
    # Use the existing foot collider and box floor footprint to stand just in front.
    var feet: CollisionShape2D = actor.body_collision
    var solid: CollisionShape2D = box.get_node("SolidBody/CollisionShape2D")
    var half: Vector2 = solid.shape.size * solid.global_scale.abs() / 2.0
    var foot_half: Vector2 = feet.shape.size * feet.global_scale.abs() / 2.0
    var floor_point := Vector2(
        clampf(
            feet.global_position.x,
            solid.global_position.x - half.x,
            solid.global_position.x + half.x
        ),
        solid.global_position.y + half.y + foot_half.y + 6
    )
    target = floor_point - (feet.global_position - actor.global_position)
    if actor.test_move(actor.global_transform, target - actor.global_position):
        return false
    actor.begin_external_interaction()
    owns_lock = true
    phase = "approaching"
    elapsed = 0.0
    actor.tree_exiting.connect(_actor_exiting, CONNECT_ONE_SHOT)
    inventory.tree_exiting.connect(_inventory_exiting, CONNECT_ONE_SHOT)
    inventory.ui.close_menu()
    for path in ["Interface/DebugPanel", "Interface/FurnitureControls", "Interface/InteractionUI"]:
        var control := actor.get_parent().get_node_or_null(path) as CanvasItem
        if control != null:
            hidden_controls[control] = control.visible
            control.hide()
    if not inventory.inventory_changed.is_connected(refresh):
        inventory.inventory_changed.connect(refresh)
    if not container.contents_changed.is_connected(refresh):
        container.contents_changed.connect(refresh)
    _build_slots()
    refresh()
    return true


func _build_slots() -> void:
    for button in inventory_buttons + box_buttons:
        button.get_parent().remove_child(button)
        button.queue_free()
    inventory_buttons.clear()
    box_buttons.clear()
    inventory_icons.clear()
    box_icons.clear()
    for i in inventory.slots.size():
        var button := _slot(
            "InventorySlot%d" % (i + 1), Vector2(22 + (i % 3) * 60, 90 + (i / 3) * 60)
        )
        button.pressed.connect(select_inventory.bind(i))
        inventory_buttons.append(button)
        inventory_icons.append(_icon(button))
    for i in container.capacity:
        var button := _slot(
            "StorageSlot%d" % (i + 1), Vector2(220 + (i % 4) * 60, 90 + (i / 4) * 60)
        )
        button.pressed.connect(select_stored.bind(i))
        box_buttons.append(button)
        box_icons.append(_icon(button))
    # GUI picking follows sibling order, so the action menu must follow the slots.
    menu.move_to_front()


func _physics_process(delta: float) -> void:
    if phase != "approaching":
        return
    if (
        not is_instance_valid(actor)
        or not is_instance_valid(box)
        or not is_instance_valid(inventory)
    ):
        close()
        return
    elapsed += delta
    if elapsed > 3.0:
        close()
        return
    var remaining := target - actor.global_position
    if remaining.length() <= 0.5:
        actor.velocity = Vector2.ZERO
        phase = "open"
        box.set_open(true)
        panel.show()
        refresh()
        return
    if actor.move_and_collide(remaining.limit_length(approach_speed * delta)) != null:
        close()
        return
    var body: AnimatedSprite2D = actor.toddler_body_animation
    if body.sprite_frames.has_animation(&"walk"):
        body.animation = &"walk"
        body.frame = int(elapsed * 8.0) % body.sprite_frames.get_frame_count(&"walk")
        body.pause()


func refresh() -> void:
    if not is_instance_valid(inventory) or container == null:
        return
    for i in inventory_buttons.size():
        var item = inventory.slots[i]
        var enabled: bool = i < inventory.usable_slot_count()
        inventory_buttons[i].self_modulate = Color.WHITE if enabled else Color(0.45, 0.45, 0.45, 1)
        inventory_buttons[i].disabled = (
            not enabled or not is_instance_valid(item) or item.state != Toy.State.INVENTORY
        )
        inventory_icons[i].texture = item.sprite.texture if is_instance_valid(item) else null
        inventory_buttons[i].tooltip_text = (
            item.interaction_name if is_instance_valid(item) else "Empty"
        )
    for i in box_buttons.size():
        var item = container.slots[i]
        box_buttons[i].disabled = not is_instance_valid(item)
        box_icons[i].texture = item.sprite.texture if is_instance_valid(item) else null
        box_buttons[i].tooltip_text = item.interaction_name if is_instance_valid(item) else "Empty"
    box_title.text = "TOY BOX  %d / %d" % [container.count(), container.capacity]


func select_inventory(index: int) -> void:
    if phase != "open" or index < 0 or index >= inventory.slots.size():
        return
    var item = inventory.slots[index]
    if not is_instance_valid(item) or item.state != Toy.State.INVENTORY:
        return
    selected_item = item
    selected_box_slot = -1
    action.text = "STORE"
    menu.show()


func select_stored(index: int) -> void:
    if phase != "open" or index < 0 or index >= container.slots.size():
        return
    if not is_instance_valid(container.slots[index]):
        return
    selected_item = container.slots[index]
    selected_box_slot = index
    action.text = "TAKE"
    menu.show()


func _transfer_selected() -> void:
    if phase != "open" or not owns_lock or not is_instance_valid(inventory) or get_tree().paused:
        return
    var ok := false
    if selected_box_slot < 0:
        ok = container.store(selected_item, inventory)
    else:
        # A stale menu may never take a different item after the slot changes.
        if container.slots[selected_box_slot] != selected_item:
            menu.hide()
            message.text = "ITEM UNAVAILABLE"
            return
        ok = container.take(selected_box_slot, inventory)
    message.text = (
        ("Toy stored." if selected_box_slot < 0 else "Toy returned to inventory.")
        if ok
        else container.last_error
    )
    menu.hide()
    refresh()


func close() -> void:
    if phase == "closed":
        return
    phase = "closed"
    panel.hide()
    menu.hide()
    selected_item = null
    selected_box_slot = -1
    if is_instance_valid(box):
        box.set_open(false)
    if is_instance_valid(actor):
        actor.velocity = Vector2.ZERO
        if owns_lock:
            actor.end_external_interaction()
        if actor.tree_exiting.is_connected(_actor_exiting):
            actor.tree_exiting.disconnect(_actor_exiting)
    if is_instance_valid(inventory):
        if inventory.inventory_changed.is_connected(refresh):
            inventory.inventory_changed.disconnect(refresh)
        if inventory.tree_exiting.is_connected(_inventory_exiting):
            inventory.tree_exiting.disconnect(_inventory_exiting)
    if container != null and container.contents_changed.is_connected(refresh):
        container.contents_changed.disconnect(refresh)
    owns_lock = false
    for control in hidden_controls:
        if is_instance_valid(control):
            control.visible = hidden_controls[control]
    hidden_controls.clear()


func _actor_exiting() -> void:
    close()


func _inventory_exiting() -> void:
    close()


func _exit_tree() -> void:
    close()


func _input(event: InputEvent) -> void:
    if phase == "closed":
        return
    if event is InputEventKey:
        if event.is_action_pressed(&"ui_cancel") and not event.echo:
            close()
        elif event.pressed and not event.echo and event.is_action_pressed(&"interact"):
            if menu.visible:
                menu.hide()
            else:
                close()
        get_viewport().set_input_as_handled()
    elif (
        event is InputEventMouseButton
        and (not panel.visible or not panel.get_global_rect().has_point(event.position))
    ):
        get_viewport().set_input_as_handled()


func _panel(parent: Node, node_name: String, dimensions: Vector2) -> NinePatchRect:
    var p := NinePatchRect.new()
    p.name = node_name
    p.texture = PANEL
    p.size = dimensions
    p.patch_margin_left = 26
    p.patch_margin_right = 26
    p.patch_margin_top = 26
    p.patch_margin_bottom = 26
    p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    parent.add_child(p)
    return p


func _style(texture: Texture2D) -> StyleBoxTexture:
    var s := StyleBoxTexture.new()
    s.texture = texture
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        s.set_texture_margin(side, 6)
    return s


func _button(parent: Node, caption: String, at: Vector2, dimensions: Vector2) -> Button:
    var b := Button.new()
    b.text = caption
    b.position = at
    b.focus_mode = Control.FOCUS_NONE
    b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    b.add_theme_font_size_override("font_size", 13)
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        b.add_theme_stylebox_override(
            state,
            _style(HOVER if state == "hover" else (PRESSED if state == "pressed" else NORMAL))
        )
    for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
        b.add_theme_color_override(state, Color("403632"))
    parent.add_child(b)
    b.size = dimensions
    return b


func _slot(node_name: String, at: Vector2) -> Button:
    var b := _button(panel, "", at, Vector2(52, 52))
    b.name = node_name
    b.add_theme_stylebox_override("normal", _style(SLOT))
    b.add_theme_stylebox_override("disabled", _style(SLOT))
    return b


func _icon(parent: Control) -> TextureRect:
    var icon := TextureRect.new()
    icon.position = Vector2(6, 6)
    icon.size = Vector2(40, 40)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    parent.add_child(icon)
    return icon


func _label(
    parent: Node, caption: String, at: Vector2, dimensions: Vector2, font_size: int
) -> Label:
    var label := Label.new()
    label.text = caption
    label.position = at
    label.add_theme_color_override("font_color", Color("403632"))
    label.add_theme_font_size_override("font_size", font_size)
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(label)
    label.size = dimensions
    return label
