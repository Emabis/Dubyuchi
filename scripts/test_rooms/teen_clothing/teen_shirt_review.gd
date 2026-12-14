extends Node2D
## Actual reusable Teen scenes, not composited concept artwork.
const Scene = preload("res://scenes/characters/foundation/teen_base.tscn")
const Art = preload("res://scripts/characters/teen/teen_shirt_art.gd")
var actors: Array = []
var back := false
var skin_index := 2
var title: Label
var _review_window: Window
var _previous_size: Vector2i
var _previous_canvas: Vector2i
var _previous_clear: Color


func _ready() -> void:
    _review_window = get_window()
    _previous_size = _review_window.size
    _previous_canvas = _review_window.content_scale_size
    _previous_clear = RenderingServer.get_default_clear_color()
    get_window().size = Vector2i(1536, 2100)
    get_window().content_scale_size = Vector2i(1536, 2100)
    RenderingServer.set_default_clear_color(Color("e8dec9"))
    title = label(
        "TEEN GIRL · SIX SHIRTS · FIVE EXISTING FITS · FRONT",
        Vector2(25, 10),
        Vector2(1490, 40),
        25
    )
    var row = 0
    for fit in Art.FITS:
        label(
            fit + " · existing " + Art.FITS[fit] + " body",
            Vector2(25, 60 + row * 394),
            Vector2(1490, 32),
            22
        )
        for i in Art.IDS.size():
            var actor = Scene.instantiate()
            add_child(actor)
            actor.position = Vector2(128 + 256 * i, 424 + row * 394)
            actor.scale = Vector2(3, 3)
            actor.apply_skin_tone(actor.SKIN_TONES[skin_index])
            actor.get_node("BodyVariants").set_body_size(Art.FITS[fit])
            actor.get_node("TeenClothing").equip_item(Art.IDS[i])
            actors.append(actor)
            label("T-Shirt %02d" % (i + 1), Vector2(256 * i, 430 + row * 394), Vector2(256, 28), 18)
        row += 1
    label(
        "B: front/back   S: skin colors   Esc: Teen room · Body, pose and hair unchanged",
        Vector2(25, 2052),
        Vector2(1490, 35),
        19
    )
    var capture_dir = ""
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            capture_dir = arg.trim_prefix("--capture-dir=")
    if not capture_dir.is_empty():
        capture(capture_dir)


func label(text: String, at: Vector2, dimensions: Vector2, font_size: int) -> Label:
    var node = Label.new()
    node.text = text
    node.position = at
    node.size = dimensions
    node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    node.add_theme_font_size_override("font_size", font_size)
    node.add_theme_color_override("font_color", Color("49382c"))
    add_child(node)
    return node


func set_back(value: bool) -> void:
    back = value
    for actor in actors:
        actor.get_node("AgeHair").set_back_view(back)
    title.text = "TEEN GIRL · SIX SHIRTS · FIVE EXISTING FITS · " + ("BACK" if back else "FRONT")


func _unhandled_key_input(event: InputEvent) -> void:
    if not event.is_pressed() or event.is_echo():
        return
    if event.keycode == KEY_B:
        set_back(not back)
    elif event.keycode == KEY_S:
        skin_index = (skin_index + 1) % actor.SKIN_TONES.size() if actor != null else skin_index
        for actor in actors:
            actor.apply_skin_tone(actor.SKIN_TONES[skin_index])
    elif event.keycode == KEY_ESCAPE:
        get_tree().change_scene_to_file(
            "res://scenes/test_rooms/character_bases/teen_test_room.tscn"
        )


func capture(directory: String) -> void:
    for view in ["Front", "Back"]:
        set_back(view == "Back")
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(
            directory + "/Teen_Shirts_All_Fits_" + view + ".png"
        )
    # One medium row at exactly the same zoom, captured from a separate runtime viewport.
    var sub = SubViewport.new()
    sub.size = Vector2i(1536, 440)
    sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(sub)
    for i in Art.IDS.size():
        var actor = Scene.instantiate()
        sub.add_child(actor)
        actor.position = Vector2(128 + 256 * i, 370)
        actor.scale = Vector2(3, 3)
        actor.apply_skin_tone(actor.SKIN_TONES[2])
        actor.get_node("BodyVariants").set_body_size("C")
        actor.get_node("TeenClothing").equip_item(Art.IDS[i])
        var text = Label.new()
        text.text = "T-Shirt %02d" % (i + 1)
        text.position = Vector2(256 * i, 389)
        text.size = Vector2(256, 30)
        text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        text.add_theme_color_override("font_color", Color("49382c"))
        sub.add_child(text)
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    sub.get_texture().get_image().save_png(directory + "/Teen_Shirts_Medium_Runtime.png")
    get_tree().quit()


func _exit_tree() -> void:
    if is_instance_valid(_review_window):
        _review_window.content_scale_size = _previous_canvas
        _review_window.size = _previous_size
    RenderingServer.set_default_clear_color(_previous_clear)
