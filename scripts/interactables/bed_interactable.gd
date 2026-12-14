extends Interactable
class_name BedInteractable

signal bed_state_changed(bed: BedInteractable, old_state: String, new_state: String)
signal bed_variant_changed(
    bed: BedInteractable, frame_variant: String, pillow_variant: String, blanket_variant: String
)
signal bed_animation_phase_changed(bed: BedInteractable, phase: String)

const STATE_CLEAN := "clean"
const STATE_MESSY := "messy"
const ANIMATION_IDLE := "idle"
const ANIMATION_ENTERING := "entering"
const ANIMATION_SLEEPING := "sleeping"
const ANIMATION_EXITING := "exiting"
const BED_ASSET_ROOT := "res://assets/furniture/toddler_bed_approved"
const SLEEP_COVERAGE_SHADER := preload("res://shaders/sleep_blanket_coverage.gdshader")

const FRAME_VARIANTS: Array[String] = ["cream", "light_wood", "dark_wood", "white", "pink", "gray"]
const PILLOW_VARIANTS: Array[String] = ["white", "cream", "green", "blue", "pink", "patterned"]
const BLANKET_VARIANTS: Array[String] = [
    "cream", "blue", "green", "pink", "red", "stars", "dots", "plain"
]

const HEAD_POSITIONS: Array[Vector2] = [
    Vector2(130, -78),
    Vector2(122, -86),
    Vector2(73, -104),
    Vector2(34, -116),
    Vector2(5, -82),
    Vector2(0, -74),
    Vector2(0, -74),
    Vector2(0, -74),
]
const HEAD_ROTATIONS: Array[float] = [0.0, 0.18, 0.30, 0.18, 0.08, 0.0, 0.0, 0.0]

@export_enum("toddler", "standard", "large") var size_class: String = "toddler"
@export var display_scale: Vector2 = Vector2.ONE
@export var collision_size: Vector2 = Vector2(168.0, 330.0)
@export var interaction_position: Vector2 = Vector2(132.0, 72.0)
@export var sleep_position: Vector2 = Vector2.ZERO
@export_enum("clean", "messy") var initial_bed_state: String = STATE_CLEAN
@export_enum("cream", "light_wood", "dark_wood", "white", "pink", "gray")
var frame_variant: String = "cream"
@export_enum("white", "cream", "green", "blue", "pink", "patterned")
var pillow_variant: String = "white"
@export_enum("cream", "blue", "green", "pink", "red", "stars", "dots", "plain")
var blanket_variant: String = "cream"
@export_range(0.04, 0.5, 0.01) var animation_frame_seconds: float = 0.13

@onready var bed_base: Sprite2D = $BedBase
@onready var pillow: Sprite2D = $Pillow
@onready var blanket_back: Sprite2D = $BlanketBack
@onready var blanket_front: Sprite2D = $BlanketFront
@onready var occupant_rig: Node2D = $OccupantRig
@onready var body_animation: AnimatedSprite2D = $OccupantRig/SharedHeadlessBodyAnimation
@onready var head_attachment: Node2D = $OccupantRig/HeadAttachment
@onready var fallback_human_head: Sprite2D = $OccupantRig/HeadAttachment/HumanHead
@onready var fallback_elf_head: Sprite2D = $OccupantRig/HeadAttachment/ElfHead
@onready var interaction_shape: CollisionShape2D = $InteractionCollision
@onready var solid_shape: CollisionShape2D = $SolidBody/CollisionShape2D
@onready var interaction_marker: Marker2D = $InteractionPosition
@onready var sleep_marker: Marker2D = $SleepPosition

var bed_state: String = STATE_CLEAN
var animation_phase: String = ANIMATION_IDLE
var _blanket_frame: int = 0
var _occupant: Node = null
var _occupant_resume_position: Vector2 = Vector2.ZERO
var _occupant_uses_live_visuals: bool = false
var _entry_head_offset: Vector2 = Vector2.ZERO
var _sleep_blanket_materials: Dictionary = {}
var _wake_ready_msec: int = 0
var _sequence_id: int = 0


func _ready() -> void:
    super._ready()
    _apply_configuration()
    _hide_preview_body()
    set_variants(frame_variant, pillow_variant, blanket_variant, false)
    set_bed_state(initial_bed_state, false)
    _set_animation_phase(ANIMATION_IDLE)


func can_interact(actor: Node) -> bool:
    return super.can_interact(actor) and not is_occupied() and animation_phase == ANIMATION_IDLE


func is_occupied() -> bool:
    return _occupant != null and is_instance_valid(_occupant)


func get_animation_phase() -> String:
    return animation_phase


