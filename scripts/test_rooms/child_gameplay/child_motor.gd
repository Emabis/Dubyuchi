extends Node
## Scoped motor attached to the real Child base. Same top-down ground-plane
## approach as ToddlerMotion; vertical hop uses the project's default gravity.
signal state_changed(previous: String, current: String)
@export var profile: Resource = preload("res://resources/movement/child_gameplay.tres")
var actor: CharacterBody2D
var state: String = "IDLE"
var height: float = 0.0
var vertical_velocity: float = 0.0
var ground_speed: float = 0.0
var grounded: bool = true
var gravity: float
var _jump_requested: bool = false
var _phase: float = 0.0
var _keys: Dictionary = {}
var _rest: Dictionary = {}
var _rig_origin: Vector2
var _hair: Node
var pose_frame: int = 0
var _last_gait: String = ""
var _jump_stage: String = ""
var _jump_time: float = 0.0
var _direction: Vector2 = Vector2.RIGHT
var _rest_positions: Dictionary = {}
var pose_name: String = "IDLE"
var leg_stack: Node2D


func _ready() -> void:
	actor = get_parent()
	assert(actor.life_stage == profile.life_stage)
	actor.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	gravity = float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	_rig_origin = actor.rig.position
	_hair = actor.get_node("ChildHair")
	for key in actor.joints:
		_rest[key] = actor.joints[key].rotation
		_rest_positions[key] = actor.joints[key].position
	actor.appearance_changed.connect(_sync_ear_mounts)
	_sync_ear_mounts()
	leg_stack = preload("res://scripts/test_rooms/child_gameplay/child_leg_layer_stack.gd").new(
		actor
	)
	leg_stack.name = "DrawnLegFramesAndFootwear"
	actor.rig.add_child(leg_stack)
	# Keep the existing torso, garment panels, hair and outerwear draw order.
	# Only the lower-limb pieces move into the ordered replacement stack.
	actor.rig.move_child(leg_stack, 0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT]:
		_keys[key] = event.pressed
	if key == KEY_SPACE:
		if event.pressed and not event.echo:
			request_jump()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_keys.clear()
		_jump_requested = false


func request_jump() -> bool:
	if not grounded or _jump_stage != "":
		return false
	_jump_requested = true
	return true


func _physics_process(delta: float) -> void:
	var direction = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var wasd = Vector2(
		float(_keys.get(KEY_D, false)) - float(_keys.get(KEY_A, false)),
		float(_keys.get(KEY_S, false)) - float(_keys.get(KEY_W, false))
	)
	if not wasd.is_zero_approx():
		direction = wasd.normalized()
	var running: bool = (
		bool(_keys.get(KEY_SHIFT, false))
		or (InputMap.has_action("run") and Input.is_action_pressed("run"))
	)
	if InputMap.has_action("jump") and Input.is_action_just_pressed("jump"):
		request_jump()
	if not direction.is_zero_approx():
		_direction = direction
	if _jump_requested and grounded and _jump_stage == "":
		_jump_requested = false
		_jump_stage = "TAKEOFF"
		_jump_time = 0.0
		_last_gait = ""
	if _jump_stage == "TAKEOFF":
		_jump_time += delta
		if _jump_time >= 0.13:
			_jump_stage = "AIR"
			_jump_time = 0.0
			grounded = false
			vertical_velocity = profile.jump_velocity
	elif _jump_stage == "AIR":
		_jump_time += delta
		height -= vertical_velocity * delta + 0.5 * gravity * delta * delta
		vertical_velocity += gravity * delta
		if height <= 0.0 and vertical_velocity > 0.0:
			height = 0.0
			vertical_velocity = 0.0
			grounded = true
			_jump_stage = "LANDING"
			_jump_time = 0.0
	elif _jump_stage == "LANDING":
		_jump_time += delta
		if _jump_time >= 0.15:
			_jump_stage = ""
			_last_gait = ""
	var period: float = 0.48 if running else 0.80
	# The contact drawings retract one native pixel/frame for walk and two for
	# run. Match ground travel to that distance instead of the former strip rig.
	var cycle_distance: float = 16.0 if running else 8.0
	var target_speed: float = cycle_distance * actor.global_scale.x / period
	# The planted takeoff and landing are short real movement pauses.
	actor.velocity = (
		Vector2.ZERO if _jump_stage in ["TAKEOFF", "LANDING"] else direction * target_speed
	)
	actor.move_and_slide()
	ground_speed = actor.get_position_delta().length() / delta
	var next: String = (
        "JUMP"
		if _jump_stage != ""
		else (("RUN" if running else "WALK") if ground_speed > 0.1 else "IDLE")
	)
	if next != state:
		var previous = state
		state = next
		state_changed.emit(previous, state)
	if absf(direction.y) > 0.1:
		var back: bool = direction.y < 0
		if _hair.back_view != back:
			_hair.set_back_view(back)
	_pose(delta)
	_position_leg_layers()
	_rigid_shoes()


