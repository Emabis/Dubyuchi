extends Node2D
## Actual actor/texture comparison, no reconstructed artwork.
const STAGES = ["child", "teen", "adult", "middle_aged", "elder"]
const MASTER = preload("res://scripts/characters/child/child_hair.gd")
var page: Node2D
var page_index := 0
var elf_mode := false
var page_count: int = ceili(MASTER.SELECTABLE_STYLES.size() / 6.0)


func _ready() -> void:
    get_window().size = Vector2i(1800, 1600)
    get_window().content_scale_size = Vector2i(1800, 1600)
    show_page()
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-dir="):
            call_deferred("capture_all", arg.trim_prefix("--capture-dir="))


func text(value: String, at: Vector2, size: int = 19) -> void:
    var label = Label.new()
    label.text = value
    label.position = at
    label.z_index = 100
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", Color("49382c"))
    page.add_child(label)


func _unhandled_key_input(event: InputEvent) -> void:
    if not event.is_pressed() or event.is_echo():
        return
    if event.keycode == KEY_RIGHT:
        page_index = posmod(page_index + 1, page_count)
        show_page()
    if event.keycode == KEY_LEFT:
        page_index = posmod(page_index - 1, page_count)
        show_page()
    if event.keycode == KEY_E:
        elf_mode = not elf_mode
        show_page()


func show_page() -> void:
    if is_instance_valid(page):
        page.free()
    page = Node2D.new()
    add_child(page)
    text("DUBYUCHI / SHARED HAIR — FULL LIBRARY", Vector2(24, 16), 28)
    text(
        (
            "Actual Godot actors · same Child master art and IDs · page %d / %d · Left/Right: page · E: Human / Elf + horns"
            % [page_index + 1, page_count]
        ),
        Vector2(24, 56),
        18
    )
    text(
        "Older bases have no installed faces. This checks head, ear and horn fit; older face clipping remains unverified.",
        Vector2(24, 84),
        18
    )
    for col in 5:
        text(STAGES[col].replace("_", " ").capitalize(), Vector2(245 + col * 310, 120), 22)
        text("FRONT                  BACK", Vector2(235 + col * 310, 151), 14)
    for row in 6:
        var i = page_index * 6 + row
        if i >= MASTER.SELECTABLE_STYLES.size():
            continue
        var index = MASTER.SELECTABLE_STYLES[i]
        var catalog = MASTER.new()
        catalog.style_index = index
        var id = catalog.style_id()
        catalog.free()
        text(id.replace("CH_", "").replace("_", "\n"), Vector2(24, 211 + row * 230), 17)
        for col in 5:
            add_head(STAGES[col], index, id, false, Vector2(295 + col * 310, 231 + row * 230))
            add_head(STAGES[col], index, id, true, Vector2(435 + col * 310, 231 + row * 230))
    queue_redraw()


func add_head(stage: String, index: int, id: String, rear: bool, crown_at: Vector2) -> void:
    var actor = load("res://scenes/characters/foundation/" + stage + "_base.tscn").instantiate()
    page.add_child(actor)
    actor.apply_skin_tone(Color("dba866"))
    actor.set_ear_type("ELF" if elf_mode else "HUMAN")
    actor.set_crow_horn(elf_mode)
    for part in actor.parts:
        if part != "Head":
            actor.parts[part].hide()
    var hair = actor.get_node("ChildHair" if stage == "child" else "AgeHair")
    if stage == "child":
        hair.set_hair_gender("Boy" if "_BOY_" in id else "Girl")
        assert(hair.set_style(index))
    else:
        assert(hair.set_style_id(id))
    hair.set_back_view(rear)
    if actor.has_node("ChildClothing"):
        for group in actor.get_node("ChildClothing")._slot_layers.values():
            for layer in group.values():
                layer.hide()
    var head = actor.parts.Head
    var bounds = head.texture.get_image().get_used_rect()
    var crown = actor.to_local(
        head.to_global(Vector2(bounds.position) + Vector2(bounds.size.x * .5, 0))
    )
    actor.scale = Vector2(1.5, 1.5)
    actor.position = crown_at - crown * 1.5


func _draw() -> void:
    draw_rect(Rect2(0, 0, 1800, 1600), Color("e9e1ce"))
    for row in 6:
        for col in 5:
            draw_rect(
                Rect2(220 + col * 310, 181 + row * 230, 302, 222),
                Color("c7d0c1") if col == 0 else Color("d4d4c2")
            )


func capture_all(directory: String) -> void:
    DirAccess.make_dir_recursive_absolute(directory)
    for index in page_count:
        page_index = index
        show_page()
        await get_tree().create_timer(.08).timeout
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(
            directory.path_join("Hair_Catalog_%02d.png" % [index + 1])
        )
        print("CAPTURE ", index + 1)
    # Additional ear/horn stress pages, in the same actual scene.
    elf_mode = true
    for index in [0, 6, 20, 33, 40]:
        page_index = index
        show_page()
        await get_tree().create_timer(.08).timeout
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png(
            directory.path_join("Hair_Elf_Horns_%02d.png" % [index + 1])
        )
    get_tree().quit()
