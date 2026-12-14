extends Control
class_name TestRoomFurnitureControls

signal credits_requested

const YELLOW_THEME := preload(
    "res://assets/ui/complete_ui_essential_pack/yellow/yellow_ui_theme.tres"
)

@export var bed_path: NodePath
@export var storage_path: NodePath

var _bed: BedInteractable = null
var _storage: Node = null
var _dressers: Array[DresserInteractable] = []
var _selected_dresser_index: int = 0
var _bed_panel: VBoxContainer = null
var _dresser_panel: VBoxContainer = null
var _bed_selector: Button = null
var _dresser_selector: Button = null
var _bed_state_label: Label = null
var _frame_label: Label = null
var _pillow_label: Label = null
var _blanket_label: Label = null
var _clean_button: Button = null
var _messy_button: Button = null
var _dresser_style_label: Label = null
var _dresser_state_label: Label = null
var _closed_button: Button = null
var _open_button: Button = null


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _bed = get_node_or_null(bed_path) as BedInteractable
    _storage = get_node_or_null(storage_path)
    if _bed == null:
        push_error("Yellow furniture UI could not find its bed.")
    if _storage == null:
        push_error("Yellow furniture UI could not find dresser storage.")
    else:
        for child in _storage.get_children():
            var dresser := child as DresserInteractable
            if dresser == null:
                continue
            _dressers.append(dresser)
            dresser.drawer_state_changed.connect(_on_dresser_state_changed)
    _build_interface()
    if _bed != null:
        _bed.bed_state_changed.connect(_on_bed_state_changed)
        _bed.bed_variant_changed.connect(_on_bed_variant_changed)
    _refresh_all()
    _show_panel("bed")


func get_selected_panel_name() -> String:
    return "dresser" if _dresser_panel != null and _dresser_panel.visible else "bed"


func get_selected_dresser() -> DresserInteractable:
    if _dressers.is_empty():
        return null
    _selected_dresser_index = wrapi(_selected_dresser_index, 0, _dressers.size())
    return _dressers[_selected_dresser_index]


func show_bed_controls() -> void:
    _show_panel("bed")


func show_dresser_controls() -> void:
    _show_panel("dresser")


func _build_interface() -> void:
    var credits := _make_button("CREDITS", Vector2(30, 108))
    credits.name = "CreditsButton"
    credits.size = Vector2(160, 44)
    credits.pressed.connect(_on_credits_pressed)
    add_child(credits)

    var outer := PanelContainer.new()
    outer.name = "FurniturePanel"
    outer.position = Vector2(965, 442)
    outer.size = Vector2(295, 262)
    outer.theme = YELLOW_THEME
    outer.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(outer)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 14)
    margin.add_theme_constant_override("margin_top", 12)
    margin.add_theme_constant_override("margin_right", 14)
    margin.add_theme_constant_override("margin_bottom", 12)
    outer.add_child(margin)

    var main := VBoxContainer.new()
    main.name = "FurnitureControls"
    main.add_theme_constant_override("separation", 6)
    margin.add_child(main)

    var selector_row := HBoxContainer.new()
    selector_row.add_theme_constant_override("separation", 6)
    main.add_child(selector_row)
    _bed_selector = _make_button("BED")
    _bed_selector.name = "BedSelector"
    _bed_selector.toggle_mode = true
    _bed_selector.custom_minimum_size = Vector2(127, 36)
    _bed_selector.pressed.connect(show_bed_controls)
    selector_row.add_child(_bed_selector)
    _dresser_selector = _make_button("DRESSER")
    _dresser_selector.name = "DresserSelector"
    _dresser_selector.toggle_mode = true
    _dresser_selector.custom_minimum_size = Vector2(127, 36)
    _dresser_selector.pressed.connect(show_dresser_controls)
    selector_row.add_child(_dresser_selector)

    _bed_panel = VBoxContainer.new()
    _bed_panel.name = "BedControls"
    _bed_panel.add_theme_constant_override("separation", 4)
    main.add_child(_bed_panel)
    _build_bed_controls()

    _dresser_panel = VBoxContainer.new()
    _dresser_panel.name = "DresserControls"
    _dresser_panel.add_theme_constant_override("separation", 4)
    main.add_child(_dresser_panel)
    _build_dresser_controls()