func get_interaction_anchor_global_position(_actor: Node) -> Vector2:
    return interaction_marker.global_position


func get_sleep_global_position() -> Vector2:
    return sleep_marker.global_position


func get_bed_state() -> String:
    return bed_state


func get_variant_configuration() -> Dictionary:
    return {
        "frame_variant": frame_variant,
        "pillow_variant": pillow_variant,
        "blanket_variant": blanket_variant,
    }


func set_variants(
    new_frame: String, new_pillow: String, new_blanket: String, announce: bool = true
) -> void:
    frame_variant = _validated_variant(new_frame, FRAME_VARIANTS, "cream")
    pillow_variant = _validated_variant(new_pillow, PILLOW_VARIANTS, "white")
    blanket_variant = _validated_variant(new_blanket, BLANKET_VARIANTS, "cream")
    bed_base.texture = load(BED_ASSET_ROOT + "/base/bed_base_%s.png" % frame_variant) as Texture2D
    pillow.texture = load(BED_ASSET_ROOT + "/pillows/pillow_%s.png" % pillow_variant) as Texture2D
    _refresh_blanket_texture()
    persistent_state["frame_variant"] = frame_variant
    persistent_state["pillow_variant"] = pillow_variant
    persistent_state["blanket_variant"] = blanket_variant
    if announce:
        bed_variant_changed.emit(self, frame_variant, pillow_variant, blanket_variant)


func cycle_frame_variant(direction: int = 1) -> void:
    set_variants(
        _cycle_value(frame_variant, FRAME_VARIANTS, direction), pillow_variant, blanket_variant
    )


func cycle_pillow_variant(direction: int = 1) -> void:
    set_variants(
        frame_variant, _cycle_value(pillow_variant, PILLOW_VARIANTS, direction), blanket_variant
    )


func cycle_blanket_variant(direction: int = 1) -> void:
    set_variants(
        frame_variant, pillow_variant, _cycle_value(blanket_variant, BLANKET_VARIANTS, direction)
    )


func set_bed_state(new_state: String, announce: bool = true) -> void:
    var normalized := new_state.to_lower()
    if normalized != STATE_CLEAN and normalized != STATE_MESSY:
        push_warning("Invalid bed state '%s'; using clean." % new_state)
        normalized = STATE_CLEAN
    var old_state := bed_state
    bed_state = normalized
    _blanket_frame = 0 if bed_state == STATE_CLEAN else 3
    persistent_state["bed_state"] = bed_state
    persistent_state["size_class"] = size_class
    _refresh_blanket_texture()
    if old_state != bed_state:
        if debug_enabled:
            print("[Bed] ", object_id, ": ", old_state, " -> ", bed_state)
        if announce:
            bed_state_changed.emit(self, old_state, bed_state)
        notify_interactions_changed()


func preview_clean_to_messy() -> void:
    if is_occupied() or animation_phase != ANIMATION_IDLE:
        return
    _sequence_id += 1
    var sequence := _sequence_id
    _set_animation_phase("blanket_preview")
    _play_blanket_frames([0, 1, 2, 3], sequence)


func get_persistent_state() -> Dictionary:
    var state := super.get_persistent_state()
    state.merge(get_variant_configuration(), true)
    state["bed_state"] = bed_state
    state["size_class"] = size_class
    return state


func apply_persistent_state(state: Dictionary) -> void:
    super.apply_persistent_state(state)
    set_variants(
        String(state.get("frame_variant", frame_variant)),
        String(state.get("pillow_variant", pillow_variant)),
        String(state.get("blanket_variant", blanket_variant)),
        false
    )
    set_bed_state(String(state.get("bed_state", STATE_CLEAN)))


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    var actions: Array[Dictionary] = [
        make_interaction(&"sleep", "Sleep", "Sleep", 0, {"resulting_bed_state": STATE_MESSY})
    ]
    if bed_state == STATE_MESSY:
        actions.append(
            make_interaction(
                &"make_bed", "Make Bed", "Make Bed", 10, {"required_bed_state": STATE_MESSY}
            )
        )
    return actions


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    match action_id:
        &"sleep":
            return _begin_sleep(actor)
        &"make_bed":
            if bed_state != STATE_MESSY or is_occupied():
                return false
            _sequence_id += 1
            var sequence := _sequence_id
            _set_animation_phase("making_bed")
            _play_blanket_frames([3, 2, 1, 0], sequence)
            return true
        _:
            return false


func wake_occupant() -> void:
    if not is_occupied() or animation_phase != ANIMATION_SLEEPING:
        return
    if Time.get_ticks_msec() < _wake_ready_msec:
        return
    _sequence_id += 1
    var sequence := _sequence_id
    _set_animation_phase(ANIMATION_EXITING)
    _run_exit_sequence(sequence)


