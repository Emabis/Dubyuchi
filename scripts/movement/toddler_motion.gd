extends RefCounted
## Called only by the existing player's _physics_process: no competing controller.
## Every actor in this mode is TODDLER. No age reads, age tables or synthetic ages.
signal state_changed(previous: StringName, current: StringName)
signal fall_check_performed(event: StringName, probability: float, fell: bool)

const Visuals = preload("res://scripts/movement/toddler_visual_frames.gd")
const GROUNDED_STATES := [&"IDLE", &"WALK", &"RUN"]
const FALL_STATES := [&"STUMBLE", &"FALL", &"FALLEN", &"GET_UP"]
const TURN_MINIMUM_RUN_SECONDS := 0.75
const SHARP_TURN_DOT := -0.35
const EVENT_RISK_MULTIPLIER := 1.5
const PREPARE_SECONDS := 0.16
const LANDING_SECONDS := 0.14
const RECOVER_SECONDS := 0.12
const FALL_FRAME_SECONDS := 0.14
const GET_UP_FRAME_SECONDS := 0.18

var actor: CharacterBody2D
var state: StringName = &"IDLE"
var last_fall_event: StringName = &""
var eligible_check_count := 0
var cooldown_remaining := 0.0
var continuous_run_seconds := 0.0
var height := 0.0  # native visual pixels above the top-down ground plane
var vertical_velocity := 0.0
var fall_probability_modifier: Callable
## Optional future adapter: (base_probability, event) -> adjusted probability.
## Motor skill, balance, fitness, stamina, Energy or future age support can be
## connected externally. An unset adapter leaves the single toddler default alone.

var _jump_requested := false
var _jump_stage: StringName = &""
var _stage_time := 0.0
var _last_run_direction := Vector2.ZERO
var _launch_direction := Vector2.ZERO
var _launch_was_running := false
var _awkward_landing := false
var _visual_offset := Vector2.ZERO


func setup(player: CharacterBody2D) -> void:
    actor = player
    _ensure_action(&"run", KEY_SHIFT)
    _ensure_action(&"jump", KEY_J)
    _ensure_floor_keyboard_binding()
    Visuals.prepare_actor(actor)
    _show(&"phase1_stand", 0)


func _ensure_action(action: StringName, key: Key) -> void:
    # Explicit project/user mappings always win, including intentionally empty ones.
    if InputMap.has_action(action):
        return
    InputMap.add_action(action)
    var event := InputEventKey.new()
    event.physical_keycode = key
    InputMap.action_add_event(action, event)


func _ensure_floor_keyboard_binding() -> void:
    # The supplied floor-sit event is scoped to device 16. Preserve that mapping
    # and its exact key/modifiers, while accepting the normal keyboard as well.
    # No key is reassigned and project.godot is not rewritten.
    if not InputMap.has_action(&"sit_floor"):
        return
    for binding in InputMap.action_get_events(&"sit_floor"):
        if binding is InputEventKey and binding.device > 0:
            var keyboard: InputEventKey = binding.duplicate()
            keyboard.device = -1
            if not InputMap.action_has_event(&"sit_floor", keyboard):
                InputMap.action_add_event(&"sit_floor", keyboard)


func can_start_interaction() -> bool:
    return GROUNDED_STATES.has(state) and not _blocked() and not actor.is_fallen


func request_jump() -> bool:
    if not can_start_interaction():
        return false
    _jump_requested = true
    return true


func _blocked() -> bool:
    return (
        not actor.movement_enabled
        or actor._hood_transition_active
        or actor._external_interaction_lock_count > 0
        or actor._is_resting
        or actor._bed_animation_active
        or _sitting()
    )


func _sitting() -> bool:
    return actor.has_node("SittingState") and actor.get_node("SittingState").active


func suspend_for_interaction() -> void:
    _jump_requested = false
    continuous_run_seconds = 0.0
    _last_run_direction = Vector2.ZERO
    height = 0.0
    vertical_velocity = 0.0
    _set_visual_offset(Vector2.ZERO)
    # An external scripted lock may interrupt movement; it cannot leave stale fall
    # timers, a lifted visual root or an input queued for the moment it unlocks.
    actor.is_fallen = false
    _set_state(&"SITTING" if _sitting() else &"INTERACTION_LOCKED")


