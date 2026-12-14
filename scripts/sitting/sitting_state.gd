extends Node
signal potty_use_completed(actor: Node)
## One toddler state for floor, high chair and potty. Moves the current
## actor's existing visuals into a live viewport; never instantiates a body.
const Appearance = preload("res://scripts/sitting/seated_appearance.gd")
var active := false
var transitioning := false
var context := "floor"
var furniture: Node2D
var actor: CharacterBody2D
var viewport: SubViewport
var appearance: Node2D
var original_parents: Dictionary = {}
var hidden_controls: Dictionary = {}
var detector_mode: int
var collision_disabled: bool
var floor_origin := Vector2.ZERO
var standing_anchor := Vector2.ZERO
var sitting_anchor := Vector2.ZERO
var tween: Tween
var prompt_panel: Control
var prompt_position := Vector2.ZERO


func _ready():
    actor = get_parent()


func _input(event: InputEvent):
    if event is InputEventKey and event.echo:
        return
    if active:
        if (
            not transitioning
            and (
                (context == "floor" and event.is_action_pressed("sit_floor"))
                or (context != "floor" and event.is_action_pressed("interact"))
            )
        ):
            leave()
        if event is InputEventKey or event is InputEventMouseButton:
            get_viewport().set_input_as_handled()
    elif event.is_action_pressed("sit_floor"):
        if enter(null):
            get_viewport().set_input_as_handled()


func can_enter() -> bool:
    return (
        not active
        and actor.uses_toddler_movement
        and actor.can_start_toddler_interaction()
        and not actor.is_fallen
        and not actor.is_external_interaction_locked()
        and not actor._hood_transition_active
        and actor.movement_enabled
    )


func enter(seat: Node2D) -> bool:
    if not can_enter():
        return false
    active = true
    transitioning = true
    furniture = seat
    context = "floor" if seat == null else seat.seat_context
    floor_origin = actor.global_position
    actor.begin_external_interaction()
    collision_disabled = actor.body_collision.disabled
    actor.body_collision.set_deferred("disabled", true)
    var detector = actor.get_node("InteractionDetector")
    detector_mode = detector.process_mode
    detector.process_mode = Node.PROCESS_MODE_DISABLED
    _set_animation("idle")
    viewport = SubViewport.new()
    viewport.size = Vector2i(96, 96)
    viewport.transparent_bg = true
    viewport.world_2d = World2D.new()
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    viewport.canvas_item_default_texture_filter = (
        Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
    )
    add_child(viewport)
    var origin = Node2D.new()
    origin.position = Vector2(48, 48)
    viewport.add_child(origin)
    for node in [actor.skeleton, actor.toddler_body_animation, actor.clothing_equipment]:
        original_parents[node] = node.get_parent()
        node.reparent(origin, false)
    appearance = Appearance.new()
    actor.add_child(appearance)
    appearance.position = Vector2(-48, -48)
    appearance.configure(viewport.get_texture())
    appearance.z_index = 0
    var room = get_tree().current_scene
    prompt_panel = room.get_node_or_null("Interface/InteractionUI/PromptPanel")
    if prompt_panel != null:
        prompt_position = prompt_panel.position
        prompt_panel.position.y = 110.0
    for path in ["Interface/FurnitureControls", "Interface/DebugPanel"]:
        var control = room.get_node_or_null(path)
        if control != null:
            hidden_controls[control] = control.visible
            control.hide()
    if seat == null:
        standing_anchor = floor_origin
        sitting_anchor = floor_origin + Vector2(0, 7) * actor.global_scale
    else:
        seat.occupant = actor
        standing_anchor = seat.get_node("StandingAnchor").global_position
        sitting_anchor = seat.get_node("SittingAnchor").global_position
    _update_prompt()
    _start_enter()
    return true


func _start_enter():
    if context != "floor":
        _set_animation("walk")
        tween = create_tween()
        (
            tween
            . tween_property(
                actor,
                "global_position",
                standing_anchor,
                clampf(actor.global_position.distance_to(standing_anchor) / 160.0, 0.25, 0.8)
            )
            . set_trans(Tween.TRANS_SINE)
            . set_ease(Tween.EASE_IN_OUT)
        )
        await tween.finished
    _set_animation("idle")
    var seconds = 1.8 if context == "potty" else 0.75
    tween = create_tween()
    tween.tween_method(_lower, 0.0, 1.0, seconds)
    await tween.finished
    transitioning = false
    _update_prompt()


func _smooth(value: float) -> float:
    var u = clampf(value, 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


func _lower(t: float):
    var amount = _smooth(t)
    actor.global_position = standing_anchor.lerp(sitting_anchor, amount)
    appearance.set_pose_amount(amount)
    appearance.set_privacy_amount(_smooth((t - 0.1666667) / 0.25) if context == "potty" else 0.0)


func leave():
    if not active or transitioning:
        return
    transitioning = true
    _update_prompt()
    if context == "potty" and is_instance_valid(furniture):
        furniture.set_contents_state(furniture.contents_state | furniture.use_result)
        if furniture.use_result != 0:
            potty_use_completed.emit(actor)
    tween = create_tween()
    tween.tween_method(_rise, 0.0, 1.0, 1.8 if context == "potty" else 0.75)
    await tween.finished
    if is_instance_valid(furniture):
        _set_animation("walk")
        tween = create_tween()
        (
            tween
            . tween_property(
                actor, "global_position", furniture.get_node("ExitAnchor").global_position, 0.65
            )
            . set_trans(Tween.TRANS_SINE)
            . set_ease(Tween.EASE_IN_OUT)
        )
        await tween.finished
    _finish()


func _rise(t: float):
    var amount = 1.0 - _smooth(t)
    actor.global_position = standing_anchor.lerp(sitting_anchor, amount)
    appearance.set_pose_amount(amount)
    appearance.set_privacy_amount(1.0 - _smooth((t - 0.72) / 0.28) if context == "potty" else 0.0)


func _set_animation(name_: String):
    actor.toddler_body_animation.play(name_)
    actor._apply_current_toddler_head_pose()
    actor._sync_diaper_animation()


func prompt_text() -> String:
    if transitioning:
        return (
            "Getting seated…"
            if appearance == null or appearance.pose_amount < 0.5
            else "Please wait…"
        )
    if context == "floor":
        return "; — Stand Up"
    return "E — Get Down" if context == "high_chair" else "E — Finish / Get Off Potty"


func _update_prompt():
    var detector = actor.get_node("InteractionDetector")
    var options: Array[Dictionary] = []
    if not active:
        options = detector.get_current_interactions()
    detector.interactions_changed.emit(null if active else detector.get_current_target(), options)


func _finish():
    _set_animation("idle")
    for node in original_parents:
        if is_instance_valid(node) and is_instance_valid(original_parents[node]):
            node.reparent(original_parents[node], false)
    original_parents.clear()
    appearance.queue_free()
    viewport.queue_free()
    appearance = null
    if is_instance_valid(furniture):
        furniture.occupant = null
        furniture.notify_interactions_changed()
    furniture = null
    for control in hidden_controls:
        if is_instance_valid(control):
            control.visible = hidden_controls[control]
    hidden_controls.clear()
    if is_instance_valid(prompt_panel):
        prompt_panel.position = prompt_position
    actor.body_collision.set_deferred("disabled", collision_disabled)
    active = false
    transitioning = false
    actor.end_external_interaction()
    actor.get_node("InteractionDetector").process_mode = detector_mode
    actor.get_node("InteractionDetector")._refresh_target()
    _update_prompt()
