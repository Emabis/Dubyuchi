extends RigidBody2D
class_name DraggableToyBlock

var block_size: Vector2 = Vector2(56.0, 30.0)
var start_position: Vector2 = Vector2.ZERO
var start_rotation: float = 0.0
var _pending_teleport := false
var _impact_recovery_ticks := 0
var _shape_pose_pending := false
var _shape_pose := Transform2D.IDENTITY
var _teleport_transform := Transform2D.IDENTITY
var controller: BuildingBlocksMinigame = null


func configure(
	new_controller: BuildingBlocksMinigame,
	new_size: Vector2,
	new_color: Color,
	new_start_position: Vector2,
	new_start_rotation: float = 0.0
) -> void:
	controller = new_controller
	block_size = new_size
	start_position = new_start_position
	start_rotation = new_start_rotation
	position = start_position
	rotation = start_rotation
	mass = maxf(0.55, block_size.x * block_size.y / 2200.0)
	gravity_scale = 0.9
	linear_damp = 1.8
	angular_damp = 3.2
	contact_monitor = true
	max_contacts_reported = 8
	input_pickable = true
	collision_layer = BuildingBlocksMinigame.BLOCK_PHYSICS_LAYER
	collision_mask = BuildingBlocksMinigame.BLOCK_PHYSICS_LAYER
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE

	var material := PhysicsMaterial.new()
	material.friction = 0.86
	material.bounce = 0.03
	physics_material_override = material

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var rectangle := RectangleShape2D.new()
	rectangle.size = block_size
	collision.shape = rectangle
	add_child(collision)

	var half := block_size * 0.5
	var body := Polygon2D.new()
	body.name = "BlockFill"
	body.polygon = PackedVector2Array(
		[
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, half.y),
			Vector2(-half.x, half.y),
		]
	)
	body.color = new_color
	add_child(body)

	var outline := Line2D.new()
	outline.name = "DarkPixelOutline"
	outline.width = 4.0
	outline.default_color = Color(0.12, 0.075, 0.04, 1.0)
	outline.antialiased = false
	outline.joint_mode = Line2D.LINE_JOINT_SHARP
	outline.points = PackedVector2Array(
		[
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, half.y),
			Vector2(-half.x, half.y),
			Vector2(-half.x, -half.y),
		]
	)
	add_child(outline)

	var highlight := Line2D.new()
	highlight.name = "TopHighlight"
	highlight.width = 3.0
	highlight.default_color = new_color.lightened(0.28)
	highlight.antialiased = false
	highlight.points = PackedVector2Array(
		[
			Vector2(-half.x + 4.0, -half.y + 4.0),
			Vector2(half.x - 4.0, -half.y + 4.0),
		]
	)
	add_child(highlight)


func reset_to_start() -> void:
	move_to_clear_position(start_position, start_rotation)


func move_to_clear_position(new_position: Vector2, new_rotation: float = 0.0) -> void:
	z_index = 10
	# Apply resets in the physics callback so stale server transforms cannot
	# overwrite a teleport between physics ticks.
	freeze = false
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	position = new_position
	rotation = new_rotation
	_teleport_transform = global_transform
	_pending_teleport = true
	sleeping = false


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _shape_pose_pending:
		state.transform = _shape_pose
		_shape_pose_pending = false
	if _pending_teleport:
		state.transform = _teleport_transform
		state.linear_velocity = Vector2.ZERO
		state.angular_velocity = 0.0
		_pending_teleport = false
	if not in_tray:
		if state.linear_velocity.length() > 110.0 or absf(state.angular_velocity) > 1.5:
			_impact_recovery_ticks = 30
			controller.impact_recovery_until = Engine.get_physics_frames() + 60
		else:
			_impact_recovery_ticks = maxi(0, _impact_recovery_ticks - 1)
		var bounded := bounded_position(state.transform.origin, state.transform.get_rotation())
		var correction := bounded - state.transform.origin
		if not correction.is_zero_approx():
			var pose := state.transform
			pose.origin = bounded
			state.transform = pose
			if correction.x * state.linear_velocity.x < 0.0:
				state.linear_velocity.x *= -0.03
			if correction.y * state.linear_velocity.y < 0.0:
				state.linear_velocity.y *= -0.03
		# Recover any residual impact penetration with Godot's own shape solver.
        # This uses the real colliders, not sprite rectangles or arbitrary offsets.
        var query := PhysicsTestMotionParameters2D.new()
        query.motion = Vector2.ZERO
        query.margin = 0.01
        query.recovery_as_collision = true
        var result := PhysicsTestMotionResult2D.new()
        for iteration in range(4):
            query.from = state.transform
            if not PhysicsServer2D.body_test_motion(get_rid(), query, result):
                break
            var recovery := result.get_travel()
            var tolerance := (
                0.000001 if Engine.get_physics_frames() < controller.impact_recovery_until else 0.09
            )
            if recovery.length_squared() < tolerance:
                break
            var recovered := state.transform
            recovered.origin = bounded_position(
                recovered.origin + recovery, recovered.get_rotation()
            )
            state.transform = recovered


