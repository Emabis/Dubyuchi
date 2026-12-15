extends Node2D

const Baby = preload("res://scripts/characters/foundation/crawling_baby.gd")
const START := Vector2(640, 428)
const INK := Color("533932")
var actor := Baby.new()
var posture: Button
var turn: Button

func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    actor.name = "Baby"
    actor.scale = Vector2.ONE * 4
    actor.position = START
    add_child(actor)
    var back := _button("Back to menu", 40, _back)
    back.position.y = 8
    back.name = "BackToMenu"
    _label("Baby Movement Test", Rect2(1000, 16, 242, 44), 22, HORIZONTAL_ALIGNMENT_RIGHT)
    _label("Move   WASD / Arrows       Sit or crawl   Space       Turn   F", Rect2(40, 636, 638, 54), 20)
    posture = _button("Crawl", 700, _toggle)
    turn = _button("View back", 884, _turn)
    _button("Reset", 1068, _reset)

func _label(caption: String, box: Rect2, size_px: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var label := Label.new()
    label.text = caption
    label.position = box.position
    label.size = box.size
    label.horizontal_alignment = align
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", size_px)
    label.add_theme_color_override("font_color", INK)
    add_child(label)

func _button(caption: String, x: int, action: Callable) -> Button:
    var button := Button.new()
    button.position = Vector2(x, 636)
    button.size = Vector2(168, 54)
    button.text = caption
    button.focus_mode = Control.FOCUS_NONE
    button.add_theme_font_size_override("font_size", 20)
    for state in ["normal", "hover", "pressed"]:
        var panel := StyleBoxFlat.new()
        panel.bg_color = Color({"normal":"8fd6c0", "hover":"b7e9d2", "pressed":"77bdaa"}[state])
        panel.set_border_width_all(3)
        panel.border_color = INK
        panel.set_corner_radius_all(10)
        panel.shadow_color = INK
        panel.shadow_offset = Vector2(0, 3)
        panel.shadow_size = 1
        button.add_theme_stylebox_override(state, panel)
    for key in ["font_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(key, INK)
    button.pressed.connect(action)
    add_child(button)
    return button

func _back() -> void:
    get_tree().change_scene_to_file("res://scenes/new_life.tscn")

func _toggle() -> void:
    actor.change_posture(not actor.toward_crawl)

func _turn() -> void:
    actor.set_facing("back" if actor.facing == "front" else "front")

func _reset() -> void:
    actor.position = START
    actor.set_facing("front")
    actor.change_posture(false)

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_ESCAPE: _back()
            KEY_SPACE: _toggle()
            KEY_F: _turn()
            KEY_R: _reset()

func _physics_process(delta: float) -> void:
    var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
    var keys := Vector2(
        int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
        int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
    if not keys.is_zero_approx():
        dir = keys.normalized()
    var pos := actor.position
    if (pos.x <= 124 and dir.x < 0) or (pos.x >= 1156 and dir.x > 0):
        dir.x = 0
    if (pos.y <= 312 and dir.y < 0) or (pos.y >= 564 and dir.y > 0):
        dir.y = 0
    actor.advance_motion(delta, dir)
    actor.position = actor.position.clamp(Vector2(124, 312), Vector2(1156, 564))
    posture.text = "Sit" if actor.toward_crawl else "Crawl"
    turn.text = "View front" if actor.facing == "back" else "View back"

# Original pixel-grid play mat. No texture or furniture dependencies.
func _draw() -> void:
    draw_rect(Rect2(0, 0, 1280, 720), Color("fff1d7"))
    draw_rect(Rect2(0, 76, 1280, 536), INK)
    draw_rect(Rect2(0, 80, 1280, 528), Color("9bd6c9"))
    for x in range(0, 1280, 32):
        for y in [88, 596]:
            draw_rect(Rect2(x, y, 16, 4), Color("fff1d7"))
    for row in 4:
        for col in 10:
            var tile := Rect2(40 + col * 120, 104 + row * 120, 120, 120)
            draw_rect(tile, Color("ffebca") if (row + col) % 2 else Color("ffdfb5"))
            if (row * 3 + col) % 4 == 0:
                var center := tile.get_center()
                for offset in [Vector2(-12,0),Vector2(12,0),Vector2(0,-12),Vector2(0,12)]:
                    draw_rect(Rect2(center + offset - Vector2(8,8),Vector2(16,16)),Color("fff4db"))
                draw_rect(Rect2(center - Vector2(6,6),Vector2(12,12)),Color("efb575"))
