extends Control
class_name CreditsRoom

const SCENE_PATH := "res://scenes/credits_room.tscn"
const FALLBACK_RETURN_SCENE := "res://scenes/universal_interaction_test_room.tscn"
const CREDITS_DATA_PATH := "res://data/credits_catalog.json"
const YELLOW_THEME := preload(
    "res://assets/ui/complete_ui_essential_pack/yellow/yellow_ui_theme.tres"
)

static var _previous_scene: Node = null

var _status_label: Label = null


static func open_from(previous_scene: Node) -> bool:
    if previous_scene == null or not is_instance_valid(previous_scene):
        push_error("Credits room cannot open without a valid previous scene.")
        return false
    var tree := previous_scene.get_tree()
    if tree == null:
        push_error("Credits room could not access the current SceneTree.")
        return false
    var packed := load(SCENE_PATH) as PackedScene
    if packed == null:
        push_error("Credits room scene failed to load: %s" % SCENE_PATH)
        return false
    var credits := packed.instantiate()
    _previous_scene = previous_scene
    previous_scene.process_mode = Node.PROCESS_MODE_DISABLED
    if previous_scene.get_parent() != null:
        previous_scene.get_parent().remove_child(previous_scene)
    tree.root.add_child(credits)
    tree.current_scene = credits
    return true


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _build_interface()


func _build_interface() -> void:
    var background := ColorRect.new()
    background.name = "Background"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.color = Color(0.16, 0.10, 0.055, 1.0)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)

    var title := Label.new()
    title.name = "Title"
    title.position = Vector2(300, 22)
    title.size = Vector2(680, 52)
    title.text = "DUBYUCHI — CREDITS & LICENSES"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 30)
    title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58, 1.0))
    add_child(title)

    var back := _make_button("BACK")
    back.name = "BackButton"
    back.position = Vector2(36, 28)
    back.size = Vector2(160, 46)
    back.pressed.connect(_return_to_previous_scene)
    add_child(back)

    _status_label = Label.new()
    _status_label.name = "BrowserStatus"
    _status_label.position = Vector2(220, 676)
    _status_label.size = Vector2(840, 30)
    _status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _status_label.add_theme_font_size_override("font_size", 14)
    _status_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58, 1.0))
    add_child(_status_label)

    var outer_panel := PanelContainer.new()
    outer_panel.name = "CreditsPanel"
    outer_panel.position = Vector2(70, 88)
    outer_panel.size = Vector2(1140, 576)
    outer_panel.theme = YELLOW_THEME
    add_child(outer_panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 18)
    margin.add_theme_constant_override("margin_top", 16)
    margin.add_theme_constant_override("margin_right", 18)
    margin.add_theme_constant_override("margin_bottom", 16)
    outer_panel.add_child(margin)

    var scroll := ScrollContainer.new()
    scroll.name = "CreditsScroll"
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    margin.add_child(scroll)

    var list := VBoxContainer.new()
    list.name = "CreditCategories"
    list.custom_minimum_size = Vector2(1060, 0)
    list.add_theme_constant_override("separation", 10)
    scroll.add_child(list)
    _populate_credits(list)


func _populate_credits(list: VBoxContainer) -> void:
    var file := FileAccess.open(CREDITS_DATA_PATH, FileAccess.READ)
    if file == null:
        push_error("Credits data failed to open: %s" % CREDITS_DATA_PATH)
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not (parsed is Dictionary):
        push_error("Credits data is not a valid JSON object.")
        return
    var catalog := parsed as Dictionary
    var entries: Array = catalog.get("entries", []) as Array
    var category_order: Array = catalog.get("category_order", []) as Array
    var subcategory_map := catalog.get("subcategory_order", {}) as Dictionary
    for category_value in category_order:
        var category := String(category_value)
        list.add_child(_make_heading(category, 23, Color(0.20, 0.12, 0.045, 1.0)))
        var subcategories: Array = subcategory_map.get(category, []) as Array
        for subcategory_value in subcategories:
            var subcategory := String(subcategory_value)
            var matching := _matching_entries(entries, category, subcategory)
            if matching.is_empty() and category != "DUBYUCHI":
                continue
            list.add_child(_make_heading(subcategory, 18, Color(0.25, 0.15, 0.06, 1.0)))
            if matching.is_empty():
                var future := _make_body_label("Additional credits can be added here.")
                future.modulate = Color(1, 1, 1, 0.66)
                list.add_child(future)
            else:
                for entry_value in matching:
                    list.add_child(_build_credit_entry(entry_value as Dictionary))