func step(delta: float, direction: Vector2, run_held: bool) -> void:
    cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
    if _blocked():
        suspend_for_interaction()
        actor.velocity = Vector2.ZERO
        if _sitting():
            return
        if actor._bed_animation_active or actor._hood_transition_active:
            actor.move_and_slide()
            return
        if actor._is_resting:
            actor._keep_sleep_pose()
        else:
            actor._reset_pose(delta)
        actor.move_and_slide()
        return
    if state == &"SITTING" or state == &"INTERACTION_LOCKED":
        _set_state(&"IDLE")
    if FALL_STATES.has(state):
        _step_fall(delta)
        return
    if state == &"JUMP":
        _step_jump(delta, direction, run_held)
        return
    if _jump_requested:
        _jump_requested = false
        _launch_direction = direction
        _launch_was_running = run_held and not direction.is_zero_approx()
        _awkward_landing = false
        _jump_stage = &"PREPARE"
        _stage_time = 0.0
        continuous_run_seconds = 0.0
        _last_run_direction = Vector2.ZERO
        _set_state(&"JUMP")
        _step_jump(delta, direction, run_held)
        return
    _step_ground(delta, direction, run_held)


func _move(direction: Vector2, run_held: bool) -> void:
    actor.velocity = (
        direction * actor.current_speed * (actor.toddler_run_speed_multiplier if run_held else 1.0)
    )
    actor.move_and_slide()


func _step_ground(delta: float, direction: Vector2, run_held: bool) -> void:
    _move(direction, run_held)
    var moving: bool = (
        actor.velocity.length_squared() > 1.0
        and actor.get_position_delta().length_squared() > 0.000001
    )
    var running := moving and run_held
    if not moving:
        _set_state(&"IDLE")
        _show(&"phase1_stand", 0)
    elif running:
        _set_state(&"RUN")
        actor.toddler_body_animation.play(&"phase1_run")
    else:
        _set_state(&"WALK")
        actor.toddler_body_animation.play(&"walk")
    if running:
        var sharp_turn := (
            continuous_run_seconds >= TURN_MINIMUM_RUN_SECONDS
            and not _last_run_direction.is_zero_approx()
            and _last_run_direction.dot(direction) < SHARP_TURN_DOT
        )
        continuous_run_seconds += delta
        _last_run_direction = direction
        if sharp_turn and _eligible_fall_check(&"sharp_turn", EVENT_RISK_MULTIPLIER):
            return
        if continuous_run_seconds >= actor.toddler_run_check_interval and cooldown_remaining <= 0.0:
            continuous_run_seconds = 0.0
            _eligible_fall_check(&"continuous_run")
    else:
        continuous_run_seconds = 0.0
        _last_run_direction = Vector2.ZERO


func _eligible_fall_check(event: StringName, risk_multiplier: float = 1.0) -> bool:
    if cooldown_remaining > 0.0 or _blocked() or FALL_STATES.has(state):
        return false
    # This is the ONLY random roll site. It is reached by duration/turn/landing
    # events; ticking the physics clock never rolls a random probability itself.
    cooldown_remaining = actor.toddler_fall_check_cooldown
    eligible_check_count += 1
    var chance: float = actor.toddler_run_fall_chance
    if fall_probability_modifier.is_valid():
        chance = float(fall_probability_modifier.call(chance, event))
    chance = clampf(chance * risk_multiplier, 0.0, 1.0)
    var fell := randf() < chance
    fall_check_performed.emit(event, chance, fell)
    if fell:
        _start_fall(event)
    return fell


func trigger_fall() -> bool:
    # Keeps the existing explicit F test-room action; there is no forced-fall mode
    # or preview probability embedded in production code.
    if not can_start_interaction():
        return false
    _start_fall(&"manual_test")
    return true


func _start_fall(event: StringName) -> void:
    last_fall_event = event
    actor.is_fallen = true
    actor.velocity = Vector2.ZERO
    _jump_requested = false
    height = 0.0
    vertical_velocity = 0.0
    _set_visual_offset(Vector2.ZERO)
    continuous_run_seconds = 0.0
    _last_run_direction = Vector2.ZERO
    cooldown_remaining = maxf(cooldown_remaining, actor.toddler_fall_check_cooldown)
    _stage_time = 0.0
    _set_state(&"STUMBLE")
    _show(&"fall", 0)


