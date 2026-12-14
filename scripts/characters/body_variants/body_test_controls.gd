extends RefCounted
var body: Node
var label: Label


func setup(tester: Node, root: Control, controller: Node) -> void:
    body = controller
    # Keep both editors clear of the character when sharing the existing room.
    var hair_panel = root.get_node_or_null("SharedHairControls")
    if hair_panel != null:
        hair_panel.position = Vector2(520, 142)
        hair_panel.size = Vector2(740, 146)
        var content = hair_panel.get_child(0)
        content.size = Vector2(692, 112)
        content.get_child(0).clip_text = true
    var panel = NinePatchRect.new()
    panel.name = "BodyVariantControls"
    panel.texture = tester.PANEL
    panel.position = Vector2(740, 298)
    panel.size = Vector2(520, 174)
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        panel.set_patch_margin(side, 26)
    root.add_child(panel)
    panel.set_meta("controller", self)
    var box = VBoxContainer.new()
    box.position = Vector2(22, 18)
    box.size = Vector2(476, 130)
    panel.add_child(box)
    label = Label.new()
    label.add_theme_color_override("font_color", Color("49382c"))
    label.add_theme_font_size_override("font_size", 17)
    box.add_child(label)
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation", 5)
    box.add_child(row)
    for size in body.Art.SIZES:
        tester.button(row, size, func(): body.set_body_size(size), 61)
    var actions = HBoxContainer.new()
    actions.add_theme_constant_override("separation", 6)
    box.add_child(actions)
    tester.button(actions, "ORIGINAL BASE", func(): body.set_enabled(false), 135)
    tester.button(
        actions,
        "COMPARE ALL AGES",
        func():
            tester.get_tree().change_scene_to_file(
                "res://scenes/test_rooms/body_variants/body_variant_review.tscn"
            ),
        200
    )
    var note = Label.new()
    note.text = "Body shape + separate bra · Teen shorts · skin tint preserved"
    note.add_theme_font_size_override("font_size", 13)
    note.add_theme_color_override("font_color", Color("49382c"))
    box.add_child(note)
    body.changed.connect(refresh)
    refresh()


func refresh() -> void:
    label.text = "FEMALE BODY FIT · " + (body.body_size if body.enabled else "Original base")
