extends Node2D
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const FaceMarkings = preload("res://scripts/appearance/face_markings.gd")
const MarkingControls = preload("res://scripts/appearance/face_marking_controls.gd")

@onready var head_sprite: Sprite2D = $BabyContainer/HeadSprite
@onready var blanket_sprite: Sprite2D = $BabyContainer/BlanketSprite
@onready var baby_container: Node2D = $BabyContainer
@onready var info_label: Label = $UI/TopPanel/InfoLabel
@onready var back_button: Button = $UI/ButtonRow/BackButton


func _ready() -> void:
    back_button.pressed.connect(_return_to_new_life)

    if not GlobalData.has_current_life():
        GlobalData.start_new_life()

    baby_container.hide()
    assemble_baby(GlobalData.current_baby_skin, GlobalData.current_blanket_color)
    reveal_baby()
    var picker := MarkingControls.new()
    picker.name = "FaceMarkingControls"
    $UI.add_child(picker)
    var markings := Button.new()
    markings.name = "FaceMarkingsButton"
    markings.text = "FACIAL MARKINGS"
    markings.custom_minimum_size = Vector2(175, 42)
    $UI/ButtonRow.add_child(markings)
    markings.pressed.connect(func():
        var player := GlobalData.get_current_character()
        if player != null:
            picker.show_targets([{
                "stage": "baby",
                "read": func(): return FaceMarkings.from_character(player),
                "apply": func(selections):
                    FaceMarkings.store_for_character(player, selections)
                    FaceMarkings.apply_swaddle(head_sprite, player, GlobalData.current_baby_skin),
            }])
    )


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color("10243f"), true)
    draw_rect(Rect2(Vector2(0.0, 420.0), Vector2(1280.0, 300.0)), Color("20334b"), true)
    draw_rect(Rect2(Vector2(300.0, 255.0), Vector2(680.0, 250.0)), Color("d9edf3"), true)
    draw_rect(Rect2(Vector2(300.0, 255.0), Vector2(680.0, 34.0)), Color("8cbac7"), true)
    draw_rect(Rect2(Vector2(334.0, 300.0), Vector2(612.0, 170.0)), Color("f6fbfd"), true)


func assemble_baby(skin_type: String, blanket_type: String) -> void:
    var blanket_texture_path: String = (
        "res://assets/babies/blankets/blanket_" + blanket_type + ".png"
    )

    var player := GlobalData.get_current_character()
    var head_texture := SkinPalettes.baby_head(player, skin_type)
    var blanket_texture: Texture2D = load(blanket_texture_path) as Texture2D

    if head_texture == null:
        push_error("Missing baby head texture.")
        return
    if blanket_texture == null:
        push_error("Missing baby blanket texture: " + blanket_texture_path)
        return

    FaceMarkings.apply_swaddle(head_sprite, player, skin_type)
    blanket_sprite.texture = blanket_texture
    var identity := "Unknown newborn"
    if player != null:
        var nation := NationDatabase.get_nation(player.nation_id)
        var city := NationDatabase.get_city(player.nation_id, player.city_id)
        identity = (
            "%s — born in %s, %s"
            % [
                player.name,
                city.name if city != null else player.city_id,
                nation.name if nation != null else player.nation_id,
            ]
        )
    info_label.text = (
        "%s\nSkin/genetics: %s | Blanket: %s | Birth is final"
        % [identity, SkinPalettes.name_for(SkinPalettes.character_color(player)), blanket_type]
    )


func reveal_baby() -> void:
    baby_container.show()


func _return_to_new_life() -> void:
    get_tree().change_scene_to_file("res://scenes/new_life.tscn")