func _step_fall(delta: float) -> void:
    actor.velocity = Vector2.ZERO
    actor.move_and_slide()
    _stage_time += delta
    if state == &"STUMBLE" or state == &"FALL":
        var frame := mini(4, int(_stage_time / FALL_FRAME_SECONDS))
        _show(&"fall", frame)
        if frame >= 2:
            _set_state(&"FALL")
        if _stage_time >= FALL_FRAME_SECONDS * 5:
            _stage_time = 0.0
            _set_state(&"FALLEN")
    elif state == &"FALLEN":
        _show(&"fall", 4)
        if _stage_time >= actor.toddler_fallen_pause:
            _stage_time = 0.0
            _set_state(&"GET_UP")
            _show(&"fall", 3)
    elif state == &"GET_UP":
        # Reuse the original catch/kneel/bend/overstep resources in reverse.
        var index := int(_stage_time / GET_UP_FRAME_SECONDS)
        if index < 4:
            _show(&"fall", 3 - index)
        else:
            actor.is_fallen = false
            _show(&"phase1_stand", 0)
            _set_state(&"IDLE")


func _step_jump(delta: float, direction: Vector2, run_held: bool) -> void:
    _stage_time += delta
    _move(direction, run_held)
    if _jump_stage == &"PREPARE":
        _show(&"phase1_hop", 0)
        if _stage_time >= PREPARE_SECONDS:
            _jump_stage = &"AIR"
            _stage_time = 0.0
            height = 0.0
            vertical_velocity = sqrt(2.0 * actor.toddler_hop_gravity * actor.toddler_hop_height)
    elif _jump_stage == &"AIR":
        # Top-down hop height is separate from world-plane velocity/collision.
        # Exact constant-acceleration integration avoids physics-rate dependence.
        height += vertical_velocity * delta - 0.5 * actor.toddler_hop_gravity * delta * delta
        vertical_velocity -= actor.toddler_hop_gravity * delta
        if actor.get_slide_collision_count() > 0:
            _awkward_landing = true
        if (
            not _launch_direction.is_zero_approx()
            and not direction.is_zero_approx()
            and _launch_direction.dot(direction) < 0.25
        ):
            _awkward_landing = true
        var frame := 1 if _stage_time < 0.08 else 2
        _show(&"phase1_hop", frame)
        # Approved hop art already contains lift: replace that lift with simulated
        # height, rather than doubling it. The approved bend/tuck remains intact.
        _set_visual_offset(
            Vector2(0.0, -maxf(0.0, height) - Visuals.head_offset(&"phase1_hop", frame))
        )
        if height <= 0.0 and vertical_velocity < 0.0:
            height = 0.0
            vertical_velocity = 0.0
            _set_visual_offset(Vector2.ZERO)
            _jump_stage = &"LANDING"
            _stage_time = 0.0
            _show(&"phase1_hop", 3)
    elif _jump_stage == &"LANDING":
        _show(&"phase1_hop", 3)
        if _stage_time >= LANDING_SECONDS:
            # One event after an awkward landing, never one roll per landing frame.
            if _awkward_landing and _eligible_fall_check(&"awkward_landing", EVENT_RISK_MULTIPLIER):
                return
            _jump_stage = &"RECOVER"
            _stage_time = 0.0
    elif _jump_stage == &"RECOVER":
        _show(&"phase1_hop", 4)
        if _stage_time >= RECOVER_SECONDS:
            _jump_stage = &""
            _set_state(&"IDLE")
            # Select the held input immediately, without moving twice this tick.
            if not direction.is_zero_approx():
                _set_state(&"RUN" if run_held else &"WALK")
                actor.toddler_body_animation.play(&"phase1_run" if run_held else &"walk")
            else:
                _show(&"phase1_stand", 0)


func _show(animation: StringName, frame: int) -> void:
    actor.toddler_body_animation.animation = animation
    actor.toddler_body_animation.frame = frame
    actor.toddler_body_animation.pause()
    actor._apply_current_toddler_head_pose()
    actor._sync_diaper_animation()


func _set_visual_offset(offset: Vector2) -> void:
    var change := offset - _visual_offset
    for visual in [actor.skeleton, actor.toddler_body_animation, actor.clothing_equipment]:
        visual.position += change
    _visual_offset = offset
    actor._toddler_visual_offset = offset
    actor._apply_current_toddler_head_pose()


func _set_state(next: StringName) -> void:
    if next == state:
        return
    var previous := state
    state = next
    state_changed.emit(previous, state)