func _begin_sleep(actor: Node) -> bool:
    if actor == null or is_occupied() or animation_phase != ANIMATION_IDLE:
        return false
    # A missing integration must fail visibly, never display the white demo
    # body with the player's head attached to it.
    for method: StringName in [
        &"begin_bed_animation",
        &"apply_bed_animation_frame",
        &"end_bed_animation",
        &"get_bed_animation_anchor_global_position",
    ]:
        if not actor.has_method(method):
            push_error("BED SLEEP BLOCKED: actor is missing %s." % method)
            return false
    _occupant = actor
    _occupant_resume_position = actor.global_position
    if not _prepare_occupant(actor):
        _occupant = null
        return false
    _wake_ready_msec = Time.get_ticks_msec() + 500
    solid_shape.set_deferred("disabled", true)
    _sequence_id += 1
    var sequence := _sequence_id
    _set_animation_phase(ANIMATION_ENTERING)
    if debug_enabled:
        print("[Bed] Enter animation started on ", object_id)
    _run_enter_sequence(sequence)
    return true


func _prepare_occupant(actor: Node) -> bool:
    var neck_global: Vector2 = actor.call(&"get_bed_animation_anchor_global_position")
    _entry_head_offset = occupant_rig.to_local(neck_global) - HEAD_POSITIONS[0]
    head_attachment.position = HEAD_POSITIONS[0] + _entry_head_offset
    head_attachment.rotation = HEAD_ROTATIONS[0]
    _occupant_uses_live_visuals = bool(actor.call(&"begin_bed_animation", head_attachment))
    if not _occupant_uses_live_visuals:
        push_error("BED SLEEP BLOCKED: actor could not attach its visual layers.")
        return false
    if actor.has_signal("rest_wake_requested"):
        var wake_callback := Callable(self, &"wake_occupant")
        if not actor.is_connected(&"rest_wake_requested", wake_callback):
            actor.connect(&"rest_wake_requested", wake_callback)
    fallback_human_head.visible = false
    fallback_elf_head.visible = false
    occupant_rig.visible = true
    body_animation.visible = false
    return true


func _finish_occupant(actor: Node) -> void:
    if actor == null or not is_instance_valid(actor):
        return
    if _occupant_uses_live_visuals and actor.has_method(&"end_bed_animation"):
        actor.call(&"end_bed_animation", _occupant_resume_position)
    elif actor.has_method(&"end_external_interaction"):
        actor.call(&"end_external_interaction")
    actor.global_position = _occupant_resume_position


func _run_enter_sequence(sequence: int) -> void:
    for frame_index in range(8):
        if sequence != _sequence_id or not is_occupied():
            return
        _apply_body_frame(frame_index)
        _set_blanket_frame(mini(frame_index >> 1, 3))
        await get_tree().create_timer(animation_frame_seconds).timeout
    if sequence != _sequence_id or not is_occupied():
        return
    set_bed_state(STATE_MESSY)
    _set_animation_phase(ANIMATION_SLEEPING)
    _wake_ready_msec = Time.get_ticks_msec() + 250
    notify_interactions_changed()
    if debug_enabled:
        print("[Bed] Toddler sleeping on ", object_id)


func _run_exit_sequence(sequence: int) -> void:
    for frame_index in range(7, -1, -1):
        if sequence != _sequence_id or not is_occupied():
            return
        _apply_body_frame(frame_index)
        _set_blanket_frame(3)
        await get_tree().create_timer(animation_frame_seconds).timeout
    if sequence != _sequence_id or not is_occupied():
        return
    var actor := _occupant
    _disconnect_wake_signal(actor)
    _finish_occupant(actor)
    _occupant = null
    _occupant_uses_live_visuals = false
    occupant_rig.visible = false
    body_animation.visible = false
    fallback_human_head.visible = false
    fallback_elf_head.visible = false
    solid_shape.set_deferred("disabled", false)
    set_bed_state(STATE_MESSY)
    _set_animation_phase(ANIMATION_IDLE)
    notify_interactions_changed()
    if debug_enabled:
        print("[Bed] Exit animation finished; blanket remains messy on ", object_id)


func _play_blanket_frames(frames: Array[int], sequence: int) -> void:
    for frame_index in frames:
        if sequence != _sequence_id:
            return
        _set_blanket_frame(frame_index)
        await get_tree().create_timer(animation_frame_seconds).timeout
    if sequence != _sequence_id:
        return
    var final_state := STATE_CLEAN if frames.back() == 0 else STATE_MESSY
    set_bed_state(final_state)
    _set_animation_phase(ANIMATION_IDLE)


