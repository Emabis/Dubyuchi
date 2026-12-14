extends RefCounted
## Reuses the foundation tester's approved panels/buttons; no main-game UI added.
var hair: Node
var status: Label


func setup(tester: Node, root: Control, controller: Node) -> void:
    hair = controller
    var panel = NinePatchRect.new()
    panel.name = "SharedHairControls"
    panel.texture = tester.PANEL
    panel.position = Vector2(20, 142)
    panel.size = Vector2(900, 146)
    for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
        panel.set_patch_margin(side, 26)
    root.add_child(panel)
    # Keep this helper alive with the panel; signals alone do not own RefCounted targets.
    panel.set_meta("controller", self)
    var box = VBoxContainer.new()
    box.position = Vector2(24, 14)
    box.size = Vector2(852, 112)
    panel.add_child(box)
    status = Label.new()
    status.add_theme_color_override("font_color", Color("49382c"))
    status.add_theme_font_size_override("font_size", 16)
    box.add_child(status)
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    box.add_child(row)
    tester.button(row, "PREV HAIR", func(): cycle(-1), 108)
    tester.button(row, "NEXT HAIR", func(): cycle(1), 108)
    tester.button(row, "FRONT", func(): hair.set_back_view(false), 100)
    tester.button(row, "BACK", func(): hair.set_back_view(true), 100)
    tester.button(
        row,
        "GIRL / BOY",
        func(): hair.set_hair_gender("Boy" if hair.hair_gender == "Girl" else "Girl"),
        112
    )
    tester.button(row, "NEXT COLOR", next_color, 112)
    var categories = HBoxContainer.new()
    categories.add_theme_constant_override("separation", 8)
    box.add_child(categories)
    for pair in [["SHORT", 0], ["MEDIUM", 40], ["LONG", 120], ["UPDO", 200]]:
        tester.button(categories, pair[0], jump.bind(pair[1]), 108)
    hair.changed.connect(refresh)
    refresh()


func cycle(direction: int) -> void:
    var options = hair.selectable_styles()
    var at = options.find(hair.style_index)
    hair.set_style(options[posmod(at + direction, options.size())])


func jump(start: int) -> void:
    for index in hair.selectable_styles():
        if index >= start:
            hair.set_style(index)
            return


func next_color() -> void:
    var colors = hair.ColorSystem.HAIR_COLORS
    hair.set_hair_color(colors[(colors.find(hair.hair_color) + 1) % colors.size()])


func refresh() -> void:
    status.text = (
        "%s · %s · %s · %s · %s filter"
        % [
            hair.actor.life_stage.to_upper(),
            hair.style_id(),
            hair.hair_color,
            "BACK" if hair.back_view else "FRONT",
            hair.hair_gender
        ]
    )
