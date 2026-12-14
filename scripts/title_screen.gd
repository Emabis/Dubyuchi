extends Control

@onready var background: TextureRect = $Background
@onready var fade: ColorRect = $Fade

var _starting: bool = false
var _animation_time: float = 0.0
var _motion_material: ShaderMaterial


func _ready() -> void:
    fade.color.a = 0.0
    var current_material: Material = background.material
    if current_material is ShaderMaterial:
        _motion_material = current_material as ShaderMaterial
        _motion_material.set_shader_parameter("animation_time", 0.0)
    else:
        push_error("The Dubyuchi title motion shader is missing from Background.")
    set_process_input(true)
    set_process(true)


func _process(delta: float) -> void:
    _animation_time += delta
    if _motion_material != null:
        _motion_material.set_shader_parameter("animation_time", _animation_time)
        background.queue_redraw()


func _input(event: InputEvent) -> void:
    if CharacterRegistry.handle_save_load_input(event):
        return
    if _starting:
        return

    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            get_tree().quit()
            return
        if event.keycode == KEY_F11:
            _toggle_fullscreen()
            return
        _start_game()
        return

    if event is InputEventMouseButton and event.pressed:
        _start_game()
        return

    if event is InputEventJoypadButton and event.pressed:
        _start_game()


func _start_game() -> void:
    _starting = true
    if GlobalData.start_new_life() == null:
        _starting = false
        push_error("The random birth could not be generated.")
        return

    var tween: Tween = create_tween()
    tween.tween_property(fade, "color:a", 1.0, 0.85).set_trans(Tween.TRANS_SINE)
    await tween.finished

    get_tree().change_scene_to_file("res://scenes/new_life.tscn")


func _toggle_fullscreen() -> void:
    var is_fullscreen: bool = (
        DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
    )
    if is_fullscreen:
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
    else:
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