func _build_bed_controls() -> void:
    var heading := _make_label("BED", 18, HORIZONTAL_ALIGNMENT_CENTER)
    _bed_panel.add_child(heading)
    _bed_state_label = _make_label("State", 14, HORIZONTAL_ALIGNMENT_CENTER)
    _bed_panel.add_child(_bed_state_label)
    var state_row := HBoxContainer.new()
    state_row.add_theme_constant_override("separation", 5)
    _bed_panel.add_child(state_row)
    _clean_button = _make_button("CLEAN")
    _clean_button.name = "CleanButton"
    _clean_button.toggle_mode = true
    _clean_button.custom_minimum_size = Vector2(126, 32)
    _clean_button.pressed.connect(_set_bed_clean)
    state_row.add_child(_clean_button)
    _messy_button = _make_button("MESSY")
    _messy_button.name = "MessyButton"
    _messy_button.toggle_mode = true
    _messy_button.custom_minimum_size = Vector2(126, 32)
    _messy_button.pressed.connect(_set_bed_messy)
    state_row.add_child(_messy_button)
    _frame_label = _add_cycle_row(_bed_panel, "Frame", _previous_frame, _next_frame)
    _pillow_label = _add_cycle_row(_bed_panel, "Pillow", _previous_pillow, _next_pillow)
    _blanket_label = _add_cycle_row(_bed_panel, "Blanket", _previous_blanket, _next_blanket)


func _build_dresser_controls() -> void:
    var heading := _make_label("DRESSER", 18, HORIZONTAL_ALIGNMENT_CENTER)
    _dresser_panel.add_child(heading)
    _dresser_style_label = _add_cycle_row(_dresser_panel, "Style", _previous_dresser, _next_dresser)
    _dresser_state_label = _make_label("Drawers", 14, HORIZONTAL_ALIGNMENT_CENTER)
    _dresser_panel.add_child(_dresser_state_label)
    var state_row := HBoxContainer.new()
    state_row.add_theme_constant_override("separation", 5)
    _dresser_panel.add_child(state_row)
    _closed_button = _make_button("CLOSED")
    _closed_button.name = "ClosedButton"
    _closed_button.toggle_mode = true
    _closed_button.custom_minimum_size = Vector2(126, 34)
    _closed_button.pressed.connect(_set_dresser_closed)
    state_row.add_child(_closed_button)
    _open_button = _make_button("OPEN")
    _open_button.name = "OpenButton"
    _open_button.toggle_mode = true
    _open_button.custom_minimum_size = Vector2(126, 34)
    _open_button.pressed.connect(_set_dresser_open)
    state_row.add_child(_open_button)
    var color_note := _make_label(
        "Color variants: included with each style", 12, HORIZONTAL_ALIGNMENT_CENTER
    )
    color_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _dresser_panel.add_child(color_note)


func _add_cycle_row(
    parent: VBoxContainer, prefix: String, previous_callback: Callable, next_callback: Callable
) -> Label:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    parent.add_child(row)
    var previous := _make_button("PREV")
    previous.name = prefix + "Previous"
    previous.custom_minimum_size = Vector2(42, 32)
    previous.pressed.connect(previous_callback)
    row.add_child(previous)
    var label := _make_label(prefix, 14, HORIZONTAL_ALIGNMENT_CENTER)
    label.name = prefix + "Value"
    label.custom_minimum_size = Vector2(166, 32)
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(label)
    var next := _make_button("NEXT")
    next.name = prefix + "Next"
    next.custom_minimum_size = Vector2(42, 32)
    next.pressed.connect(next_callback)
    row.add_child(next)
    return label


func _make_button(text_value: String, position_value: Vector2 = Vector2.ZERO) -> Button:
    var button := Button.new()
    button.text = text_value
    button.position = position_value
    button.theme = YELLOW_THEME
    button.focus_mode = Control.FOCUS_ALL
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    return button


func _make_label(text_value: String, font_size: int, alignment: HorizontalAlignment) -> Label:
    var label := Label.new()
    label.text = text_value
    label.horizontal_alignment = alignment
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(0.15, 0.09, 0.035, 1.0))
    return label


