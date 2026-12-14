extends CanvasLayer
class_name BuildingBlocksMinigame

signal minigame_opened(actor: Node)
signal minigame_closed(actor: Node)
signal block_placed(block: DraggableToyBlock)
signal play_progress(fun_amount: float, creativity_amount: float, motor_amount: float)
signal blocks_reset
signal build_cleared

const BLOCK_PHYSICS_LAYER: int = 32
const PLAY_RECT := Rect2(150.0, 140.0, 980.0, 370.0)
const FLOOR_Y: float = 510.0
const GRID_SIZE: float = 8.0
const ROTATION_STEP: float = PI / 12.0
const YELLOW_THEME := preload(
    "res://assets/ui/complete_ui_essential_pack/yellow/yellow_ui_theme.tres"
)

const CATALOG_PATH := "res://scripts/minigames/block_texture_catalog.res"
var _texture_catalog: Resource
const POOL_SIZE := 26
const SET_PIECES := [0, 1, 2, 0, 1, 2, 0, 1, 2, 3, 3, 4, 4, 5, 5, 5]
var _active_count := 16
var impact_recovery_until := 0
var _previous_physics_rate := 0
var _previous_max_steps := 0
var _tray: ScrollContainer
var _tray_row: HBoxContainer
var _tray_label: Label
var _tray_buttons: Array[Button] = []

const STYLE_NAMES := [
    "CLASSIC COLOR BLOCKS", "ABC BLOCKS", "BRIGHT ARCH / SHAPE BLOCKS", "WOOD BLOCKS"
]
const STYLE_FOLDERS := ["classic", "abc", "bright", "wood"]
var style_index: int = 0
var _style_label: Label

var _is_open: bool = false
var _actor: Node = null
var _dragged_block: DraggableToyBlock = null
var _drag_offset: Vector2 = Vector2.ZERO
var _blocks: Array[DraggableToyBlock] = []
var _root_control: Control = null
var _play_world: Node2D = null
var _physics_viewport: SubViewport
var _status_label: Label = null


func _ready() -> void:
    layer = 40
    _build_interface()
    _build_play_world()
    set_block_style(0)
    visible = false
    set_process_input(true)


func is_minigame_open() -> bool:
    return _is_open


func get_blocks() -> Array[DraggableToyBlock]:
    var active: Array[DraggableToyBlock] = []
    for i in range(_active_count):
        active.append(_blocks[i])
    return active


func open_for(actor: Node) -> bool:
    if _is_open or actor == null:
        return false
    _actor = actor
    if actor.has_method(&"begin_external_interaction"):
        actor.call(&"begin_external_interaction")
    else:
        push_error("Building blocks minigame actor cannot lock movement.")
        _actor = null
        return false
    _previous_physics_rate = Engine.physics_ticks_per_second
    _previous_max_steps = Engine.max_physics_steps_per_frame
    Engine.physics_ticks_per_second = maxi(_previous_physics_rate, 480)
    Engine.max_physics_steps_per_frame = maxi(_previous_max_steps, 32)
    _is_open = true
    visible = true
    reset_blocks()
    _status_label.text = "Drag blocks to build anything. Q / E rotates the held block."
    minigame_opened.emit(actor)
    return true


func close_minigame() -> void:
    if not _is_open:
        return
    if _dragged_block != null:
        _finish_drag()
    var closing_actor := _actor
    _is_open = false
    _restore_physics_rate()
    visible = false
    _actor = null
    if closing_actor != null and closing_actor.has_method(&"end_external_interaction"):
        closing_actor.call(&"end_external_interaction")
    minigame_closed.emit(closing_actor)


