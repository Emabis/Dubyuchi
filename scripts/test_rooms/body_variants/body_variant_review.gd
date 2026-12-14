extends Node2D
const STAGES = ["teen", "adult", "middle_aged", "elder"]
const SIZES = ["Flat", "A", "B", "C", "D", "DD", "F+"]
const SKIN = preload("res://scripts/characters/foundation/modular_age_base.gd").SKIN_TONES
var actors: Array = []
var page: Node2D
var rear := false
var color_index := -1
var _review_window: Window
var _previous_size: Vector2i
var _previous_canvas: Vector2i
var _previous_clear: Color


func _ready() -> void:
    _review_window = get_window()
    _previous_size = _review_window.size
    _previous_canvas = _review_window.content_scale_size
    _previous_clear = RenderingServer.get_default_clear_color()
    get_window().size = Vector2i(1800, 2040)
    get_window().content_scale_size = Vector2i(1800, 2040)
    show_page()
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            call_deferred("capture", arg.trim_prefix("--capture-dir="))


func label(text: String, at: Vector2, size: int = 22) -> void:
    var l = Label.new()
    l.text = text
    l.position = at
    l.z_index = 100
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", Color("49382c"))
    page.add_child(l)


func show_page() -> void:
    if is_instance_valid(page):
        page.free()
    actors.clear()
    page = Node2D.new()
    add_child(page)
    label("DUBYUCHI / BODY VARIANTS — GODOT RUNTIME", Vector2(28, 18), 32)
    label(
        "28 native-pixel body fits · same bases, rig and skin system · separate coverage layers",
        Vector2(28, 61),
        22
    )
    label(
        "B: front/back · S: skin tone · Esc: Adult test room · " + ("BACK" if rear else "FRONT"),
        Vector2(28, 94),
        20
    )
    for col in 7:
        label(SIZES[col], Vector2(232 + col * 226, 138), 28)
    for row in 4:
        label(STAGES[row].replace("_", " ").to_upper(), Vector2(26, 212 + row * 447), 20)
        for col in 7:
            var actor = (
                load("res://scenes/characters/foundation/" + STAGES[row] + "_base.tscn")
                . instantiate()
            )
            page.add_child(actor)
            actor.apply_skin_tone(Color.WHITE if color_index < 0 else SKIN[color_index])
            var hair = actor.get_node("AgeHair")
            hair.front.hide()
            hair.back.hide()
            # Bald head inspection only; existing hair artwork/controller are untouched.
            var body = actor.get_node("BodyVariants")
            body.set_body_size(SIZES[col])
            body.set_back_view(rear)
            actor.scale = Vector2(3, 3)
            actor.position = Vector2(252 + col * 226, 577 + row * 447)
            actors.append(actor)
    label(
        "Body size is stored in existing CharacterData metadata. Clothing-fit anchors follow each selected torso.",
        Vector2(28, 1983),
        20
    )
    queue_redraw()


func _draw() -> void:
    draw_rect(Rect2(0, 0, 1800, 2040), Color("e9e1ce"))
    for row in 4:
        for col in 7:
            draw_rect(Rect2(145 + col * 226, 190 + row * 447, 218, 432), Color("d4d4c2"))


func _unhandled_key_input(event: InputEvent) -> void:
    if not event.is_pressed() or event.is_echo():
        return
    if event.keycode == KEY_B:
        rear = not rear
        show_page()
    if event.keycode == KEY_S:
        color_index = (color_index + 1) % SKIN.size()
        show_page()
    if event.keycode == KEY_ESCAPE:
        get_tree().change_scene_to_file(
            "res://scenes/test_rooms/character_bases/adult_test_room.tscn"
        )


func capture(directory: String) -> void:
    DirAccess.make_dir_recursive_absolute(directory)
    for mode in 3:
        rear = mode == 1
        color_index = 2 if mode == 2 else -1
        show_page()
        await get_tree().create_timer(.15).timeout
        await RenderingServer.frame_post_draw
        var title = ["Body_Variants_Front", "Body_Variants_Back", "Body_Variants_Skin"][mode]
        get_viewport().get_texture().get_image().save_png(directory.path_join(title + ".png"))
        print("CAPTURE ", title)
    get_tree().quit()


func _exit_tree() -> void:
    if is_instance_valid(_review_window):
        _review_window.content_scale_size = _previous_canvas
        _review_window.size = _previous_size
    RenderingServer.set_default_clear_color(_previous_clear)
