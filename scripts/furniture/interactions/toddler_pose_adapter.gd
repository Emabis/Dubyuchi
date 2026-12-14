extends RefCounted
## Uses the real Toddler's own approved walk, kneel and seated appearance.
## No Child textures, body proportions or scaled Child poses enter this path.
const APPEARANCE = preload("res://scripts/sitting/seated_appearance.gd")
var actor: CharacterBody2D
var elapsed := 0.0
var viewport: SubViewport
var seated: Node2D
var originals: Dictionary = {}
var was_physics := true
var prior_back := false
var frame_originals: Dictionary = {}


func _init(base: CharacterBody2D, _motor: Node = null):
    actor = base


func begin():
    was_physics = actor.is_physics_processing()
    prior_back = actor._human_hair_back_view_enabled
    actor.begin_external_interaction()
    actor.set_physics_process(false)
    actor.velocity = Vector2.ZERO
    _prepare_wash_frames()


func ground_offset() -> Vector2:
    return Vector2(0, 30) * actor.global_scale


func foot_position() -> Vector2:
    return actor.global_position + ground_offset()


func set_foot_position(p: Vector2):
    actor.global_position = p - ground_offset()


func _frame(animation: StringName, index: int):
    actor.toddler_motion._show(animation, index)


func _make_seated():
    if seated != null:
        return
    viewport = SubViewport.new()
    viewport.size = Vector2i(96, 96)
    viewport.transparent_bg = true
    viewport.world_2d = World2D.new()
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    viewport.canvas_item_default_texture_filter = (
        Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
    )
    actor.add_child(viewport)
    var origin = Node2D.new()
    origin.position = Vector2(48, 48)
    viewport.add_child(origin)
    for node in [actor.skeleton, actor.toddler_body_animation, actor.clothing_equipment]:
        originals[node] = {
            "parent": node.get_parent(), "index": node.get_index(), "transform": node.transform
        }
        node.reparent(origin, false)
    seated = APPEARANCE.new()
    actor.add_child(seated)
    seated.position = Vector2(-48, -48)
    seated.configure(viewport.get_texture())


func _remove_seated():
    if seated == null:
        return
    for node in originals:
        var old = originals[node]
        node.reparent(old.parent, false)
        node.transform = old.transform
        old.parent.move_child(node, old.index)
    originals.clear()
    seated.queue_free()
    viewport.queue_free()
    seated = null
    viewport = null


func pose(name: String, t: float, dt: float = 0):
    elapsed += dt
    actor.toddler_motion._set_visual_offset(Vector2.ZERO)
    if name == "sit":
        _frame(&"idle", 0)
        _make_seated()
        seated.set_pose_amount(t)
    else:
        _remove_seated()
        if name == "walk":
            _frame(&"walk", int(elapsed * 6) % 4)
        elif name == "climb":
            var key = mini(4, int(clampf(t, 0, 1) * 4.99))
            if key in [0, 4]:
                _frame(&"phase1_stand", 0)
            else:
                _frame(&"fall", [0, 0, 2, 0, 0][key])
        elif name == "wash":
            _frame(&"furniture_wash", int(elapsed * 4) % 2)
        elif name == "bath":
            _frame(&"phase1_stand", 0)
        elif name == "sleep":
            _frame(&"phase1_stand", 0)
        else:
            _frame(&"idle", 0)

    actor.set_human_hair_back_view_enabled(name == "wash")
    actor._set_eyes_closed(name == "sleep")


func finish():
    _remove_seated()
    pose("idle", 0)
    actor.set_human_hair_back_view_enabled(prior_back)
    for node in frame_originals:
        if is_instance_valid(node):
            node.sprite_frames = frame_originals[node]
    frame_originals.clear()
    _frame(&"phase1_stand", 0)
    actor.end_external_interaction()
    actor.set_physics_process(was_physics)


func _prepare_wash_frames():
    # Preserve the complete torso, hips and legs. Only the outermost forearm
    # pixels use two small Toddler-sized washing poses, in independent frames.
    var layers: Array = [actor.toddler_body_animation]
    layers.append_array(
        actor.clothing_equipment.find_children("*", "AnimatedSprite2D", true, false)
    )
    for node in layers:
        var frames: SpriteFrames = node.sprite_frames
        if frames == null or not frames.has_animation("idle"):
            continue
        var src = (
            frames
            . get_frame_texture(
                "phase1_stand" if frames.has_animation("phase1_stand") else "idle", 0
            )
            . get_image()
        )
        if src.get_size() != Vector2i(64, 64):
            continue
        frame_originals[node] = frames
        var copy = frames.duplicate()
        copy.add_animation("furniture_wash")
        copy.set_animation_speed("furniture_wash", 4)
        for step in 2:
            var im = src.duplicate()
            for xs in [[17, 21], [45, 49]]:
                for y in range(32, 42):
                    for x in range(xs[0], xs[1]):
                        im.set_pixel(x, y, Color.TRANSPARENT)
                for y in range(32, 42):
                    for x in range(xs[0], xs[1]):
                        var c = src.get_pixel(x, y)
                        if c.a > 0.0:
                            im.set_pixel(x, y - 1 - step, c)
            copy.add_frame("furniture_wash", ImageTexture.create_from_image(im))
        node.sprite_frames = copy
