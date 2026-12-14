extends RefCounted
var clothing: Node
var status: Label
var fit_controls: HBoxContainer


func setup(tester: Node, root: Control, controller: Node) -> void:
    clothing = controller
    var panel = NinePatchRect.new()
    panel.name = "TeenClothingControls"
    panel.texture = tester.PANEL
    panel.position = Vector2(520, 480)
    panel.size = Vector2(740, 158)
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        panel.set_patch_margin(side, 26)
    root.add_child(panel)
    panel.set_meta("controller", self)
    var box = VBoxContainer.new()
    box.position = Vector2(22, 14)
    box.size = Vector2(696, 130)
    panel.add_child(box)
    status = Label.new()
    status.add_theme_color_override("font_color", Color("49382c"))
    status.add_theme_font_size_override("font_size", 15)
    box.add_child(status)
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    box.add_child(row)
    for i in 6:
        tester.button(row, "T-SHIRT %02d" % (i + 1), equip_index.bind(i), 96)
    tester.button(row, "NONE", clothing.unequip_slot.bind("shirt"), 66)
    var fits = HBoxContainer.new()
    fit_controls = fits
    fits.add_theme_constant_override("separation", 4)
    var fit_row = HBoxContainer.new()
    box.add_child(fit_row)
    fit_row.add_child(fits)
    for label in clothing.Art.FITS:
        tester.button(fits, label, clothing.set_fit_preset.bind(label), 91)
    tester.button(
        fit_row,
        "SHIRT REVIEW",
        func():
            tester.get_tree().change_scene_to_file(
                (
                    "res://scenes/test_rooms/teen_clothing/teen_boy_shirt_review.tscn"
                    if clothing.hair.hair_gender == "Boy"
                    else "res://scenes/test_rooms/teen_clothing/teen_shirt_review.tscn"
                )
            ),
        174
    )
    clothing.changed.connect(refresh)
    refresh()


func equip_index(index: int) -> void:
    var ids = clothing.get_available_item_ids("tshirts")
    if index < ids.size():
        clothing.equip_item(ids[index])


func refresh() -> void:
    var index = clothing.get_available_item_ids().find(clothing.shirt_id)
    var boy = clothing.hair.hair_gender == "Boy"
    fit_controls.visible = not boy
    status.text = (
        "TEEN %s · %s"
        % ["BOY" if boy else "GIRL", "T-Shirt %02d" % (index + 1) if index >= 0 else "No shirt"]
    )
    if not boy:
        status.text += " · Fit: " + clothing.get_fit_label()
