extends RefCounted
## Jewelry sockets use the existing native-sized sprites and the live clothing pixels.
const FemaleCatalog = preload("res://scripts/characters/female_clothing/female_catalog.gd")
const MaleCatalog = preload("res://scripts/characters/male_clothing/male_catalog.gd")
const SHOULDER_SLOTS := ["shirt", "dress", "cardigan", "one_piece", "outerwear"]
const HAND_POSES := {
    "idle": [Vector4i(20, 35, 45, 35)],
    "walk": [Vector4i(17, 35, 50, 36), Vector4i(20, 35, 45, 35),
        Vector4i(16, 36, 48, 37), Vector4i(20, 35, 45, 35)],
    "fall": [Vector4i(16, 36, 49, 34), Vector4i(19, 29, 50, 34),
        Vector4i(17, 48, 46, 43), Vector4i(10, 55, 40, 55), Vector4i(15, 56, 46, 56)],
    "phase1_stand": [Vector4i(20, 35, 45, 35)],
    "phase1_run": [Vector4i(20, 35, 45, 35), Vector4i(20, 34, 45, 34),
        Vector4i(19, 33, 46, 33), Vector4i(20, 34, 45, 34), Vector4i(20, 35, 45, 35),
        Vector4i(20, 34, 45, 34), Vector4i(21, 33, 44, 33), Vector4i(20, 34, 45, 34)],
    "phase1_hop": [Vector4i(20, 38, 45, 38), Vector4i(20, 34, 45, 34),
        Vector4i(21, 32, 44, 32), Vector4i(20, 38, 45, 38), Vector4i(20, 35, 45, 35)],
}
static var _images := {}


static func image(texture: Texture2D) -> Image:
    if texture == null:
        return null
    var key := texture.get_instance_id()
    if not _images.has(key):
        if _images.size() >= 128:
            _images.erase(_images.keys()[0])
        _images[key] = texture.get_image()
    return _images[key]


static func frame(sprite: AnimatedSprite2D) -> Texture2D:
    if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(sprite.animation) or sprite.frame >= sprite.sprite_frames.get_frame_count(sprite.animation):
        return null
    return sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)


static func frame_origin(sprite: AnimatedSprite2D, size: Vector2) -> Vector2:
    return sprite.offset - (size * 0.5 if sprite.centered else Vector2.ZERO)


static func toddler_points(actor: Node2D) -> Dictionary:
    var body: AnimatedSprite2D = actor.toddler_body_animation
    var sprite := image(frame(body))
    var bounds := sprite.get_used_rect()
    var offset := frame_origin(body, Vector2(sprite.get_size()))
    var points: Array = HAND_POSES.get(str(body.animation), HAND_POSES.idle)
    var wrists: Vector4i = points[mini(body.frame, points.size() - 1)]
    var center := Vector2(roundf(actor.head_joint.position.x + actor.skeleton.position.x), 0)
    var neck := body.to_local(actor.to_global(center)).x
    var start := Vector2(neck, offset.y + bounds.position.y + 4)
    return {
        "neck": start,
        "watch": offset + Vector2(wrists.x, wrists.y),
        "bracelet": offset + Vector2(wrists.z, wrists.w),
        "ring": offset + Vector2(wrists.z, wrists.w + (1 if body.animation == &"fall" else 2)),
    }


static func foundation_neck(actor: Node2D) -> Vector2:
    var part: Sprite2D = actor.parts.Neck
    var bounds: Rect2i = actor.art.images.Neck.get_used_rect()
    return part.position + Vector2(bounds.get_center().x, bounds.position.y + 1)


static func foundation_wrist(actor: Node2D, slot: String) -> Vector3:
    var part := "HandL" if slot == "watch" else "HandR"
    var hand: Sprite2D = actor.parts[part]
    var native: Image = actor.art.images[part]
    var bounds := native.get_used_rect()
    var y := bounds.position.y + (mini(2, bounds.size.y - 1) if slot == "ring" else 0)
    var range_x := _span(native, bounds, y)
    var center := roundf((range_x.x + range_x.y - 1) * 0.5)
    var width := clampi(range_x.y - range_x.x - 1, 3, 7)
    var at := hand.position + Vector2(center, y)
    return Vector3(at.x, at.y, mini(width, 4) if slot == "ring" else width)


static func lobe(ear: Sprite2D) -> Vector2:
    var pixels := image(ear.texture)
    var used := pixels.get_used_rect()
    var y := used.end.y - maxi(2, roundi(used.size.y * 0.24))
    var span := _span(pixels, used, y)
    var x := (span.x + span.y - 1) * 0.5
    if ear.flip_h:
        x = pixels.get_width() - x - 1
    var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(pixels.get_size())
    var rect := ear.get_rect()
    return ear.to_global(rect.position + uv * rect.size)


static func _span(pixels: Image, bounds: Rect2i, y: int) -> Vector2i:
    var left := bounds.position.x
    var right := bounds.end.x
    while left < right and pixels.get_pixel(left, y).a8 == 0:
        left += 1
    while right > left and pixels.get_pixel(right - 1, y).a8 == 0:
        right -= 1
    return Vector2i(left, right) if left < right else Vector2i(bounds.position.x, bounds.end.x)