func _pose(delta: float) -> void:
	# Reset from the approved standing transforms. All artwork stays unchanged.
	for key in actor.joints:
		actor.joints[key].position = _rest_positions[key]
		actor.joints[key].rotation = _rest[key]
	actor.rig.position = _rig_origin + Vector2(0, -height / actor.global_scale.x)
	if state == "IDLE":
		_last_gait = ""
		pose_frame = 0
		pose_name = "IDLE"
	elif state == "JUMP":
		pose_frame = 0
		pose_name = _jump_stage
	else:
		var period: float = 0.48 if state == "RUN" else 0.8
		if _last_gait != state:
			_phase = 0.0
			_last_gait = state
		else:
			_phase = fposmod(_phase + delta / period, 1.0)
		pose_frame = mini(7, int(_phase * 8.0))
		pose_name = leg_stack.frames.NAMES[pose_frame]
		var running: bool = state == "RUN"
		# Whole-body translation supplies weight; the separately drawn shortened
		# leg poses compensate. No leg, shoe, head or torso texture is deformed.
		actor.rig.position.y += float(
			(
				leg_stack.frames.RUN_BOB[pose_frame]
				if running
				else leg_stack.frames.WALK_BOB[pose_frame]
			)
		)
		# Retain the previous light opposing arm swing, without changing its art.
		var arm: float = cos(TAU * _phase) * (2.0 if running else 1.2)
		_front_arm("L", arm, running)
		_front_arm("R", -arm, running)
	leg_stack.apply(state, pose_frame, _jump_stage)


func _front_arm(side: String, depth: float, running: bool) -> void:
	var outward: float = 1.0 if side == "L" else -1.0
	var shoulder: Node2D = actor.joints["Shoulder" + side]
	var elbow: Node2D = actor.joints["Elbow" + side]
	shoulder.position.y -= depth * 0.45
	shoulder.rotation = outward * (0.055 + absf(depth) * 0.018)
	shoulder.z_index = 2
	elbow.position.y -= depth * 0.35
	elbow.rotation = outward * (0.13 if running else 0.035)


func _position_leg_layers() -> void:
	# Compatibility entry point for the existing preview harness. No transforms.
	pass


func _rigid_shoes() -> void:
	# All shoe pieces are already flat-stack children at the frame's ankle socket.
	pass


func _sync_ear_mounts() -> void:
	# The foundation's original refresh assumes a 1x world transform. Keep its
	# exact native ear coordinates when the gameplay mannequin is scaled.
	var head_rest: Vector2 = _rest_positions.NeckJoint + _rest_positions.HeadJoint
	for i in actor.ears.size():
		var ear: Sprite2D = actor.ears[i]
		var edge: Vector2 = actor.art.ear_edges[i]
		var x: float = edge.x - ear.texture.get_width() + 2 if i == 0 else edge.x - 2
		var fraction: float = 0.5 if actor.ear_type == "HUMAN" else 0.7
		ear.position = Vector2(x, edge.y - ear.texture.get_height() * fraction).round() - head_rest


func _exit_tree() -> void:
	if is_instance_valid(leg_stack):
		leg_stack.free()
	if is_instance_valid(actor) and is_instance_valid(actor.rig):
		actor.rig.position = _rig_origin
		for key in _rest:
			actor.joints[key].position = _rest_positions[key]
			actor.joints[key].rotation = _rest[key]