func begin_drag(block: DraggableToyBlock, mouse_position: Vector2) -> void:
    if not _is_open or block == null or block.style_texture == null:
        return
    if _dragged_block != null and _dragged_block != block:
        _finish_drag()
    if block.in_tray:
        block.take_from_tray(mouse_position)
        _refresh_tray()
    _dragged_block = block
    _drag_offset = block.global_position - mouse_position
    block.freeze = true
    block.collision_layer = 0
    block.collision_mask = 0
    block.linear_velocity = Vector2.ZERO
    block.angular_velocity = 0.0
    block.z_index = 2000
    _status_label.text = "Holding block — drag, then release. Q / E rotates."


func reset_blocks() -> void:
    impact_recovery_until = 0
    for block in _blocks:
        block.park_in_tray()
    _tray.scroll_horizontal = 0
    _refresh_tray()
    _dragged_block = null
    _drag_offset = Vector2.ZERO
    if _status_label != null:
        _status_label.text = "Blocks reset to their starting tray."
    blocks_reset.emit()


func clear_build() -> void:
    reset_blocks()
    _status_label.text = "Build cleared. All blocks are ready again."
    build_cleared.emit()


func debug_stack_first_three() -> void:
    if _blocks.size() < 3:
        return
    var center_x: float = 640.0
    var current_y: float = FLOOR_Y
    for index in range(3):
        var block := _blocks[index]
        current_y -= block.block_size.y * 0.5
        block.move_to_clear_position(Vector2(center_x, current_y), 0.0)
        current_y -= block.block_size.y * 0.5 + 1.0


func debug_make_unstable_stack() -> void:
    if _blocks.size() < 2:
        return
    _blocks[0].move_to_clear_position(Vector2(640.0, FLOOR_Y - 14.0), 0.0)
    _blocks[1].move_to_clear_position(Vector2(700.0, FLOOR_Y - 50.0), 0.32)


func _input(event: InputEvent) -> void:
    if not _is_open:
        return

    # Pick blocks here instead of relying only on CollisionObject2D._input_event.
    # GUI Controls are processed before physics picking, so a full-screen Control can
    # otherwise swallow the click before a RigidBody2D ever sees it.
    if (
        _dragged_block == null
        and event is InputEventMouseButton
        and event.button_index == MOUSE_BUTTON_LEFT
        and event.pressed
        and PLAY_RECT.has_point(event.position)
    ):
        var picked := _pick_block_at(event.position)
        if picked != null:
            begin_drag(picked, event.position)
            get_viewport().set_input_as_handled()
        return

    if _dragged_block != null:
        if event is InputEventMouseMotion:
            _dragged_block.global_position = _clamped_drag_position(
                event.position + _drag_offset, _dragged_block.block_size
            )
            get_viewport().set_input_as_handled()
        elif (
            event is InputEventMouseButton
            and event.button_index == MOUSE_BUTTON_LEFT
            and not event.pressed
        ):
            if _tray.get_global_rect().has_point(event.position):
                _dragged_block.park_in_tray()
                _dragged_block = null
                _refresh_tray()
            else:
                _finish_drag()
            get_viewport().set_input_as_handled()
        elif event is InputEventKey and event.pressed and not event.echo:
            if event.keycode == KEY_Q:
                _dragged_block.rotation -= ROTATION_STEP
                get_viewport().set_input_as_handled()
            elif event.keycode == KEY_E:
                _dragged_block.rotation += ROTATION_STEP
                get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        close_minigame()
        get_viewport().set_input_as_handled()


func _finish_drag() -> void:
    if _dragged_block == null:
        return
    var block := _dragged_block
    var nearest_quarter := roundf(block.rotation / (PI * 0.5)) * (PI * 0.5)
    if absf(angle_difference(block.rotation, nearest_quarter)) <= deg_to_rad(5.0):
        block.rotation = nearest_quarter
    # Grid snapping could teleport a held body into a support or through the floor.
    # Find a collision-free release pose before restoring its physics layers.
    var release_position := block.find_clear_release_position()
    if not release_position.is_finite():
        block.park_in_tray()
        _dragged_block = null
        _drag_offset = Vector2.ZERO
        _refresh_tray()
        _status_label.text = "No room at that position. Block returned to its tray."
        return
    block.global_position = release_position
    block.z_index = 1000 - roundi(block.global_position.y)
    block.enable_dropped_physics()
    _dragged_block = null
    _drag_offset = Vector2.ZERO
    _status_label.text = "Placed. Keep building, or pick it up and try again."
    block_placed.emit(block)
    play_progress.emit(0.15, 0.10, 0.12)


