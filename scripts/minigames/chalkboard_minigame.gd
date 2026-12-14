extends CanvasLayer
class_name ChalkboardMinigame

signal minigame_opened(actor: Node)
signal minigame_closed(actor: Node)
const YELLOW_THEME := preload(
    "res://assets/ui/complete_ui_essential_pack/yellow/yellow_ui_theme.tres"
)
const COLOR_NAMES := ["White", "Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink"]
const COLORS := [
    Color("ffffff"),
    Color("f55252"),
    Color("ff983e"),
    Color("ffe764"),
    Color("6bdd78"),
    Color("61a8ff"),
    Color("b78bff"),
    Color("ff94d1")
]
var surface: ChalkboardSurface
var _actor: Node
var _is_open := false
var _popup: Control
var _tool_label: Label
var _tool_buttons: Array[Button] = []


func _ready() -> void:
    layer = 40
    _popup = Control.new()
    _popup.name = "Popup"
    _popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _popup.mouse_filter = Control.MOUSE_FILTER_STOP
    _popup.theme = YELLOW_THEME
    add_child(_popup)
    var backdrop := ColorRect.new()
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.color = Color(0.85, 0.73, 0.55, 0.96)
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _popup.add_child(backdrop)
    var panel := Panel.new()
    panel.position = Vector2(70, 35)
    panel.size = Vector2(1140, 655)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _popup.add_child(panel)
    _label("CHALKBOARD — FREE DRAWING", Vector2(375, 57), Vector2(720, 40), 26)
    _button("Back", "← BACK", Vector2(105, 55), Vector2(180, 48), close_minigame)
    _label(
        "Hold and drag to draw. Your drawing stays when you leave.",
        Vector2(355, 104),
        Vector2(800, 28),
        17
    )
    surface = ChalkboardSurface.new()
    surface.name = "DrawingSurface"
    surface.position = Vector2(210, 140)
    surface.scale = Vector2(0.9, 0.9)
    _popup.add_child(surface)
    _tool_label = _label("Chalk: White", Vector2(780, 155), Vector2(345, 36), 22)
    for index in range(COLORS.size()):
        var color_index := index
        var button := _button(
            "Color" + COLOR_NAMES[index],
            COLOR_NAMES[index],
            Vector2(780 + (index % 2) * 178, 205 + (index / 2) * 65),
            Vector2(163, 52),
            func(): select_color(color_index)
        )
        button.toggle_mode = true
        var swatch := ColorRect.new()
        swatch.position = Vector2(10, 16)
        swatch.size = Vector2(18, 18)
        swatch.color = COLORS[index]
        swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
        button.add_child(swatch)
        _tool_buttons.append(button)
    var eraser := _button("Eraser", "ERASER", Vector2(780, 475), Vector2(341, 50), select_eraser)
    eraser.toggle_mode = true
    _tool_buttons.append(eraser)
    _button("Undo", "UNDO", Vector2(780, 540), Vector2(163, 50), surface.undo)
    _button("Clear", "CLEAR", Vector2(958, 540), Vector2(163, 50), surface.clear_board)
    _label(
        "Eraser: rub only what you want gone.\nClear: wipe the board. Undo: one step back.",
        Vector2(775, 610),
        Vector2(380, 52),
        15
    )
    select_color(0)
    visible = false


func _label(text: String, at: Vector2, dimensions: Vector2, font_size: int) -> Label:
    var label := Label.new()
    label.text = text
    label.position = at
    label.size = dimensions
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color("352412"))
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _popup.add_child(label)
    return label


func _button(
    node_name: String, text: String, at: Vector2, dimensions: Vector2, callback: Callable
) -> Button:
    var button := Button.new()
    button.name = node_name
    button.text = text
    button.position = at
    button.size = dimensions
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.pressed.connect(callback)
    _popup.add_child(button)
    return button


func select_color(index: int) -> void:
    surface.end_stroke()
    surface.erasing = false
    surface.chalk_color = COLORS[index]
    for i in range(_tool_buttons.size()):
        _tool_buttons[i].set_pressed_no_signal(i == index)
    _tool_label.text = "Chalk: " + COLOR_NAMES[index]


func select_eraser() -> void:
    surface.end_stroke()
    surface.erasing = true
    for i in range(_tool_buttons.size()):
        _tool_buttons[i].set_pressed_no_signal(i == COLORS.size())
    _tool_label.text = "Tool: Eraser"


func is_minigame_open() -> bool:
    return _is_open


func open_for(actor: Node) -> bool:
    if _is_open or actor == null or not actor.has_method(&"begin_external_interaction"):
        return false
    _actor = actor
    _actor.call(&"begin_external_interaction")
    _is_open = true
    visible = true
    minigame_opened.emit(actor)
    return true


func close_minigame() -> void:
    if not _is_open:
        return
    surface.end_stroke()
    var closing_actor := _actor
    _actor = null
    _is_open = false
    visible = false
    if is_instance_valid(closing_actor):
        closing_actor.call(&"end_external_interaction")
    minigame_closed.emit(closing_actor)


func _input(event: InputEvent) -> void:
    if not _is_open:
        return
    if event is InputEventKey:
        if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
            close_minigame()
        # Modal keyboard isolation prevents room shortcuts and repeat interactions.
        get_viewport().set_input_as_handled()
    elif (
        event is InputEventMouseButton
        and event.button_index == MOUSE_BUTTON_LEFT
        and not event.pressed
    ):
        surface.end_stroke()


func export_drawing_state() -> Dictionary:
    return surface.export_state()


func import_drawing_state(state: Dictionary) -> bool:
    return surface.import_state(state)