func _input_event(_viewport: Node, event: InputEvent, _shape_index: int) -> void:
    if controller == null or not controller.is_minigame_open():
        return
    if (
        event is InputEventMouseButton
        and event.button_index == MOUSE_BUTTON_LEFT
        and event.pressed
        and contains_sprite_pixel(to_local(event.position))
    ):
        controller.begin_drag(self, event.position)
        get_viewport().set_input_as_handled()


# One complete sprite per physics body. Draw at natural size, without tiling.
var in_tray := true
var contact_profile := {}
var contact_outline := PackedVector2Array()
var visible_outline := PackedVector2Array()
var _using_tilt_outline := false
var _tilt_polygons: Array[PackedVector2Array] = []
var style_texture: Texture2D
var _sprite_image: Image


func set_style_texture(texture: Texture2D) -> void:
    if texture == null:
        push_error("Refusing null block texture; existing piece kept intact.")
        return
    style_texture = texture
    _sprite_image = texture.get_image()
    block_size = texture.get_size()
    var bitmap := BitMap.new()
    bitmap.create_from_image_alpha(_sprite_image, 0.1)
    visible_outline = PackedVector2Array()
    _tilt_polygons.clear()
    _using_tilt_outline = false
    for polygon in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, _sprite_image.get_size()), 0.5):
        var centered := PackedVector2Array()
        for point in polygon:
            visible_outline.append(point - block_size * 0.5)
            centered.append(point - block_size * 0.5)
        _tilt_polygons.append(centered)
    get_node("CollisionShape2D").disabled = true
    for child in get_children():
        if child.name.begins_with("ContactOutline") or child.name.begins_with("TiltCollision"):
            remove_child(child)
            child.queue_free()
    contact_profile = preload("res://scripts/minigames/block_contact_profiles.gd").get_profile(
        texture
    )
    var width: float = block_size.x - 1.0
    # Include the drawn side face in lateral collisions. The measured front-face
    # top plane still allows upright stacks to touch without a transparent gap.
    var top: float = contact_profile.top
    var bottom: float = contact_profile.bottom
    contact_outline = PackedVector2Array(
        [Vector2(1, top), Vector2(width, top), Vector2(width, bottom), Vector2(1, bottom)]
    )
    if contact_profile.kind == "arch":
        # The top beam and both legs are separate solids; the opening stays empty.
        _add_contact_rect(Rect2(1, top, width - 1, 15))
        _add_contact_rect(Rect2(1, top + 15, width * 0.29, bottom - top - 15))
        _add_contact_rect(Rect2(width * 0.71, top + 15, width * 0.29, bottom - top - 15))
    elif contact_profile.kind == "triangle":
        var shape := CollisionShape2D.new()
        shape.name = "ContactOutline"
        var triangle := ConvexPolygonShape2D.new()
        triangle.points = PackedVector2Array(
            [Vector2(1, bottom), Vector2(width * 0.53, 2), Vector2(width, bottom)]
        )
        shape.shape = triangle
        shape.position = -block_size * 0.5
        add_child(shape)
    else:
        _add_contact_rect(Rect2(1, top, width - 1, bottom - top))
    for i in range(contact_outline.size()):
        contact_outline[i] -= block_size * 0.5
    # Tilted pieces use their visible silhouette, including the projected top.
    # Convex decomposition preserves the arch opening instead of filling it.
    if contact_profile.kind != "arch":
        _tilt_polygons = [Geometry2D.convex_hull(visible_outline)]
    for polygon in _tilt_polygons:
        for convex in Geometry2D.decompose_polygon_in_convex(polygon):
            var collision := CollisionShape2D.new()
            collision.name = "TiltCollision"
            var shape := ConvexPolygonShape2D.new()
            shape.points = convex
            collision.shape = shape
            collision.disabled = true
            add_child(collision)
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    for child_name in ["BlockFill", "DarkPixelOutline", "TopHighlight"]:
        get_node(child_name).visible = false
    queue_redraw()


func contains_sprite_pixel(local_point: Vector2) -> bool:
    var pixel := Vector2i((local_point + block_size * 0.5).floor())
    if (
        _sprite_image == null
        or pixel.x < 0
        or pixel.y < 0
        or pixel.x >= _sprite_image.get_width()
        or pixel.y >= _sprite_image.get_height()
    ):
        return false
    return _sprite_image.get_pixelv(pixel).a > 0.1


func _draw() -> void:
    if style_texture != null:
        draw_texture(style_texture, -block_size * 0.5)