func _clamped_drag_position(target_position: Vector2, size: Vector2) -> Vector2:
    var half := size * 0.5
    return Vector2(
        clampf(target_position.x, PLAY_RECT.position.x + half.x, PLAY_RECT.end.x - half.x),
        clampf(target_position.y, PLAY_RECT.position.y + half.y, FLOOR_Y - half.y)
    )


func _pick_block_at(mouse_position: Vector2) -> DraggableToyBlock:
    # Pick the frontmost visible pixel using the same order as the renderer.
    var ordered := get_blocks()
    ordered.sort_custom(
        func(a: DraggableToyBlock, b: DraggableToyBlock) -> bool: return a.z_index > b.z_index
    )
    for block in ordered:
        if block == null or not is_instance_valid(block) or block.in_tray or not block.visible:
            continue
        var local_mouse := block.to_local(mouse_position)
        if block.contains_sprite_pixel(local_mouse):
            return block
    return null


func _build_interface() -> void:
    _root_control = Control.new()
    _root_control.name = "Popup"
    _root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root_control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_root_control)

    var dimmer := ColorRect.new()
    dimmer.name = "Dimmer"
    dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dimmer.color = Color(0.08, 0.055, 0.035, 0.90)
    dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root_control.add_child(dimmer)

    var panel := PanelContainer.new()
    panel.name = "YellowPlayPanel"
    panel.position = Vector2(90, 48)
    panel.size = Vector2(1100, 624)
    panel.theme = YELLOW_THEME
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root_control.add_child(panel)

    var title := Label.new()
    title.name = "Title"
    title.position = Vector2(420, 72)
    title.size = Vector2(440, 40)
    title.text = "BUILDING BLOCKS — FREE PLAY"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 24)
    title.add_theme_color_override("font_color", Color(0.15, 0.09, 0.035, 1.0))
    title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root_control.add_child(title)

    var back := _make_button("BACK", Vector2(118, 72), Vector2(150, 48))
    back.name = "BackButton"
    back.pressed.connect(close_minigame)
    _root_control.add_child(back)

    var reset := _make_button("RESET", Vector2(906, 72), Vector2(120, 48))
    reset.name = "ResetButton"
    reset.pressed.connect(reset_blocks)
    _root_control.add_child(reset)

    var clear := _make_button("CLEAR", Vector2(1032, 72), Vector2(120, 48))
    clear.name = "ClearButton"
    clear.pressed.connect(clear_build)
    _root_control.add_child(clear)

    _status_label = Label.new()
    _status_label.name = "StatusLabel"
    _status_label.position = Vector2(180, 118)
    _status_label.size = Vector2(920, 30)
    _status_label.text = "Drag blocks to build anything. Q / E rotates the held block."
    _status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _status_label.add_theme_font_size_override("font_size", 16)
    _status_label.add_theme_color_override("font_color", Color(0.21, 0.14, 0.07, 1.0))
    _status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root_control.add_child(_status_label)

    var play_surface := ColorRect.new()
    play_surface.name = "PlaySurface"
    play_surface.position = PLAY_RECT.position
    play_surface.size = PLAY_RECT.size
    play_surface.color = Color(0.88, 0.76, 0.58, 1.0)
    play_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root_control.add_child(play_surface)

    var floor_line := ColorRect.new()
    floor_line.name = "FloorLine"
    floor_line.position = Vector2(PLAY_RECT.position.x, FLOOR_Y)
    floor_line.size = Vector2(PLAY_RECT.size.x, 6)
    floor_line.color = Color(0.20, 0.12, 0.055, 1.0)
    floor_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root_control.add_child(floor_line)

    var previous := _make_button("← PREVIOUS STYLE", Vector2(170, 626), Vector2(235, 40))
    previous.name = "PreviousStyle"
    previous.pressed.connect(func(): set_block_style(style_index - 1))
    _root_control.add_child(previous)
    var next := _make_button("NEXT STYLE →", Vector2(875, 626), Vector2(235, 40))
    next.name = "NextStyle"
    next.pressed.connect(func(): set_block_style(style_index + 1))
    _root_control.add_child(next)
    _style_label = Label.new()
    _style_label.position = Vector2(405, 630)
    _style_label.size = Vector2(470, 32)
    _style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _style_label.add_theme_color_override("font_color", Color("352412"))
    _root_control.add_child(_style_label)
    _build_tray()


