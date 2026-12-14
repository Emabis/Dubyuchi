extends RefCounted
## Interaction-only poses on the existing modular Child. Approved gait and
## artwork are untouched; the foot stack keeps socks below rigid shoes.
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
var actor: Node2D
var motor: Node
var face: Node
var eye_texture: Texture2D
var sleep_texture: Texture2D
var saved_back := false
var elapsed := 0.0
var saved_z: Dictionary = {}
var pose_hidden: Dictionary = {}
var reach_sprite: Sprite2D
var reach_texture: Texture2D


func _init(base: Node2D, movement: Node):
    actor = base
    motor = movement
    face = actor.get_node("ChildAppearanceRestored")
    eye_texture = face.eyes.texture
    var im = Image.create(
        eye_texture.get_width(), eye_texture.get_height(), false, Image.FORMAT_RGBA8
    )
    # A temporary expression frame; the approved eye asset remains unchanged.
    var src = eye_texture.get_image()
    var mid = int(im.get_width() / 2)
    for segment in [[0, mid], [mid, im.get_width()]]:
        var lo = 999
        var hi = -1
        for y in src.get_height():
            for x in range(segment[0], segment[1]):
                if src.get_pixel(x, y).a > 0.5:
                    lo = mini(lo, x)
                    hi = maxi(hi, x)
        for x in range(lo + 1, hi):
            im.set_pixel(x, mini(4, im.get_height() - 1), Color("493328"))
    sleep_texture = ImageTexture.create_from_image(im)


func begin():
    saved_back = motor._hair.back_view
    for key in actor.joints:
        saved_z[key] = actor.joints[key].z_index
    motor._keys.clear()
    motor.set_physics_process(false)
    motor.set_process_unhandled_key_input(false)
    actor.velocity = Vector2.ZERO


func foot_position() -> Vector2:
    return actor.global_position


func set_foot_position(p: Vector2):
    actor.global_position = p


func ground_offset() -> Vector2:
    return Vector2.ZERO


func pose(name: String, t: float, dt: float = 0.0):
    elapsed += dt
    _restore_pose_visibility()
    motor.state = "WALK" if name == "walk" else "IDLE"
    motor.height = 0
    motor._jump_stage = ""
    motor._pose(dt)
    if motor._hair.back_view:
        motor._hair.set_back_view(false)
    face.eyes.texture = sleep_texture if name == "sleep" else eye_texture
    var amount = clampf(t, 0, 1)
    if name in ["sit", "climb"]:
        var index = mini(3, int(amount * 3.99))
        var shapes = [0, 1, 2, 3]
        # These existing hand-authored contour poses change knee/ankle rows.
        # No limb is rotated, sheared or stretched to make a seated silhouette.
        motor.leg_stack.apply("WALK", [0, 1, 2, 5][shapes[index]])
        if amount >= 0.66:
            var frame = motor.leg_stack.frames.get_frame("JUMP", 0, "AIR")
            motor.leg_stack.body.texture = frame.texture
            for slot in motor.leg_stack.ORDER:
                for part in motor.leg_stack.PARTS:
                    var copy = motor.leg_stack.copies[slot][part]
                    var offset: Vector2 = frame.offsets[part.right(1)]
                    if (
                        slot in ["bottoms", "dress", "cardigan", "shirt"]
                        and part.begins_with("Thigh")
                    ):
                        offset = Vector2.ZERO
                    copy.position = actor.art.origin + offset
                    if copy.material:
                        copy.material.set_shader_parameter("leg_mask", frame.texture)
                        copy.material.set_shader_parameter("ankle_offset", offset)
        reach("L", Vector2(-9, -21), amount)
        reach("R", Vector2(9, -21), amount)
    if name == "climb":
        reach("L", Vector2(-12, -39), amount)
        reach("R", Vector2(12, -38), amount)
    if name == "wash":
        motor._hair.set_back_view(true)
        # Back-facing hands remain behind the upper body / basin, never detached
        # beside the torso. Keep the original torso and complete sleeve silhouette.
        for side in ["L", "R"]:
            reach(side, Vector2(-8 if side == "L" else 8, -35 + roundf(sin(elapsed * 5))), amount)
            _hide_part("Hand" + side)
            _hide_part("LowerArm" + side)
    if name == "reach":
        motor._hair.set_back_view(true)
        _connected_reach(amount)
    if name == "bath":
        # Relaxed arms stay alongside the torso, beneath the supplied water mask.
        for side in ["L", "R"]:
            _hide_part("Hand" + side)


