extends Node2D
const Scene = preload("res://scenes/characters/foundation/teen_base.tscn")
const Art = preload("res://scripts/characters/teen/teen_boy_shirt_art.gd")
var actors: Array = []
var back := false
var skin_index := 2
var title: Label


func _ready() -> void:
    var bg = ColorRect.new()
    bg.color = Color("e6dfd0")
    bg.size = Vector2(1280, 720)
    add_child(bg)
    title = label("TEEN BOY · SIX SHIRTS · FRONT", Vector2(0, 28), Vector2(1280, 40), 26)
    for i in 6:
        var actor = Scene.instantiate()
        add_child(actor)
        actor.position = Vector2(107 + i * 213, 548)
        actor.apply_skin_tone(actor.SKIN_TONES[skin_index])
        actor.get_node("AgeHair").set_hair_gender("Boy")
        actor.get_node("TeenClothing").equip_item(Art.IDS[i])
        actor.scale = Vector2(3, 3)
        actors.append(actor)
        label("T-Shirt %02d" % (i + 1), Vector2(i * 213, 566), Vector2(213, 32), 20)
    label(
        "B: front/back    S: skin color    Esc: Teen test room",
        Vector2(0, 652),
        Vector2(1280, 36),
        22
    )


func label(text: String, at: Vector2, size: Vector2, font: int) -> Label:
    var node = Label.new()
    node.text = text
    node.position = at
    node.size = size
    node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    node.add_theme_font_size_override("font_size", font)
    node.add_theme_color_override("font_color", Color("49382c"))
    add_child(node)
    return node


func _unhandled_key_input(event: InputEvent) -> void:
    if not event.is_pressed() or event.is_echo():
        return
    if event.keycode == KEY_B:
        back = not back
        for actor in actors:
            actor.get_node("AgeHair").set_back_view(back)
        title.text = "TEEN BOY · SIX SHIRTS · " + ("BACK" if back else "FRONT")
    elif event.keycode == KEY_S:
        skin_index = (skin_index + 1) % actor.SKIN_TONES.size() if actor != null else skin_index
        for actor in actors:
            var zoom = actor.scale
            actor.scale = Vector2.ONE
            actor.apply_skin_tone(actor.SKIN_TONES[skin_index])
            actor.scale = zoom
    elif event.keycode == KEY_ESCAPE:
        get_tree().change_scene_to_file(
            "res://scenes/test_rooms/character_bases/teen_test_room.tscn"
        )