static func garments(actor: Node2D, toddler: bool) -> Array[Dictionary]:
    var sources: Array[Dictionary] = []
    if toddler:
        var clothing: Node = actor.clothing_equipment
        for item: Dictionary in clothing.get_equipped_items():
            if item.slot not in SHOULDER_SLOTS:
                continue
            var group: Node = clothing._slot_nodes[item.slot]
            for sprite in group.get_children():
                _append(sources, sprite, item.id + " " + str(item.get("garment_type", "")), true, true)
        for sprite: Node in clothing.overall_top_layer.get_children():
            _append(sources, sprite, "outerwear", true, true)
        return sources

    for name in ["FemaleClothing", "MaleClothing", "ChildClothing"]:
        var controller := actor.get_node_or_null(name)
        if controller == null:
            continue
        var current: Dictionary = controller.get_equipped_items()
        var groups: Dictionary = controller._slot_layers if name == "ChildClothing" else controller.layers
        for slot: String in SHOULDER_SLOTS:
            var id := str(current.get(slot, ""))
            if not id.is_empty() and groups.has(slot):
                var item: Dictionary
                match name:
                    "FemaleClothing":
                        item = FemaleCatalog.get_item(id)
                    "MaleClothing":
                        item = MaleCatalog.get_item(id)
                    _:
                        item = controller.catalog.get_item_data(id)
                var garment := "%s %s %s" % [id, slot, item.get("label", "")]
                _body_parts(sources, groups[slot], garment.to_lower())
    var teen := actor.get_node_or_null("TeenClothing")
    if teen != null:
        _body_parts(sources, teen.layers, "crew tee")
    var coat := actor.get_node_or_null("ChildOuterwear")
    if coat != null:
        _body_parts(sources, coat.layers, "outerwear")
    return sources


static func _body_parts(sources: Array[Dictionary], parts: Dictionary, id: String) -> void:
    for name: String in parts:
        if name in ["Torso", "Neck", "Panel", "LowerArmL", "LowerArmR", "HandL", "HandR"]:
            _append(sources, parts[name], id, name in ["Torso", "Neck", "Panel"], name.begins_with("LowerArm") or name.begins_with("Hand"))


static func _append(
    sources: Array[Dictionary], node: Node2D, id: String, collar: bool, sleeve: bool
) -> void:
    if not node.is_visible_in_tree():
        return
    var texture: Texture2D
    var rect: Rect2
    if node is Sprite2D:
        texture = node.texture
        rect = node.get_rect()
    elif node is AnimatedSprite2D:
        texture = frame(node)
        if texture != null:
            rect = Rect2(frame_origin(node, texture.get_size()), texture.get_size())
    var pixels := image(texture)
    if pixels == null or not rect.has_area():
        return
    sources.append({
        "pixels": pixels, "inverse": node.global_transform.affine_inverse(), "rect": rect,
        "flip_h": node.flip_h, "flip_v": node.flip_v, "collar": collar, "sleeve": sleeve,
        "mode": collar_mode(id),
    })


static func collar_mode(id: String) -> String:
    for tag in ["turtle", "mock", "high_neck", "polo", "collar", "rugby", "hood", "outerwear", "coat", "blazer", "jacket", "cardigan", "button_down", "button_up"]:
        if id.contains(tag):
            return "under"
    for tag in ["tank", "cami", "scoop", "strap", "sleeveless", "halter", "vneck", "v_neck"]:
        if id.contains(tag):
            return "over"
    return "split"


static func clip(picture: Image, layer: Sprite2D, slot: String, sources: Array[Dictionary]) -> Image:
    var on_neck := slot in ["necklace", "choker"]
    var matching := sources.filter(func(s): return s.collar if on_neck else s.sleeve)
    if matching.is_empty():
        return picture
    var result := picture.duplicate() as Image
    var bounds := result.get_used_rect()
    for y in range(bounds.position.y, bounds.end.y):
        for x in range(bounds.position.x, bounds.end.x):
            if result.get_pixel(x, y).a8 == 0:
                continue
            var at := layer.to_global(Vector2(x + 0.5, y + 0.5))
            var above := layer.to_global(Vector2(x + 0.5, y - 1.5))
            for layer_data: Dictionary in matching:
                if slot == "necklace" and layer_data.mode == "over":
                    continue
                if not _opaque(layer_data, at):
                    continue
                if slot == "necklace" and layer_data.mode == "split" and _opaque(layer_data, above):
                    continue
                result.set_pixel(x, y, Color.TRANSPARENT)
                break
    return result


static func _opaque(source: Dictionary, global: Vector2) -> bool:
    var pos: Vector2 = source.inverse * global
    var rect: Rect2 = source.rect
    if not rect.has_point(pos):
        return false
    var pixels: Image = source.pixels
    var uv := (pos - rect.position) / rect.size
    var at := Vector2i(uv * Vector2(pixels.get_size()))
    if source.flip_h:
        at.x = pixels.get_width() - 1 - at.x
    if source.flip_v:
        at.y = pixels.get_height() - 1 - at.y
    return pixels.get_pixelv(at).a8 >= 128
