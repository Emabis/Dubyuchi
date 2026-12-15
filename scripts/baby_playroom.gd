extends Node2D

const Baby = preload("res://scripts/characters/foundation/crawling_baby.gd")
const START := Vector2(640, 428)
const INK := Color("533932")
var actor := Baby.new()
var posture: Button
var turn: Button
var carry := preload("res://scripts/baby_carry.gd").new()
var action: Button
var destination: Button
var status: Label
var appearance: PopupPanel
var records := preload("res://scripts/characters/foundation/baby_test_records.gd").new()
var choices_ui := {}
var recline: Button
var sleep_toggle: Button

func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    actor.name = "Baby"
    actor.scale = Vector2.ONE * 4
    actor.position = START
    add_child(actor)
    add_child(carry)
    carry.setup(actor)
    records.initialize(self)
    _top_button("Back to menu", 28, _back).name = "BackToMenu"
    _top_button("Appearance", 214, _appearance)
    destination = _top_button("Place: sitting", 898, _destination)
    action = _top_button("E  Pick up", 1084, carry.interact)
    _label("Baby Movement Test", Rect2(395, 6, 490, 34), 23, HORIZONTAL_ALIGNMENT_CENTER)
    status = Label.new()
    status.position = Vector2(394, 40)
    status.size = Vector2(492, 28)
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status.add_theme_color_override("font_color", INK)
    add_child(status)
    _label("WASD / arrows   Move     F   Turn", Rect2(20, 636, 310, 54), 16)
    recline = _button("Lie down", 328, _recline)
    sleep_toggle = _button("Sleep", 514, _sleep)
    posture = _button("Crawl", 700, _toggle)
    turn = _button("View back", 884, _turn)
    _button("Reset", 1068, _reset)
    _make_options()

func _top_button(caption: String, x: int, callback: Callable) -> Button:
    var button := _button(caption, x, callback)
    button.position.y = 8
    button.add_theme_font_size_override("font_size", 17)
    return button

func _destination() -> void:
    if carry.locked():
        return
    var choices := ["place", "lay", "prone"]
    carry.drop = choices[(choices.find(carry.drop) + 1) % 3]
    destination.text = {"place":"Place: sitting", "lay":"Place: on back", "prone":"Place: tummy"}[carry.drop]

func _appearance() -> void:
    if not carry.locked():
        appearance.popup_centered()

func _make_options() -> void:
    appearance = PopupPanel.new()
    add_child(appearance)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 20)
    grid.add_theme_constant_override("v_separation", 9)
    appearance.add_child(grid)
    var data: Dictionary = carry.manifest
    _choice(grid, "Carrier", "fit", data.fits)
    _choice(grid, "Carrier skin", "adultTone", data.tones)
    _choice(grid, "Carrier hair", "adultHair", data.styles)
    _choice(grid, "Carrier hair color", "adultColor", data.colors)
    _choice(grid, "Baby skin", "babyTone", data.tones)
    _choice(grid, "Baby hair", "babyHair", ["Short", "Bald"])
    _choice(grid, "Baby hair color", "babyColor", data.colors)
    _choice(grid, "Baby clothing", "outfit", [{"id":"both","label":"Diaper and onesie"}, {"id":"diaper","label":"Diaper"}, {"id":"onesie","label":"Onesie"}])
    grid.add_child(Control.new())
    var close := Button.new()
    close.text = "Done"
    close.pressed.connect(appearance.hide)
    grid.add_child(close)