func set_block_style(index: int) -> void:
    if _texture_catalog == null and ResourceLoader.exists(CATALOG_PATH):
        _texture_catalog = load(CATALOG_PATH)
    if _texture_catalog == null:
        push_error("Missing block texture catalog: " + CATALOG_PATH)
        _status_label.text = "Block texture catalog is missing. Check the patch installation."
        return
    var next_style := posmod(index, STYLE_NAMES.size())
    var next_count := 26 if next_style == 1 else 16
    var textures: Array[Texture2D] = []
    # Validate the complete set before changing any body or the current style.
    for i in range(next_count):
        var piece: int = i if next_style == 1 else SET_PIECES[i]
        var asset_key := "%s_%d" % [STYLE_FOLDERS[next_style], piece + 1]
        var texture := _texture_catalog.get_meta(asset_key, null) as Texture2D
        if texture == null:
            var path := (
                "res://assets/toys/blocks/%s/piece_%d.png" % [STYLE_FOLDERS[next_style], piece + 1]
            )
            push_error("Block texture missing or not imported: " + path)
            _status_label.text = (
                "Could not load " + STYLE_NAMES[next_style] + ". Check the missing asset in Output."
            )
            return
        textures.append(texture)
    _dragged_block = null
    for block in _blocks:
        block.park_in_tray()
    style_index = next_style
    _active_count = next_count
    for i in range(_active_count):
        _blocks[i].set_style_texture(textures[i])
    _style_label.text = STYLE_NAMES[style_index]
    reset_blocks()


func _build_tray() -> void:
    _tray_label = Label.new()
    _tray_label.position = Vector2(160, 512)
    _tray_label.add_theme_font_size_override("font_size", 14)
    _tray_label.add_theme_color_override("font_color", Color("352412"))
    _tray_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root_control.add_child(_tray_label)
    _tray = ScrollContainer.new()
    _tray.name = "BlockTray"
    _tray.position = Vector2(150, 534)
    _tray.size = Vector2(980, 84)
    _tray.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
    _tray.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _root_control.add_child(_tray)
    _tray_row = HBoxContainer.new()
    _tray_row.add_theme_constant_override("separation", 10)
    _tray.add_child(_tray_row)
    for i in range(POOL_SIZE):
        var slot := Button.new()
        slot.name = "TrayPiece%02d" % (i + 1)
        slot.theme = YELLOW_THEME
        slot.custom_minimum_size = Vector2(86, 68)
        slot.focus_mode = Control.FOCUS_NONE
        var texture := TextureRect.new()
        texture.name = "Sprite"
        texture.position = Vector2(15, 2)
        texture.size = Vector2(56, 49)
        texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.add_child(texture)
        var label := Label.new()
        label.name = "Number"
        label.position = Vector2(0, 48)
        label.size = Vector2(86, 18)
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.add_theme_font_size_override("font_size", 13)
        label.add_theme_color_override("font_color", Color("352412"))
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.add_child(label)
        var piece_index := i
        slot.gui_input.connect(
            func(event):
                if (
                    event is InputEventMouseButton
                    and event.button_index == MOUSE_BUTTON_LEFT
                    and event.pressed
                    and _blocks[piece_index].in_tray
                ):
                    begin_drag(_blocks[piece_index], slot.get_global_transform() * event.position)
                    slot.accept_event()
        )
        _tray_row.add_child(slot)
        _tray_buttons.append(slot)


