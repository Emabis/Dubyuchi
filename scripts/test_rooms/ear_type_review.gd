extends Node2D
## Approval gate: one real toddler instance. No older bases or gameplay hooks.
const Player = preload("res://scenes/player_character.tscn")
const PANEL = preload("res://assets/ui/dubyuchi_needs/panel.png")
const NORMAL = preload("res://assets/ui/dubyuchi_inventory/button_normal.png")
const HOVER = preload("res://assets/ui/dubyuchi_inventory/button_hover.png")
const PRESSED = preload("res://assets/ui/dubyuchi_inventory/button_pressed.png")
var actor: Node2D
var status: Label


func _ready() -> void:
    var camera := Camera2D.new()
    camera.position = Vector2(190, 80)
    camera.zoom = Vector2(4, 4)
    add_child(camera)
    actor = Player.instantiate()
    actor.name = "Toddler"
    actor.sync_age_with_time_manager = false
    actor.movement_enabled = false
    actor.position = Vector2(110, 130)
    add_child(actor)
    actor.set_ear_type("HUMAN")
    var canvas := CanvasLayer.new()
    add_child(canvas)
    var panel := NinePatchRect.new()
    panel.texture = PANEL
    panel.texture_filter = TEXTURE_FILTER_NEAREST
    panel.position = Vector2(860, 100)
    panel.size = Vector2(380, 440)
    panel.patch_margin_left = 26
    panel.patch_margin_right = 26
    panel.patch_margin_top = 26
    panel.patch_margin_bottom = 26
    canvas.add_child(panel)
    var layout := VBoxContainer.new()
    layout.position = Vector2(28, 28)
    layout.size = Vector2(324, 380)
    layout.add_theme_constant_override("separation", 10)
    panel.add_child(layout)
    status = Label.new()
    status.add_theme_color_override("font_color", Color("49382c"))
    layout.add_child(status)
    button(
        layout,
        "HUMAN EARS",
        func():
            actor.set_ear_type("HUMAN")
            refresh()
    )
    button(
        layout,
        "ELF EARS",
        func():
            actor.set_ear_type("ELF")
            refresh()
    )
    button(
        layout,
        "NEXT EXISTING HAIRSTYLE",
        func(): actor.set_human_hair_style(actor.human_hair_style_index + 1)
    )
    button(
        layout,
        "FRONT / BACK HAIR",
        func(): actor.set_human_hair_back_view_enabled(not actor._human_hair_back_view_enabled)
    )
    button(layout, "LIGHT SKIN", func(): actor.apply_skin_tone(Color("e4b98b")))
    button(layout, "BROWN SKIN", func(): actor.apply_skin_tone(Color("865538")))
    button(layout, "DARK SKIN", func(): actor.apply_skin_tone(Color("333333")))
    refresh()
    queue_redraw()


func button(parent: Node, caption: String, callback: Callable) -> void:
    var control := Button.new()
    control.text = caption
    control.custom_minimum_size = Vector2(310, 34)
    control.texture_filter = TEXTURE_FILTER_NEAREST
    for entry in [["normal", NORMAL], ["hover", HOVER], ["pressed", PRESSED]]:
        var style := StyleBoxTexture.new()
        style.texture = entry[1]
        for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
            style.set_texture_margin(side, 6)
        control.add_theme_stylebox_override(entry[0], style)
    for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        control.add_theme_color_override(state, Color("49382c"))
    control.pressed.connect(callback)
    parent.add_child(control)


func refresh() -> void:
    status.text = "TODDLER · %s EARS\nSame character · approval preview" % actor.ear_type


func _draw() -> void:
    draw_rect(Rect2(-1000, -1000, 2500, 2500), Color("aa9070"))
    draw_line(Vector2(-200, 132), Vector2(500, 132), Color("68533f"), 1)
