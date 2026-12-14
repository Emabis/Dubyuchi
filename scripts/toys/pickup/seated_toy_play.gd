extends Node
## Toy-only animation adapter on the existing floor-sitting state and live mesh.
## No replacement body, clothing frames, sitting pose, or player locks are created.
signal phase_changed
const IDLE := &"idle"
const ENTERING := &"sitting_down"
const PLAYING := &"playing"
const LEAVING := &"standing_up"
@export var cycle_seconds := 2.8
var service: Node
var actor: Node2D
var sitting: Node
var phase: StringName = IDLE
var anchor: Marker2D
var elapsed := 0.0
var _item: Area2D
var _owns_sitting := false
var _mesh: Polygon2D
var _rest_points := PackedVector2Array()


func _ready() -> void:
    actor = service.actor
    sitting = actor.get_node("SittingState")
    anchor = Marker2D.new()
    anchor.name = "ToyPlayAnchor"
    actor.add_child(anchor)


func begin(item: Area2D) -> bool:
    if phase != IDLE or not sitting.can_enter():
        return false
    if not sitting.enter(null):
        return false
    _owns_sitting = true
    _item = item
    elapsed = 0
    _set_phase(ENTERING)
    return true


func is_playing() -> bool:
    return (
        phase == PLAYING
        and _owns_sitting
        and sitting.active
        and not sitting.transitioning
        and is_instance_valid(_mesh)
        and _mesh.is_visible_in_tree()
    )


func request_stop() -> void:
    if phase == IDLE or phase == LEAVING:
        return
    _restore_mesh()
    _set_phase(LEAVING)
    _try_leave()


func _try_leave() -> void:
    # A stop during sit-down waits for that short transition; it never starts play.
    if _owns_sitting and sitting.active and not sitting.transitioning:
        sitting.leave()


func _set_phase(next: StringName) -> void:
    if next == phase:
        return
    phase = next
    phase_changed.emit()


func _process(delta: float) -> void:
    if phase == IDLE or not actor.get_node("CharacterNeeds").is_simulating():
        return
    if not sitting.active:
        if service.active_item != null:
            service.stop_play()
        _finish_session()
        return
    if phase == ENTERING:
        if sitting.transitioning:
            return
        _mesh = sitting.appearance.visual.mesh_node
        _rest_points = _mesh.polygon.duplicate()
        _set_phase(PLAYING)
        _item.sprite.show()
        apply_pose(0)
    elif phase == PLAYING:
        if sitting.transitioning:
            service.stop_play()
            return
        elapsed += delta
        apply_pose(elapsed)
    elif phase == LEAVING:
        _try_leave()


func apply_pose(seconds: float) -> void:
    if not is_playing() or not is_instance_valid(_item):
        return
    var angle := TAU * seconds / maxf(0.5, cycle_seconds)
    var wave := sin(angle)
    var lift := (1.0 - cos(angle)) * 0.5
    var motion := toy_motion(String(_item.definition.id), angle)
    var points := _rest_points.duplicate()
    # Source-space weights keep all leg/foot vertices and the waist anchored.
    # Head/hair translate together; arm regions include the currently worn sleeves.
    for i in points.size():
        var uv := _mesh.uv[i]
        if uv.y >= 60:
            continue
        var upper_weight := clampf((60.0 - uv.y) / 20.0, 0.0, 1.0)
        var sway := Vector2(wave * 0.7, lift * 0.65) * upper_weight
        var arm_y := 0.0
        if uv.y > 40:
            arm_y = clampf((uv.y - 40.0) / 10.0, 0.0, 1.0) * clampf((60.0 - uv.y) / 5.0, 0.0, 1.0)
        var arm_side := clampf((absf(uv.x - 48.0) - 5.0) / 7.0, 0.0, 1.0)
        var reach := arm_y * arm_side
        sway.x -= signf(uv.x - 48.0) * (1.0 + lift) * reach
        sway.y -= (0.5 + lift * 1.5) * reach
        points[i] = (_rest_points[i] + sway).round()
    _mesh.polygon = points
    # Anchor lives on the same actor, in the approved seated appearance coordinates.
    anchor.position = (sitting.appearance.position + motion.position).round()
    # The original toy node stays in the world tree; its one sprite follows the anchor.
    _item.global_position = anchor.global_position - _item.sprite.position
    _item.sprite.rotation = motion.rotation


static func toy_motion(id: String, angle: float) -> Dictionary:
    var wave := sin(angle)
    var lift := (1.0 - cos(angle)) * 0.5
    var at := Vector2(48, 58)
    var tilt := 0.0
    match id:
        "teddy":
            at = Vector2(48, 58 - lift * 4)
            tilt = wave * 0.05
        "car":
            at = Vector2(48 + sin(angle * 2) * 1.5, 63 + wave * 3)
            tilt = sin(angle * 2) * 0.04
        "dinosaur":
            at = Vector2(48 + wave * 1.5, 60 - lift * 2 - absf(sin(angle * 2)))
            tilt = sin(angle * 2) * 0.06
        "ball":
            at = Vector2(48 + wave * 3, 62 + sin(angle * 2))
            tilt = wave * 0.18
        "airplane":
            at = Vector2(48 + wave * 4, 54 - lift * 3)
            tilt = wave * 0.12
    return {"position": at, "rotation": tilt}


func _restore_mesh() -> void:
    if is_instance_valid(_mesh) and not _rest_points.is_empty():
        _mesh.polygon = _rest_points.duplicate()
    _mesh = null
    _rest_points.clear()


func _finish_session() -> void:
    _restore_mesh()
    _owns_sitting = false
    _item = null
    anchor.position = Vector2.ZERO
    _set_phase(IDLE)


func abort_immediate() -> void:
    # Used only for room teardown or a modal minigame interruption. Reuse the
    # sitting state's own cleanup so the original live layers return to their parents.
    _restore_mesh()
    if _owns_sitting and sitting.active and sitting.context == "floor":
        if is_instance_valid(sitting.tween):
            sitting.tween.kill()
        if not service.hud.visible:
            for control in sitting.hidden_controls:
                sitting.hidden_controls[control] = false
        actor.global_position = sitting.standing_anchor
        sitting._finish()
    _finish_session()


func _exit_tree() -> void:
    if _owns_sitting:
        abort_immediate()


func _notification(what: int) -> void:
    if what == NOTIFICATION_PREDELETE and is_instance_valid(anchor):
        anchor.queue_free()