func _refresh_tray() -> void:
    if _tray_buttons.is_empty():
        return
    var remaining := 0
    for i in range(POOL_SIZE):
        var slot := _tray_buttons[i]
        slot.visible = i < _active_count
        if i >= _active_count:
            continue
        var block := _blocks[i]
        slot.disabled = block.style_texture == null
        remaining += int(block.in_tray)
        slot.get_node("Sprite").texture = block.style_texture
        slot.get_node("Sprite").modulate.a = 1.0 if block.in_tray else 0.18
        slot.get_node("Number").text = (
            (String.chr(65 + i) if style_index == 1 else str(i + 1))
            + ("" if block.in_tray else " • out")
        )
    _tray_label.text = (
        "TRAY — %d pieces available / %d total     •     Drag a block into the play area     •     Scroll for more →"
        % [remaining, _active_count]
    )


func _make_button(text_value: String, position_value: Vector2, size_value: Vector2) -> Button:
    var button := Button.new()
    button.text = text_value
    button.position = position_value
    button.size = size_value
    button.theme = YELLOW_THEME
    button.focus_mode = Control.FOCUS_ALL
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    return button


func _build_play_world() -> void:
    # Isolate block solver settings from the room and character physics.
    _physics_viewport = SubViewport.new()
    _physics_viewport.name = "BlockPhysicsViewport"
    _physics_viewport.size = Vector2i(1280, 720)
    _physics_viewport.transparent_bg = true
    _physics_viewport.disable_3d = true
    _physics_viewport.world_2d = World2D.new()
    _physics_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(_physics_viewport)
    var surface := TextureRect.new()
    surface.texture = _physics_viewport.get_texture()
    surface.size = Vector2(1280, 720)
    surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    add_child(surface)
    var space := _physics_viewport.world_2d.space
    PhysicsServer2D.space_set_param(space, PhysicsServer2D.SPACE_PARAM_SOLVER_ITERATIONS, 64)
    PhysicsServer2D.space_set_param(
        space, PhysicsServer2D.SPACE_PARAM_CONTACT_MAX_ALLOWED_PENETRATION, 0.01
    )
    PhysicsServer2D.space_set_param(space, PhysicsServer2D.SPACE_PARAM_CONTACT_DEFAULT_BIAS, 0.8)
    _play_world = Node2D.new()
    _play_world.name = "PhysicsPlayWorld"
    _physics_viewport.add_child(_play_world)
    _add_boundary(Vector2(640, FLOOR_Y + 100), Vector2(1380, 200))
    _add_boundary(Vector2(50, 325), Vector2(200, 770))
    _add_boundary(Vector2(1230, 325), Vector2(200, 770))

    for index in range(POOL_SIZE):
        var block := DraggableToyBlock.new()
        block.name = "Block%02d" % (index + 1)
        _play_world.add_child(block)
        block.configure(self, Vector2(90, 90), Color.WHITE, Vector2.ZERO)
        block.park_in_tray()
        _blocks.append(block)


func _add_boundary(boundary_position: Vector2, boundary_size: Vector2) -> void:
    var body := StaticBody2D.new()
    body.collision_layer = BLOCK_PHYSICS_LAYER
    body.collision_mask = BLOCK_PHYSICS_LAYER
    body.position = boundary_position
    var shape_node := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = boundary_size
    shape_node.shape = shape
    body.add_child(shape_node)
    _play_world.add_child(body)


func _restore_physics_rate() -> void:
    if _previous_physics_rate > 0:
        Engine.physics_ticks_per_second = _previous_physics_rate
        Engine.max_physics_steps_per_frame = _previous_max_steps
        _previous_physics_rate = 0


func _exit_tree() -> void:
    _restore_physics_rate()