func park_in_tray() -> void:
    _shape_pose_pending = false
    in_tray = true
    _pending_teleport = false
    freeze = true
    visible = false
    collision_layer = 0
    collision_mask = 0
    linear_velocity = Vector2.ZERO
    angular_velocity = 0.0
    rotation = 0.0
    z_index = 10


func take_from_tray(at: Vector2) -> void:
    in_tray = false
    visible = true
    freeze = true
    _pending_teleport = false
    global_position = at


func enable_dropped_physics() -> void:
    _impact_recovery_ticks = 0
    _teleport_transform = global_transform
    _pending_teleport = true
    collision_layer = BuildingBlocksMinigame.BLOCK_PHYSICS_LAYER
    collision_mask = BuildingBlocksMinigame.BLOCK_PHYSICS_LAYER
    freeze = false
    sleeping = false


func get_contact_bounds() -> Rect2:
    if contact_outline.is_empty():
        return Rect2(-block_size * 0.5, block_size)
    var bounds := Rect2(contact_outline[0], Vector2.ZERO)
    for point in contact_outline:
        bounds = bounds.expand(point)
    return bounds


func _add_contact_rect(rect: Rect2) -> void:
    var collision := CollisionShape2D.new()
    collision.name = "ContactOutline"
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    collision.shape = shape
    collision.position = rect.get_center() - block_size * 0.5
    add_child(collision)


func _physics_process(_delta: float) -> void:
    # Upper front faces cover the projected top face of their support, regardless
    # of which tray slot was picked first. Keep the held piece above the stack.
    if not in_tray:
        z_index = 2000 if freeze else 1000 - roundi(global_position.y)
        var tilted := absf(wrapf(rotation, -PI, PI)) > deg_to_rad(4.0)
        if tilted != _using_tilt_outline:
            _using_tilt_outline = tilted
            for child in get_children():
                if child is CollisionShape2D:
                    if child.name.begins_with("TiltCollision"):
                        child.disabled = not tilted
                    elif child.name.begins_with("ContactOutline"):
                        child.disabled = tilted
            if not freeze:
                _resolve_shape_transition()


func visible_bounds(at: Vector2, angle: float) -> Rect2:
    var pose := Transform2D(angle, at)
    var bounds := Rect2(pose * visible_outline[0], Vector2.ZERO)
    for point in visible_outline:
        bounds = bounds.expand(pose * point)
    return bounds


func bounded_position(at: Vector2, angle: float) -> Vector2:
    if visible_outline.is_empty():
        return at
    var bounds := visible_bounds(at, angle)
    var area := BuildingBlocksMinigame.PLAY_RECT
    var result := at
    if bounds.position.x < area.position.x:
        result.x += area.position.x - bounds.position.x
    if bounds.end.x > area.end.x:
        result.x -= bounds.end.x - area.end.x
    if bounds.position.y < area.position.y:
        result.y += area.position.y - bounds.position.y
    if bounds.end.y > area.end.y:
        result.y -= bounds.end.y - area.end.y
    return result


func release_pose_is_clear(at: Vector2) -> bool:
    var query := PhysicsShapeQueryParameters2D.new()
    query.collision_mask = BuildingBlocksMinigame.BLOCK_PHYSICS_LAYER
    query.exclude = [get_rid()]
    query.margin = 0.0
    for child in get_children():
        if child is CollisionShape2D and not child.disabled:
            query.shape = child.shape
            query.transform = Transform2D(rotation, at) * child.transform
            if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
                return false
    return true


func find_clear_release_position() -> Vector2:
    var start := bounded_position(global_position, rotation)
    if release_pose_is_clear(start):
        return start
    # Search upward first so dropping onto a support does not bury the body.
    for distance in range(1, 371):
        var candidate := start - Vector2(0, distance)
        if bounded_position(candidate, rotation).distance_to(candidate) > 0.1:
            break
        if release_pose_is_clear(candidate):
            return candidate
    # A full-height tower may leave no space above; search beside it.
    for distance in range(2, 981, 2):
        for direction in [-1, 1]:
            var candidate := start + Vector2(distance * direction, 0)
            if (
                bounded_position(candidate, rotation).distance_to(candidate) < 0.1
                and release_pose_is_clear(candidate)
            ):
                return candidate
    return Vector2.INF


func _resolve_shape_transition() -> void:
    # A newly enabled silhouette must not start inside its neighbour. Resolve
    # its volume immediately, preserving velocity, before the next solver step.
    var query := PhysicsTestMotionParameters2D.new()
    query.motion = Vector2.ZERO
    query.margin = 0.01
    query.recovery_as_collision = true
    var result := PhysicsTestMotionResult2D.new()
    for i in range(12):
        query.from = global_transform
        if not PhysicsServer2D.body_test_motion(get_rid(), query, result):
            break
        var offset := result.get_travel()
        if offset.length_squared() < 0.000001:
            break
        global_position = bounded_position(global_position + offset, rotation)
    _shape_pose = global_transform
    _shape_pose_pending = true
