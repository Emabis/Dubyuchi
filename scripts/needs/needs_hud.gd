extends CanvasLayer
const Needs = preload("res://scripts/needs/character_needs.gd")
const FRAME = preload("res://assets/ui/dubyuchi_needs/bar_empty.png")
const PANEL = preload("res://assets/ui/dubyuchi_needs/panel.png")
const FILLS = {
    "green": preload("res://assets/ui/dubyuchi_needs/fill_green.png"),
    "yellow": preload("res://assets/ui/dubyuchi_needs/fill_yellow.png"),
    "red": preload("res://assets/ui/dubyuchi_needs/fill_red.png")
}
const PANEL_SIZE := Vector2(284, 160)
const EDGE_MARGIN := 16.0
const BAR_SIZE := Vector2(89, 18)
const FILL_SIZE := Vector2(73, 7)
@export var debug_show_values := false
@export_range(0.8, 1.5, 0.1) var full_bar_seconds := 1.2
@export var layout_transition_seconds := 0.2
@export_range(0.2, 0.35, 0.01) var reward_gain_seconds := 0.25
@export var large_reward_gain_seconds := 0.65
var _reward_gain_speeds: Dictionary = {}
const SIDE_PANEL_SIZE := Vector2(142, 300)
var displayed_values: Dictionary = {}
var target_values: Dictionary = {}
var side_mode := false
var grid: GridContainer
var _layout_tween: Tween
var component: Node
var root_control: Control
var panel: NinePatchRect
var rows := {}


func _ready() -> void:
    layer = 60
    process_mode = Node.PROCESS_MODE_PAUSABLE
    root_control = Control.new()
    root_control.name = "NeedsHUD"
    root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root_control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    add_child(root_control)
    panel = NinePatchRect.new()
    panel.name = "ApprovedPanel"
    panel.texture = PANEL
    root_control.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    panel.offset_left = -PANEL_SIZE.x - EDGE_MARGIN
    panel.offset_right = -EDGE_MARGIN
    panel.offset_top = -PANEL_SIZE.y - EDGE_MARGIN
    panel.offset_bottom = -EDGE_MARGIN
    panel.patch_margin_left = 26
    panel.patch_margin_right = 26
    panel.patch_margin_top = 26
    panel.patch_margin_bottom = 26
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var margin := MarginContainer.new()
    margin.name = "Inset"
    panel.add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 26)
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    grid = GridContainer.new()
    grid.name = "SixNeeds"
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 6)
    grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_child(grid)
    for need in Needs.NEEDS:
        var cell := VBoxContainer.new()
        cell.name = String(need).capitalize()
        cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        cell.add_theme_constant_override("separation", 0)
        cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
        grid.add_child(cell)
        var label := Label.new()
        label.add_theme_font_size_override("font_size", 12)
        label.add_theme_color_override("font_color", Color("403632"))
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cell.add_child(label)
        var bar := TextureRect.new()
        bar.custom_minimum_size = BAR_SIZE
        bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        bar.texture = FRAME
        bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cell.add_child(bar)
        var fill_clip := Control.new()
        fill_clip.position = Vector2(8, 6)
        fill_clip.size = Vector2(0, FILL_SIZE.y)
        fill_clip.clip_contents = true
        fill_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bar.add_child(fill_clip)
        var fill := TextureRect.new()
        fill.size = FILL_SIZE
        fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
        fill_clip.add_child(fill)
        rows[need] = {"label": label, "clip": fill_clip, "fill": fill, "cell": cell, "bar": bar}


func bind_needs(needs: Node) -> void:
    if component == needs:
        return
    if is_instance_valid(component) and component.need_changed.is_connected(_changed):
        component.need_changed.disconnect(_changed)
    component = needs
    component.need_changed.connect(_changed)
    for need in Needs.NEEDS:
        var value: float = component.get_need(need)
        target_values[need] = value
        displayed_values[need] = value
        _render_need(need)


func _changed(need: StringName, value: float, _old: float) -> void:
    if not rows.has(need):
        return
    target_values[need] = value
    if need in [&"fun", &"energy"] and value > _old and value > float(displayed_values[need]):
        var difference := value - float(displayed_values[need])
        var duration := lerpf(
            reward_gain_seconds,
            large_reward_gain_seconds,
            clampf((difference - 5.0) / 95.0, 0.0, 1.0)
        )
        _reward_gain_speeds[need] = difference / maxf(0.01, duration)


func _process(delta: float) -> void:
    if not is_instance_valid(component) or not component.is_simulating():
        return
    var step := 100.0 * delta / maxf(0.01, full_bar_seconds)
    for need in target_values:
        var visual_step := step
        if (
            need in [&"fun", &"energy"]
            and float(target_values[need]) > float(displayed_values[need])
        ):
            visual_step = (
                float(_reward_gain_speeds.get(need, 100.0 / maxf(0.01, full_bar_seconds))) * delta
            )
        displayed_values[need] = move_toward(
            float(displayed_values[need]), float(target_values[need]), visual_step
        )
        _render_need(need)


func _render_need(need: StringName) -> void:
    var row: Dictionary = rows[need]
    var value: float = displayed_values[need]
    var color := Needs.color_for(value)
    row.label.text = String(need).capitalize()
    if debug_show_values and OS.is_debug_build():
        row.label.text += " " + str(ceili(float(target_values[need])))
    row.cell.tooltip_text = Needs.state_for(float(target_values[need]))
    # Only the rendered width is pixel-rounded; real and displayed values stay precise.
    row.clip.size.x = roundf(FILL_SIZE.x * value / 100.0)
    row.fill.visible = value > 0.0
    if color != "empty":
        row.fill.texture = FILLS[color]


func set_minigame_mode(enabled: bool) -> void:
    if side_mode == enabled:
        return
    side_mode = enabled
    if _layout_tween != null:
        _layout_tween.kill()
    _layout_tween = create_tween()
    _layout_tween.tween_property(panel, "modulate:a", 0.0, layout_transition_seconds * 0.5)
    _layout_tween.tween_callback(_apply_layout)
    _layout_tween.tween_property(panel, "modulate:a", 1.0, layout_transition_seconds * 0.5)


func _apply_layout() -> void:
    grid.columns = 1 if side_mode else 2
    # Reset container-derived minimums before applying the smaller footprint.
    grid.size = Vector2.ZERO
    if side_mode:
        panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
        panel.offset_left = 4
        panel.offset_right = 4 + SIDE_PANEL_SIZE.x
        panel.offset_top = -SIDE_PANEL_SIZE.y / 2.0
        panel.offset_bottom = SIDE_PANEL_SIZE.y / 2.0
    else:
        panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
        panel.offset_left = -PANEL_SIZE.x - EDGE_MARGIN
        panel.offset_right = -EDGE_MARGIN
        panel.offset_top = -PANEL_SIZE.y - EDGE_MARGIN
        panel.offset_bottom = -EDGE_MARGIN
