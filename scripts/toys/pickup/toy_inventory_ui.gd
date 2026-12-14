extends Node
## Toy-only adapter on the approved inventory bar; owns no item data.
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")
const PANEL = preload("res://assets/ui/dubyuchi_needs/panel.png")
const BUTTON_NORMAL = preload("res://assets/ui/dubyuchi_inventory/button_normal.png")
const BUTTON_HOVER = preload("res://assets/ui/dubyuchi_inventory/button_hover.png")
const BUTTON_PRESSED = preload("res://assets/ui/dubyuchi_inventory/button_pressed.png")
var service: Node
var menu: NinePatchRect
var menu_title: Label
var status: NinePatchRect
var status_label: Label
var stop_button: Button
var play_button: Button
var drop_button: Button
var icons: Array[TextureRect] = []
var slot_buttons: Array[Button] = []
var selected := -1
var _prompt_was_visible := false
var _feedback := ""
var _feedback_seconds := 0.0


func _ready() -> void:
    var hud = get_parent()
    for index in hud.slots.get_child_count():
        var slot = hud.slots.get_child(index)
        var hit := Button.new()
        hit.name = "ToySlotButton"
        hit.focus_mode = Control.FOCUS_NONE
        hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        for style in ["normal", "hover", "pressed", "disabled", "focus"]:
            hit.add_theme_stylebox_override(style, StyleBoxEmpty.new())
        hit.pressed.connect(open_menu.bind(index))
        slot.add_child(hit)
        var icon := TextureRect.new()
        icon.name = "ToyIcon"
        icon.position = Vector2(4, 4)
        icon.size = Vector2(26, 26)
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        hit.add_child(icon)
        icons.append(icon)
        slot_buttons.append(hit)
    menu = _panel("ToyContextMenu", Vector2(140, 130))
    menu_title = _label(menu, Vector2(16, 15), Vector2(108, 25))
    play_button = _button(menu, "PLAY", Vector2(16, 43), Vector2(108, 28))
    drop_button = _button(menu, "DROP", Vector2(16, 77), Vector2(108, 28))
    play_button.pressed.connect(_play)
    drop_button.pressed.connect(_drop)
    menu.hide()
    status = _panel("ToyActivityPrompt", Vector2(332, 60))
    status_label = _label(status, Vector2(18, 10), Vector2(224, 42))
    status_label.add_theme_font_size_override("font_size", 12)
    stop_button = _button(status, "STOP", Vector2(246, 16), Vector2(66, 28))
    stop_button.pressed.connect(service.stop_play)
    status.hide()
    service.inventory_changed.connect(refresh)
    service.mode_changed.connect(_update_status)
    hud.visibility_changed.connect(
        func():
            if not hud.visible:
                close_menu()
    )
    hud.panel.item_rect_changed.connect(_update_status)
    refresh()


func _panel(node_name: String, dimensions: Vector2) -> NinePatchRect:
    var p := NinePatchRect.new()
    p.name = node_name
    p.texture = PANEL
    p.patch_margin_left = 26
    p.patch_margin_top = 26
    p.patch_margin_right = 26
    p.patch_margin_bottom = 26
    p.size = dimensions
    p.mouse_filter = Control.MOUSE_FILTER_STOP
    p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    get_parent().get_node("Root").add_child(p)
    return p


func _label(parent: Control, at: Vector2, dimensions: Vector2) -> Label:
    var label := Label.new()
    label.position = at
    label.size = dimensions
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", 13)
    label.add_theme_color_override("font_color", Color("403632"))
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    parent.add_child(label)
    return label