func _show_panel(panel_name: String) -> void:
    var show_bed := panel_name == "bed"
    _bed_panel.visible = show_bed
    _dresser_panel.visible = not show_bed
    _bed_selector.set_pressed_no_signal(show_bed)
    _dresser_selector.set_pressed_no_signal(not show_bed)


func _set_bed_clean() -> void:
    if _bed != null:
        _bed.set_bed_state(BedInteractable.STATE_CLEAN)
    _refresh_bed()


func _set_bed_messy() -> void:
    if _bed != null:
        _bed.set_bed_state(BedInteractable.STATE_MESSY)
    _refresh_bed()


func _previous_frame() -> void:
    if _bed != null:
        _bed.cycle_frame_variant(-1)
    _refresh_bed()


func _next_frame() -> void:
    if _bed != null:
        _bed.cycle_frame_variant(1)
    _refresh_bed()


func _previous_pillow() -> void:
    if _bed != null:
        _bed.cycle_pillow_variant(-1)
    _refresh_bed()


func _next_pillow() -> void:
    if _bed != null:
        _bed.cycle_pillow_variant(1)
    _refresh_bed()


func _previous_blanket() -> void:
    if _bed != null:
        _bed.cycle_blanket_variant(-1)
    _refresh_bed()


func _next_blanket() -> void:
    if _bed != null:
        _bed.cycle_blanket_variant(1)
    _refresh_bed()


func _previous_dresser() -> void:
    if _dressers.is_empty():
        return
    _selected_dresser_index = wrapi(_selected_dresser_index - 1, 0, _dressers.size())
    _refresh_dresser()


func _next_dresser() -> void:
    if _dressers.is_empty():
        return
    _selected_dresser_index = wrapi(_selected_dresser_index + 1, 0, _dressers.size())
    _refresh_dresser()


func _set_dresser_closed() -> void:
    var dresser := get_selected_dresser()
    if dresser != null:
        dresser.set_drawer_state(DresserInteractable.STATE_CLOSED)
    _refresh_dresser()


func _set_dresser_open() -> void:
    var dresser := get_selected_dresser()
    if dresser != null:
        dresser.set_drawer_state(DresserInteractable.STATE_OPEN)
    _refresh_dresser()


func _on_credits_pressed() -> void:
    credits_requested.emit()


func _refresh_all() -> void:
    _refresh_bed()
    _refresh_dresser()


func _refresh_bed() -> void:
    if _bed == null or _bed_state_label == null:
        return
    var state := _bed.get_bed_state()
    var variants := _bed.get_variant_configuration()
    _bed_state_label.text = "State: %s" % state.capitalize()
    _frame_label.text = "Frame: %s" % String(variants.get("frame_variant", "?")).capitalize()
    _pillow_label.text = "Pillow: %s" % String(variants.get("pillow_variant", "?")).capitalize()
    _blanket_label.text = "Blanket: %s" % String(variants.get("blanket_variant", "?")).capitalize()
    _clean_button.set_pressed_no_signal(state == BedInteractable.STATE_CLEAN)
    _messy_button.set_pressed_no_signal(state == BedInteractable.STATE_MESSY)


func _refresh_dresser() -> void:
    if _dresser_style_label == null:
        return
    var dresser := get_selected_dresser()
    if dresser == null:
        _dresser_style_label.text = "Style: none"
        return
    _dresser_style_label.text = (
        "Style: %s (%d/%d)"
        % [
            dresser.interaction_name,
            _selected_dresser_index + 1,
            _dressers.size(),
        ]
    )
    var state := dresser.get_drawer_state()
    _dresser_state_label.text = "Drawers: %s" % state.capitalize()
    _closed_button.set_pressed_no_signal(state == DresserInteractable.STATE_CLOSED)
    _open_button.set_pressed_no_signal(state == DresserInteractable.STATE_OPEN)


func _on_bed_state_changed(
    _bed_node: BedInteractable, _old_state: String, _new_state: String
) -> void:
    _refresh_bed()


func _on_bed_variant_changed(
    _bed_node: BedInteractable, _frame_name: String, _pillow_name: String, _blanket_name: String
) -> void:
    _refresh_bed()


func _on_dresser_state_changed(
    dresser: DresserInteractable, _old_state: String, _new_state: String
) -> void:
    if dresser == get_selected_dresser():
        _refresh_dresser()