func _disconnect_wake_signal(actor: Node) -> void:
    if actor == null or not is_instance_valid(actor):
        return
    if actor.has_signal(&"rest_wake_requested"):
        var wake_callback := Callable(self, &"wake_occupant")
        if actor.is_connected(&"rest_wake_requested", wake_callback):
            actor.disconnect(&"rest_wake_requested", wake_callback)


func _apply_configuration() -> void:
    for visual in [bed_base, pillow, blanket_back, blanket_front]:
        visual.scale = display_scale
        visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    occupant_rig.scale = display_scale
    interaction_marker.position = interaction_position
    sleep_marker.position = sleep_position
    var area_rectangle := interaction_shape.shape as RectangleShape2D
    if area_rectangle != null:
        area_rectangle.size = collision_size
    var solid_rectangle := solid_shape.shape as RectangleShape2D
    if solid_rectangle != null:
        solid_rectangle.size = collision_size * Vector2(0.88, 0.94)


func _hide_preview_body() -> void:
    # Keep the source artwork in the project, but never use it as an actor.
    body_animation.visible = false
    occupant_rig.visible = false
    fallback_human_head.visible = false
    fallback_elf_head.visible = false


func _apply_body_frame(frame_index: int) -> void:
    head_attachment.position = (
        HEAD_POSITIONS[frame_index] + (_entry_head_offset * (1.0 - float(frame_index) / 7.0))
    )
    head_attachment.rotation = HEAD_ROTATIONS[frame_index]
    if is_occupied() and _occupant_uses_live_visuals:
        _occupant.call(&"apply_bed_animation_frame", frame_index)


func _set_blanket_frame(frame_index: int) -> void:
    _blanket_frame = clampi(frame_index, 0, 3)
    _refresh_blanket_texture()


func _refresh_blanket_texture() -> void:
    if blanket_front == null or blanket_variant.is_empty():
        return
    var texture_path := (
        BED_ASSET_ROOT
        + "/blankets/%s/blanket_%s_%d.png" % [blanket_variant, blanket_variant, _blanket_frame]
    )
    blanket_front.texture = load(texture_path) as Texture2D
    blanket_back.texture = (
        load(BED_ASSET_ROOT + "/blankets/%s/blanket_%s_0.png" % [blanket_variant, blanket_variant])
        as Texture2D
    )
    blanket_back.visible = false
    _update_sleep_blanket_coverage()


func _update_sleep_blanket_coverage() -> void:
    # Only the final sleeping state extends the existing front blanket.
    # Entry, exit, empty-bed artwork and actor transforms are untouched.
    if animation_phase != ANIMATION_SLEEPING:
        blanket_front.material = null
        return
    var texture := blanket_front.texture
    var key := texture.resource_path
    if not _sleep_blanket_materials.has(key):
        var source := texture.get_image()
        var width := source.get_width()
        var height := source.get_height()
        var edges := Image.create(width, 1, false, Image.FORMAT_RGBAF)
        for x in range(width):
            var top := -1
            var bottom := -1
            for y in range(height):
                if source.get_pixel(x, y).a >= 0.99:
                    if top < 0:
                        top = y
                    bottom = y
            if top >= 0 and bottom > top:
                edges.set_pixel(
                    x,
                    0,
                    Color((float(top) + 0.5) / height, (float(bottom) + 0.5) / height, 1.0, 1.0)
                )
        var coverage := ShaderMaterial.new()
        coverage.shader = SLEEP_COVERAGE_SHADER
        coverage.set_shader_parameter("column_edges", ImageTexture.create_from_image(edges))
        _sleep_blanket_materials[key] = coverage
    var material := _sleep_blanket_materials[key] as ShaderMaterial
    var neck_local := blanket_front.to_local(head_attachment.global_position)
    material.set_shader_parameter(
        "neck_y", (neck_local.y - 4.0 + texture.get_height() * 0.5) / texture.get_height()
    )
    blanket_front.material = material


func _set_animation_phase(new_phase: String) -> void:
    animation_phase = new_phase
    if is_occupied() and _occupant.has_method(&"set_bed_sleeping"):
        _occupant.call(&"set_bed_sleeping", new_phase == ANIMATION_SLEEPING)
    _update_sleep_blanket_coverage()
    bed_animation_phase_changed.emit(self, animation_phase)


func _validated_variant(value: String, choices: Array[String], fallback: String) -> String:
    return value if choices.has(value) else fallback


func _cycle_value(value: String, choices: Array[String], direction: int) -> String:
    var index := choices.find(value)
    if index < 0:
        index = 0
    return choices[posmod(index + direction, choices.size())]
