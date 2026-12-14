extends CanvasLayer

signal minigame_opened(actor: Node)
signal minigame_closed(actor: Node)
signal note_played(index: int, note_name: String)

const Art := preload("res://scripts/minigames/xylophone_bars.gd")
const UI_SHEET := preload("res://assets/ui/complete_ui_essential_pack/Spritesheet_UI_Flat.png")
const THEME := preload("res://assets/ui/complete_ui_essential_pack/yellow/yellow_ui_theme.tres")
const NOTES := ["C4", "D4", "E4", "F4", "G4", "A4"]
const STREAMS := [
    preload("res://assets/audio/xylophone/xylophone_C4.wav"),
    preload("res://assets/audio/xylophone/xylophone_D4.wav"),
    preload("res://assets/audio/xylophone/xylophone_E4.wav"),
    preload("res://assets/audio/xylophone/xylophone_F4.wav"),
    preload("res://assets/audio/xylophone/xylophone_G4.wav"),
    preload("res://assets/audio/xylophone/xylophone_A4.wav"),
]
var art: Node2D
var back_button: TextureButton
var _actor: Node
var _is_open := false
var _root: Control
var _note_label: Label
var _voices: Array[AudioStreamPlayer] = []


func _ready() -> void:
    layer = 45
    _root = Control.new()
    _root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root.mouse_filter = Control.MOUSE_FILTER_STOP
    _root.theme = THEME
    add_child(_root)
    var dim := ColorRect.new()
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.color = Color(0.08, 0.055, 0.035, 0.55)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(dim)
    var panel := Panel.new()
    panel.position = Vector2(90, 50)
    panel.size = Vector2(1100, 620)
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(panel)
    _label("XYLOPHONE", Vector2(310, 85), Vector2(660, 42), 30)
    _label("Click a bar to play. Make your own melody.", Vector2(310, 137), Vector2(660, 30), 19)
    art = Art.new()
    art.position = Vector2(330, 405)
    _root.add_child(art)
    for i in range(6):
        _label(NOTES[i], Vector2(290 + i * 124, 600), Vector2(80, 32), 22)
    var arrow := AtlasTexture.new()
    arrow.atlas = UI_SHEET
    arrow.region = Rect2(232, 232, 16, 16)
    arrow.filter_clip = true
    back_button = TextureButton.new()
    back_button.name = "BackArrow"
    back_button.position = Vector2(125, 83)
    back_button.size = Vector2(64, 64)
    back_button.texture_normal = arrow
    back_button.texture_hover = arrow
    back_button.texture_pressed = arrow
    back_button.ignore_texture_size = true
    back_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
    back_button.flip_h = true
    back_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    back_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    back_button.tooltip_text = "Back to room"
    back_button.pressed.connect(close_minigame)
    _root.add_child(back_button)
    _note_label = _label("", Vector2(465, 612), Vector2(350, 30), 20)
    _note_label.visible = false
    visible = false


func _label(text: String, at: Vector2, dimensions: Vector2, font_size: int) -> Label:
    var label := Label.new()
    label.text = text
    label.position = at
    label.size = dimensions
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color("382818"))
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(label)
    return label


func is_minigame_open() -> bool:
    return _is_open


func open_for(actor: Node) -> bool:
    if _is_open or not is_instance_valid(actor):
        return false
    if not actor.has_method("begin_external_interaction"):
        return false
    if (
        actor.has_method("is_external_interaction_locked")
        and actor.is_external_interaction_locked()
    ):
        return false
    _actor = actor
    _actor.begin_external_interaction()
    _is_open = true
    visible = true
    _note_label.text = ""
    minigame_opened.emit(actor)
    return true


func play_bar(index: int) -> void:
    if not _is_open or index < 0 or index >= 6:
        return
    # A separate voice for every strike preserves tails, including rapid
    # repeated strikes of the same bar. Approved WAVs play at their own pitch.
    var voice := AudioStreamPlayer.new()
    voice.stream = STREAMS[index]
    voice.pitch_scale = 1.0
    voice.volume_db = 0.0
    add_child(voice)
    _voices.append(voice)
    voice.finished.connect(
        func():
            _voices.erase(voice)
            voice.queue_free()
    )
    voice.play()
    art.strike(index)
    _note_label.text = NOTES[index]
    note_played.emit(index, NOTES[index])


func active_voice_count() -> int:
    return _voices.size()


func close_minigame() -> void:
    if not _is_open:
        return
    var actor := _actor
    _is_open = false
    visible = false
    _actor = null
    if is_instance_valid(actor):
        actor.end_external_interaction()
    # Let existing ring-outs finish naturally after Back.
    minigame_closed.emit(actor)


func _input(event: InputEvent) -> void:
    if not _is_open:
        return
    if event is InputEventKey:
        if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
            close_minigame()
        get_viewport().set_input_as_handled()
    elif (
        event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
    ):
        var index: int = art.bar_at(art.to_local(event.position))
        if index >= 0:
            play_bar(index)
            get_viewport().set_input_as_handled()


func _exit_tree() -> void:
    if _is_open and is_instance_valid(_actor):
        _actor.end_external_interaction()