func _matching_entries(entries: Array, category: String, subcategory: String) -> Array:
    var matching: Array = []
    for entry_value in entries:
        if not (entry_value is Dictionary):
            continue
        var entry := entry_value as Dictionary
        if (
            String(entry.get("category", "")) == category
            and String(entry.get("subcategory", "")) == subcategory
        ):
            matching.append(entry)
    return matching


func _build_credit_entry(entry: Dictionary) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.theme = YELLOW_THEME
    panel.custom_minimum_size = Vector2(1040, 0)
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_top", 12)
    margin.add_theme_constant_override("margin_right", 16)
    margin.add_theme_constant_override("margin_bottom", 12)
    panel.add_child(margin)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 5)
    margin.add_child(content)

    content.add_child(
        _make_heading(
            String(entry.get("asset_pack", "Asset Pack")), 21, Color(0.15, 0.09, 0.035, 1.0)
        )
    )
    content.add_child(_make_body_label("Creator: %s" % String(entry.get("creator", ""))))
    content.add_child(_make_body_label("License: %s" % String(entry.get("license", ""))))
    var uses: Array = entry.get("used_for", []) as Array
    var use_lines: Array[String] = []
    for use_value in uses:
        use_lines.append("• " + String(use_value))
    content.add_child(_make_body_label("Used for:\n" + "\n".join(use_lines)))
    content.add_child(_make_body_label(String(entry.get("adaptation_note", ""))))
    content.add_child(_make_body_label(String(entry.get("endorsement_note", ""))))

    var links := HBoxContainer.new()
    links.add_theme_constant_override("separation", 12)
    content.add_child(links)
    var store_url := String(entry.get("creator_store", ""))
    var store := _make_button("CREATOR STORE — %s" % store_url)
    store.name = "CreatorStoreLink"
    store.custom_minimum_size = Vector2(470, 44)
    store.tooltip_text = "Open creator store in your browser"
    store.pressed.connect(_open_url.bind(store_url, "creator store"))
    links.add_child(store)
    var license_url := String(entry.get("license_url", ""))
    var license_label := "CC BY 4.0 license" if String(entry.get("license", "")).contains("CC BY 4.0") else "license"
    var license_button := _make_button("%s — %s" % [license_label.to_upper(), license_url])
    license_button.name = "LicenseLink"
    license_button.custom_minimum_size = Vector2(520, 44)
    license_button.tooltip_text = "Open license in your browser"
    license_button.pressed.connect(_open_url.bind(license_url, license_label))
    links.add_child(license_button)
    return panel


func _make_button(text_value: String) -> Button:
    var button := Button.new()
    button.text = text_value
    button.theme = YELLOW_THEME
    button.focus_mode = Control.FOCUS_ALL
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    return button


func _make_heading(text_value: String, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text_value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    return label


func _make_body_label(text_value: String) -> Label:
    var label := Label.new()
    label.text = text_value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", 15)
    label.add_theme_color_override("font_color", Color(0.16, 0.10, 0.045, 1.0))
    return label


func _open_url(url: String, label: String) -> void:
    if url.is_empty():
        var missing_message := "Cannot open %s: URL is empty." % label
        push_error(missing_message)
        _status_label.text = missing_message
        return
    var result: Error = OS.shell_open(url)
    if result != OK:
        var failure_message := (
            "Failed to open %s (%s). Godot error: %s"
            % [
                label,
                url,
                error_string(result),
            ]
        )
        push_error(failure_message)
        _status_label.text = failure_message
    else:
        _status_label.text = "Opened %s in your default browser." % label


func _return_to_previous_scene() -> void:
    var tree := get_tree()
    if _previous_scene != null and is_instance_valid(_previous_scene):
        var previous := _previous_scene
        _previous_scene = null
        tree.root.remove_child(self)
        tree.root.add_child(previous)
        previous.process_mode = Node.PROCESS_MODE_INHERIT
        tree.current_scene = previous
        queue_free()
        return
    var result: Error = tree.change_scene_to_file(FALLBACK_RETURN_SCENE)
    if result != OK:
        push_error(
            (
                "Credits Back button failed to return to %s: %s"
                % [
                    FALLBACK_RETURN_SCENE,
                    error_string(result),
                ]
            )
        )