func reach(side: String, target: Vector2, amount: float):
    var s = actor.joints["Shoulder" + side]
    var e = actor.joints["Elbow" + side]
    var w = actor.joints["Wrist" + side]
    var a: Vector2 = motor._rest_positions["Elbow" + side]
    var b: Vector2 = motor._rest_positions["Wrist" + side]
    var delta = target - s.position
    var l1 = a.length()
    var l2 = b.length()
    var d = clampf(delta.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.01)
    var bend = 1.0 if side == "L" else -1.0
    var angle = (
        delta.angle() + bend * acos(clampf((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
    )
    var shoulder_rot = angle - a.angle()
    var joint = s.position + Vector2.from_angle(angle) * l1
    var elbow_rot = (target - joint).angle() - angle + a.angle() - b.angle()
    s.rotation = lerp_angle(motor._rest["Shoulder" + side], shoulder_rot, amount)
    e.rotation = lerp_angle(motor._rest["Elbow" + side], elbow_rot, amount)
    w.rotation = -s.rotation - e.rotation
    s.z_index = 4


func finish():
    _restore_pose_visibility()
    if is_instance_valid(reach_sprite):
        reach_sprite.queue_free()
        reach_sprite = null
    pose("idle", 0)
    motor._hair.set_back_view(saved_back)
    face.eyes.texture = eye_texture
    for key in saved_z:
        actor.joints[key].z_index = saved_z[key]
    motor._keys.clear()
    motor.set_physics_process(true)
    motor.set_process_unhandled_key_input(true)


func _hide_part(part: String):
    var nodes: Array = [actor.parts[part]]
    var clothing = actor.get_node("ChildClothing")
    for slot in clothing._slot_layers:
        if clothing._slot_layers[slot].has(part):
            nodes.append(clothing._slot_layers[slot][part])
    for node in nodes:
        if not pose_hidden.has(node):
            pose_hidden[node] = node.visible
        node.hide()


func _restore_pose_visibility():
    for node in pose_hidden:
        if is_instance_valid(node):
            node.visible = pose_hidden[node]
    pose_hidden.clear()
    if is_instance_valid(reach_sprite):
        reach_sprite.hide()


func _connected_reach(amount: float):
    # Interaction-only pixel contour. No rotated sliced forearm, no altered
    # source sprite. Sleeve and skin colors are sampled from equipped layers.
    if not is_instance_valid(reach_sprite):
        reach_sprite = Sprite2D.new()
        reach_sprite.centered = false
        reach_sprite.position = actor.art.origin
        reach_sprite.z_index = 5
        reach_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        actor.rig.add_child(reach_sprite)
    var im = Image.create(54, 81, false, Image.FORMAT_RGBA8)
    var skin: Color = actor.skin_tone
    var ramp: Dictionary = SkinPalettes.ramp_for(SkinPalettes.palette_id(skin), "child")
    var outline = Color("443329")
    var shade: Color = ramp.get("shadow", skin.darkened(0.20))
    var high: Color = ramp.get("highlight", skin)
    var shirt = actor.get_node("ChildClothing")._slot_layers.shirt.UpperArmR.texture
    var cloth = Color("e9e6ce")
    if shirt:
        var sample = shirt.get_image()
        for y in range(45, 52):
            for x in range(37, 42):
                var color = sample.get_pixel(x, y)
                if color.a > 0.5 and color.get_luminance() > 0.65:
                    cloth = color
    # A continuous shoulder-to-elbow sleeve, then forearm and closed hand.
    # Pixel rows are intentionally stepped, never diagonally resampled.
    var sleeve_rows = [[35, 41], [35, 42], [36, 43], [37, 44], [38, 45], [39, 45], [40, 46]]
    for i in sleeve_rows.size():
        var row = sleeve_rows[i]
        for x in range(row[0], row[1] + 1):
            im.set_pixel(x, 46 + i, cloth.darkened(0.18) if x == row[0] or x == row[1] else cloth)
    # Rounded elbow under the cuff and a bent forearm reaching into the fridge.
    var skin_rows = [
        [48, 50], [47, 51], [46, 51], [45, 51], [44, 50], [43, 49], [42, 48], [42, 47], [43, 46]
    ]
    for i in skin_rows.size():
        var row = skin_rows[i]
        for x in range(row[0], row[1] + 1):
            var c = high if i in [3, 4] and x == row[0] + 1 else skin
            if x == row[1] or i == skin_rows.size() - 1:
                c = shade
            if (i == 0 and x == row[1]) or (i == skin_rows.size() - 1):
                c = outline
            im.set_pixel(x, 46 + i, c)
    # Preserve a complete mitten silhouette instead of isolated finger pixels.
    reach_sprite.texture = ImageTexture.create_from_image(im)
    for part in ["UpperArmR", "LowerArmR", "HandR"]:
        _hide_part(part)
    reach_sprite.show()