func _button(parent: Control, text: String, at: Vector2, dimensions: Vector2) -> Button:
    var button := Button.new()
    button.text = text
    button.position = at
    button.size = dimensions
    button.focus_mode = Control.FOCUS_NONE
    button.add_theme_font_size_override("font_size", 13)
    for color in ["font_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(color, Color("403632"))
    for entry in [["normal", BUTTON_NORMAL], ["hover", BUTTON_HOVER], ["pressed", BUTTON_PRESSED]]:
        var style := StyleBoxTexture.new()
        style.texture = entry[1]
        style.texture_margin_left = 6
        style.texture_margin_right = 6
        style.texture_margin_top = 6
        style.texture_margin_bottom = 6
        button.add_theme_stylebox_override(entry[0], style)
    parent.add_child(button)
    return button


func refresh() -> void:
    for index in service.slots.size():
        var item = service.slots[index]
        var enabled: bool = index < service.usable_slot_count()
        var slot = get_parent().slots.get_child(index)
        slot.self_modulate = Color.WHITE if enabled else Color(0.45, 0.45, 0.45, 1)
        slot_buttons[index].tooltip_text = (
            "Unavailable pocket slot"
            if not enabled
            else ("Empty pocket slot" if item == null else item.interaction_name)
        )
        icons[index].texture = null if item == null else item.sprite.texture
        icons[index].modulate = (
            Color(1, 1, 1, 0.45)
            if item != null and item.state in [Toy.State.IN_USE, Toy.State.DROP_PREVIEW]
            else Color.WHITE
        )
        slot_buttons[index].disabled = (
            not enabled or item == null or item.state != Toy.State.INVENTORY
        )
    if (
        selected >= 0
        and (
            service.slots[selected] == null or service.slots[selected].state != Toy.State.INVENTORY
        )
    ):
        close_menu()
    _update_status()


func open_menu(index: int) -> void:
    if not service._can_select(index):
        return
    close_menu()
    selected = index
    menu_title.text = service.slots[index].interaction_name
    var slot = get_parent().slots.get_child(index)
    menu.position = (
        Vector2(
            clampf(
                slot.global_position.x,
                8,
                get_viewport().get_visible_rect().size.x - menu.size.x - 8
            ),
            get_parent().panel.global_position.y - menu.size.y - 8
        )
        . round()
    )
    menu.show()
    var prompt = service.room.get_node("Interface/InteractionUI/PromptPanel")
    _prompt_was_visible = prompt.visible
    prompt.hide()


func close_menu() -> void:
    if not is_instance_valid(menu):
        return
    var was_open := menu.visible
    menu.hide()
    selected = -1
    if was_open and _prompt_was_visible and service.active_item == null:
        var detector = service.actor.get_node("InteractionDetector")
        detector.interactions_changed.emit(
            detector.get_current_target(), detector.get_current_interactions()
        )


func _play() -> void:
    var index := selected
    close_menu()
    service.start_play(index)


func _drop() -> void:
    var index := selected
    close_menu()
    service.begin_drop(index)


func show_feedback(text: String) -> void:
    _feedback = text
    _feedback_seconds = 2.5
    _update_status()


func _update_status() -> void:
    if not is_instance_valid(status):
        return
    status.position = get_parent().panel.position + Vector2(0, -68)
    status.visible = (
        service.active_item != null
        or service.play_motion.phase != service.play_motion.IDLE
        or _feedback_seconds > 0
    )
    if not status.visible:
        return
    if service.active_item == null and service.play_motion.phase == service.play_motion.IDLE:
        status_label.text = _feedback
        stop_button.hide()
        return
    if service.play_motion.phase == service.play_motion.LEAVING:
        status_label.text = "Standing up…"
        stop_button.hide()
        return
    if service.active_item == null:
        status_label.text = "Sitting down…"
        stop_button.show()
        return
    if service.active_item.state == Toy.State.IN_USE:
        var action := (
            " — sitting down"
            if service.play_motion.phase == service.play_motion.ENTERING
            else " — playing"
        )
        status_label.text = service.active_item.interaction_name + action + "\nE / Esc / ; to stop"
        stop_button.show()
    else:
        stop_button.hide()
        status_label.size.x = 296
        status_label.text = (
            "Click to drop · Esc / right-click cancels\n"
            + ("Valid floor position" if service.placement_valid else service.placement_reason)
        )
    if service.active_item.state == Toy.State.IN_USE:
        status_label.size.x = 224


func _input(event: InputEvent) -> void:
    if not menu.visible:
        return
    if event is InputEventKey and event.echo:
        return
    if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"interact"):
        close_menu()
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_RIGHT:
            close_menu()
            get_viewport().set_input_as_handled()
        elif (
            event.button_index == MOUSE_BUTTON_LEFT
            and not menu.get_global_rect().has_point(event.position)
        ):
            close_menu()


func _process(delta: float) -> void:
    if _feedback_seconds > 0:
        _feedback_seconds = maxf(0, _feedback_seconds - delta)
        if _feedback_seconds == 0:
            _update_status()
    if menu.visible and not service.available():
        close_menu()
