extends Control

@onready var birth_info: Label = $Center/Content/BirthInfo
@onready var preview_button: Button = $Center/Content/ButtonRow/PreviewButton
@onready var toddler_button: Button = $Center/Content/ButtonRow/ToddlerButton
@onready var interaction_button: Button = $Center/Content/ButtonRow/InteractionButton
@onready var back_button: Button = $Center/Content/ButtonRow/BackButton


func _ready() -> void:
    $HomeBedroomButton.disabled = true
    $HomeBedroomButton.text = "BEDROOM UNAVAILABLE"
    $HomeBedroomButton.tooltip_text = "The public version excludes Modern Interiors."
    preview_button.pressed.connect(_open_hospital_preview)
    toddler_button.pressed.connect(_open_toddler_test)
    interaction_button.pressed.connect(_open_interaction_test)
    back_button.pressed.connect(_return_to_title)
    if not GlobalData.has_current_life():
        GlobalData.start_new_life()
    birth_info.text = GlobalData.get_birth_summary()
    preview_button.grab_focus()
    queue_redraw()


func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        queue_redraw()


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("081a3a"), true)
    var center: Vector2 = size * 0.5
    for index in range(5, 0, -1):
        var radius: float = 90.0 + index * 34.0
        var alpha: float = 0.014 + (6 - index) * 0.008
        draw_circle(center, radius, Color(0.34, 0.89, 0.94, alpha))


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        _return_to_title()


func _return_to_title() -> void:
    get_tree().change_scene_to_file("res://scenes/title_screen.tscn")


func _game_assets_ready() -> bool:
    if ResourceLoader.exists("res://assets/characters/foundation/approved_bodies.png"):
        return true
    var info := AcceptDialog.new()
    info.title = "Install the game assets"
    info.dialog_text = "Close Godot and run Install-assets.cmd on Windows or sh Install-assets.sh on macOS or Linux.\nReopen the project after installation. Baby Movement Test works without installation."
    add_child(info)
    info.close_requested.connect(info.queue_free)
    info.confirmed.connect(info.queue_free)
    info.popup_centered()
    return false


func _open_hospital_preview() -> void:
    if not _game_assets_ready():
        return
    if not GlobalData.has_current_life():
        GlobalData.start_new_life()
    get_tree().change_scene_to_file("res://scenes/hospital_scene.tscn")


func _open_toddler_test() -> void:
    if not _game_assets_ready():
        return
    get_tree().change_scene_to_file("res://scenes/player_test.tscn")


func _open_interaction_test() -> void:
    if not _game_assets_ready():
        return
    get_tree().change_scene_to_file("res://scenes/universal_interaction_test_room.tscn")


func _open_character_base_test() -> void:
    if not _game_assets_ready():
        return
    get_tree().change_scene_to_file(
        "res://scenes/test_rooms/character_bases/life_stage_lineup.tscn"
    )


func _open_child_movement_test() -> void:
    if not _game_assets_ready():
        return
    get_tree().change_scene_to_file("res://scenes/test_rooms/child_gameplay_test_room.tscn")


func _open_home_bedroom() -> void:
    return # The public release excludes the licensed Bedroom.


func _open_baby_movement_test() -> void:
    get_tree().change_scene_to_file("res://scenes/test_rooms/baby_movement_test_room.tscn")

func _open_baby_foundation() -> void:
    get_tree().change_scene_to_file("res://scenes/test_rooms/baby_foundation.tscn")
