extends Control

@onready var birth_info: Label = $Center/Content/BirthInfo
@onready var baby_button: Button = $Center/Content/ButtonRow/BabyMovementTestButton
@onready var calendar_button: Button = $Center/Content/ButtonRow/WorldCalendarButton
@onready var back_button: Button = $Center/Content/ButtonRow/BackButton

func _ready() -> void:
    baby_button.pressed.connect(_open_baby_movement_test)
    calendar_button.pressed.connect(_open_world_calendar)
    back_button.pressed.connect(_return_to_title)
    if not GlobalData.has_current_life():
        GlobalData.start_new_life()
    birth_info.text = GlobalData.get_birth_summary()
    baby_button.grab_focus()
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

func _open_baby_movement_test() -> void:
    get_tree().change_scene_to_file("res://scenes/test_rooms/baby_movement_test_room.tscn")

func _open_world_calendar() -> void:
    get_tree().change_scene_to_file("res://scenes/test_rooms/world_calendar.tscn")