func _choice(grid: GridContainer, title: String, key: String, values: Array) -> void:
    var label := Label.new()
    label.text = title
    grid.add_child(label)
    var menu := OptionButton.new()
    menu.custom_minimum_size = Vector2(240, 38)
    grid.add_child(menu)
    choices_ui[key] = menu
    for entry in values:
        var id: String = entry.id if entry is Dictionary else entry
        menu.add_item(entry.label if entry is Dictionary else id.capitalize())
        menu.set_item_metadata(menu.item_count - 1, id)
        if id == carry.options[key]:
            menu.select(menu.item_count - 1)
    menu.item_selected.connect(func(i: int):
        carry.options[key] = menu.get_item_metadata(i)
        if key == "fit":
            records.select(self)
            for label_key in ["adultTone","adultHair","adultColor"]:
                var selector: OptionButton = choices_ui[label_key]
                for idx in selector.item_count:
                    if selector.get_item_metadata(idx) == carry.options[label_key]:
                        selector.select(idx)
        records.sync(self)
        carry.textures.clear()
        carry.last = ""
        actor.set_skin(carry.options.babyTone)
        actor.set_hair(carry.options.babyHair != "Bald")
        actor.set_equipment("diaper", "" if carry.options.outfit == "onesie" else "basic_diaper")
        actor.set_equipment("one_piece", "" if carry.options.outfit == "diaper" else "basic_onesie")
        actor.apply_hair_palette(carry.manifest.palettes.hair[carry.options.babyColor])
    )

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

func _recline() -> void:
    if carry.clip != "" or carry.locked():
        return
    actor.toggle_rest()

func _sleep() -> void:
    if carry.clip == "" and not carry.locked():
        actor.toggle_sleep()

func _toggle() -> void:
    if actor.floor_rest:
        _recline()
        return
    if carry.held() or carry.lying != "":
        carry.interact()
    elif carry.clip == "":
        actor.change_posture(not actor.toward_crawl)

func _turn() -> void:
    carry.turn()

func _reset() -> void:
    carry.reset()
    queue_redraw()
    actor.position = START
    actor.set_facing("front")
    actor.change_posture(false)

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_ESCAPE: _back()
            KEY_E: carry.interact()
            KEY_L: _recline()
            KEY_B: _sleep()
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
    if appearance.visible:
        dir = Vector2.ZERO
    var shift := carry.camera_offset
    var zoom_before := carry.zoom
    carry.advance(delta, dir)
    if carry.camera_offset != shift or zoom_before != carry.zoom:
        queue_redraw()
    var asleep := actor.rest_clip == "breathe"
    recline.disabled = carry.clip != "" or carry.locked() or asleep
    recline.text = "Get up" if actor.floor_rest else "Lie down"
    sleep_toggle.disabled = actor.rest_clip not in ["supine","breathe"]
    sleep_toggle.text = "Wake up" if asleep else "Sleep"
    action.disabled = carry.locked() or asleep
    destination.disabled = carry.locked()
    posture.disabled = carry.locked()
    turn.disabled = carry.locked() or carry.lying == "supine"
    action.text = "E  Put down" if carry.held() else "E  Pick up"
    turn.text = "View front" if actor.facing == "back" else "View back"
    if carry.clip != "":
        status.text = carry.manifest.clips[carry.clip].phases[carry.index]
        posture.text = "Put down" if carry.held() else "Please wait"
        return
    if actor.floor_rest:
        status.text = actor.rest_data.clips[actor.rest_clip].label
        posture.disabled = true
        posture.text = "Resting"
        turn.disabled = not actor.rest_clip == "prone"
        return
    status.text = "Crawling" if actor.toward_crawl else "Sitting"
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
    var mat := Rect2(40, 104, 1200, 480)
    for row in range(-3, 7):
        for col in range(-2, 12):
            var tile := Rect2(40 + col * 120, 104 + row * 120, 120, 120)
            tile.position += carry.camera_offset
            if not mat.intersects(tile):
                continue
            draw_rect(tile.intersection(mat), Color("ffebca") if (row + col) % 2 else Color("ffdfb5"))
            if (row * 3 + col) % 4 == 0:
                var center := tile.get_center()
                if not mat.grow(-20).has_point(center):
                    continue
                for offset in [Vector2(-12,0),Vector2(12,0),Vector2(0,-12),Vector2(0,12)]:
                    draw_rect(Rect2(center + offset - Vector2(8,8),Vector2(16,16)),Color("fff4db"))
                draw_rect(Rect2(center - Vector2(6,6),Vector2(12,12)),Color("efb575"))
