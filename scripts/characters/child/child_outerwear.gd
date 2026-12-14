extends Node2D
## Child winter outerwear and coordinated casual-hoodie hood layers.
signal changed
const Catalog = preload("res://scripts/modular_clothing_catalog.gd")
const HOOD_SHADER = preload(
    "res://assets/characters/child/clothing/shared_hoodies/shared_hood.gdshader"
)
const CASUAL_HOOD_SHADER = preload(
    "res://assets/characters/child/clothing/casual_hoodies/hood.gdshader"
)
const HAIR_TUCK_SHADER = preload(
    "res://assets/characters/child/clothing/shared_hoodies/hair_tuck.gdshader"
)
const HOOD_LINING_SHADER = preload(
    "res://assets/characters/child/clothing/shared_hoodies/hood_lining.gdshader"
)
const PARTS = ["Neck", "Torso", "UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR"]
var catalog = Catalog.new("res://assets/characters/child/clothing/shared_hoodies/catalog.json")
var layers: Dictionary = {}
var hood_front: Sprite2D
var hood_fold: Sprite2D
var _actor: Node2D
var _hair: Node
var _shirt: Node
var _selected: String = ""
var _hood_up: bool = false
var _effective_hood_up: bool = false
var _covering: bool = false
var _ear_restore: Array[bool] = []
var _bound_data: Resource
var _textures: Dictionary = {}
var _images: Dictionary = {}
var _support_stamp: String = ""
var _lining: Sprite2D
var _original_hair_materials: Dictionary = {}
var _tuck_materials: Dictionary = {}


func _ready() -> void:
    _actor = get_parent()
    if _actor.get("life_stage") != "child":
        return
    if _actor.is_node_ready():
        _bind()
    else:
        _actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _bind() -> void:
    if not layers.is_empty():
        return
    for part: String in PARTS:
        var body: Sprite2D = _actor.parts[part]
        var sprite := Sprite2D.new()
        sprite.name = "ChildOuterwear" + part
        sprite.centered = false
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        sprite.position = body.position
        body.get_parent().add_child(sprite)
        layers[part] = sprite
    var white := Image.create(100, 120, false, Image.FORMAT_RGBA8)
    white.fill(Color.WHITE)
    for up: bool in [false, true]:
        var sprite := Sprite2D.new()
        sprite.name = "ChildHoodUp" if up else "ChildHoodDown"
        sprite.centered = false
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        sprite.texture = ImageTexture.create_from_image(white)
        var mat := ShaderMaterial.new()
        mat.shader = HOOD_SHADER
        mat.set_shader_parameter("head_mask", _actor.parts.Head.texture)
        mat.set_shader_parameter("hood_up", up)
        sprite.material = mat
        if up:
            _actor.joints.HeadJoint.add_child(sprite)
            sprite.position = _actor.parts.Head.position + Vector2(-23, -20)
            sprite.z_index = 2
            hood_front = sprite
        else:
            _actor.rig.add_child(sprite)
            sprite.position = _actor.art.origin + Vector2(-23, -20)
            hood_fold = sprite
    _hair = _actor.get_node("ChildHair")
    _shirt = _actor.get_node("ChildClothing")
    _hair.connect("changed", _refresh)
    _shirt.connect("changed", _refresh)
    _actor.connect("appearance_changed", _on_appearance_changed)
    var appearance := _actor.get_node_or_null("ChildAppearanceRestored")
    if appearance != null:
        appearance.connect("changed", _refresh)
    _on_appearance_changed()
    _create_hood_lining()
    _refresh()


func get_item_id() -> String:
    return _selected


func is_hood_up() -> bool:
    return _hood_up and not _selected.is_empty()


func get_available_item_ids() -> Array[String]:
    return catalog.get_available_item_ids("outerwear", str(_hair.hair_gender), "hoodies")


func equip_item(item_id: String) -> bool:
    var id := item_id.strip_edges().to_lower()
    if not catalog.can_equip(id, str(_hair.hair_gender)):
        return false
    var item: Dictionary = catalog.get_item_data(id)
    for view: String in ["front", "back"]:
        for part: String in PARTS:
            if _texture(item.parts[view][part]) == null:
                return false
    _selected = id
    _save()
    _refresh()
    return true


func unequip_slot(slot: String = "outerwear") -> bool:
    if slot != "outerwear":
        return false
    _selected = ""
    _hood_up = false
    _save()
    _refresh()
    return true


func set_hood_up(value: bool) -> bool:
    if _selected.is_empty():
        return false
    _hood_up = value
    _save()
    _refresh()
    return true


func _save() -> void:
    var data: Resource = _actor.get("character_data")
    if data == null:
        return
    var metadata: Variant = data.get("metadata")
    if metadata is Dictionary:
        metadata["child_outerwear"] = {"item_id": _selected, "hood_up": _hood_up}
        _bound_data = data
        data.emit_changed()


func _on_appearance_changed() -> void:
    var data: Resource = _actor.get("character_data")
    if data != _bound_data:
        _bound_data = data
        _selected = ""
        _hood_up = false
        if data != null:
            var metadata: Variant = data.get("metadata")
            if metadata is Dictionary:
                var saved: Variant = metadata.get("child_outerwear", {})
                if saved is Dictionary:
                    var id := str(saved.get("item_id", "")).to_lower()
                    _selected = id if catalog.has_item(id) else ""
                    _hood_up = bool(saved.get("hood_up", false)) and not _selected.is_empty()
    _refresh()


func _ear_visibility(covered: bool) -> void:
    if covered and not _covering:
        _ear_restore.clear()
        for ear: Sprite2D in _actor.ears:
            _ear_restore.append(ear.visible)
    elif not covered and _covering:
        for i in _actor.ears.size():
            if is_instance_valid(_actor.ears[i]):
                _actor.ears[i].visible = _ear_restore[i]
    _covering = covered
    if covered:
        for ear: Sprite2D in _actor.ears:
            ear.hide()


func _refresh() -> void:
    if layers.is_empty():
        return
    var item: Dictionary = catalog.get_item_data(_selected)
    var active := not item.is_empty()
    var back := bool(_hair.back_view)
    var view := "back" if back else "front"
    # Outerwear owns the visible hood while equipped. Hoodie selection/state stays saved.
    var hood_item: Dictionary = item if active else _shirt.get_hoodie_data()
    var hood_active := not hood_item.is_empty()
    _effective_hood_up = hood_active and (_hood_up if active else _shirt.is_hood_up())
    _ear_visibility(_effective_hood_up)
    for part: String in PARTS:
        var sprite: Sprite2D = layers[part]
        sprite.texture = _texture(item.parts[view][part]) if active else null
        sprite.visible = active
    hood_front.visible = _effective_hood_up
    hood_fold.visible = hood_active and not _effective_hood_up
    if hood_active:
        var shader: Shader = HOOD_SHADER if active else CASUAL_HOOD_SHADER
        for hood: Sprite2D in [hood_front, hood_fold]:
            var mat: ShaderMaterial = hood.material
            if mat.shader != shader:
                mat.shader = shader
                mat.set_shader_parameter("head_mask", _actor.parts.Head.texture)
                _support_stamp = ""
            for j in 4:
                mat.set_shader_parameter(
                    ["fabric", "shadow", "edge", "trim"][j], Color(hood_item.colors[j])
                )
            mat.set_shader_parameter("design_id", int(hood_item.design_index))
            mat.set_shader_parameter("back_view", back)
        if _effective_hood_up and not back:
            _refresh_support()
    changed.emit()
    _refresh_hood_hair()


func _texture(path: String) -> Texture2D:
    if _textures.has(path):
        return _textures[path]
    var texture: Texture2D
    if ResourceLoader.exists(path, "Texture2D"):
        texture = load(path) as Texture2D
    else:
        var im := Image.new()
        if im.load(path) == OK:
            texture = ImageTexture.create_from_image(im)
    if texture == null:
        push_error("Missing shared Child hoodie part: " + path)
    else:
        _textures[path] = texture
    return texture


func _refresh_support() -> void:
    # Opaque occupancy of the actual body/hair/clothes in hood-local coordinates.
    # Ears are deliberately excluded. No framebuffer capture or source edits.
    var sources: Array = _actor.parts.values() + _shirt.layers.values() + layers.values()
    sources.append(_hair.front)
    sources.append(_hair.back)
    var inverse := hood_front.global_transform.affine_inverse()
    var stamp := ""
    for sprite: Sprite2D in sources:
        if sprite.texture != null and sprite.visible:
            stamp += (
                str(sprite.texture.get_instance_id())
                + str(inverse * sprite.global_transform)
                + str(sprite.get_rect())
            )
    if stamp == _support_stamp:
        return
    _support_stamp = stamp
    var mask := Image.create(100, 120, false, Image.FORMAT_RGBA8)
    for sprite: Sprite2D in sources:
        if sprite.texture == null or not sprite.visible:
            continue
        var key := sprite.texture.get_instance_id()
        var image: Image = _images.get(key)
        if image == null:
            image = sprite.texture.get_image()
            if image.is_compressed():
                image.decompress()
            _images[key] = image
        var transform: Transform2D = inverse * sprite.global_transform
        var local := sprite.get_rect()
        var bounds: Rect2 = transform * local
        bounds = bounds.intersection(Rect2(0, 0, 100, 120))
        var undo := transform.affine_inverse()
        var region := Rect2(Vector2.ZERO, Vector2(image.get_size()))
        if sprite.region_enabled:
            region = sprite.region_rect
        for y in range(maxi(0, floori(bounds.position.y)), mini(120, ceili(bounds.end.y))):
            for x in range(maxi(0, floori(bounds.position.x)), mini(100, ceili(bounds.end.x))):
                var q: Vector2 = undo * Vector2(x + 0.5, y + 0.5) - local.position
                if sprite.flip_h:
                    q.x = region.size.x - q.x
                if sprite.flip_v:
                    q.y = region.size.y - q.y
                var at := Vector2i((q + region.position).floor())
                if (
                    at.x >= 0
                    and at.y >= 0
                    and at.x < image.get_width()
                    and at.y < image.get_height()
                ):
                    if image.get_pixelv(at).a > 0.5:
                        mask.set_pixel(x, y, Color.WHITE)
    var material: ShaderMaterial = hood_front.material
    material.set_shader_parameter("support_mask", ImageTexture.create_from_image(mask))


func _create_hood_lining() -> void:
    # Opaque inner fabric behind the head fills fractional-scale hair edge gaps.
    _lining = Sprite2D.new()
    _lining.name = "HoodInnerFabric"
    _lining.centered = false
    _lining.texture = hood_front.texture
    _lining.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _lining.position = hood_front.position
    _lining.z_index = -1
    var mat := ShaderMaterial.new()
    mat.shader = HOOD_LINING_SHADER
    _lining.material = mat
    _actor.joints.HeadJoint.add_child(_lining)


func _refresh_hood_hair() -> void:
    if not is_instance_valid(_hair):
        return
    var active := _effective_hood_up
    if is_instance_valid(_lining):
        _lining.visible = active and not bool(_hair.back_view)
        if active:
            _lining.material.set_shader_parameter(
                "shadow", hood_front.material.get_shader_parameter("shadow")
            )
    for sprite: Sprite2D in [_hair.front, _hair.back, _hair.long_underlay]:
        if not is_instance_valid(sprite):
            continue
        var key := sprite.get_instance_id()
        if active:
            if not _original_hair_materials.has(key):
                _original_hair_materials[key] = sprite.material
            var mat: ShaderMaterial = _tuck_materials.get(key)
            if mat == null:
                mat = ShaderMaterial.new()
                mat.shader = HAIR_TUCK_SHADER
                _tuck_materials[key] = mat
            var transform: Transform2D = (
                _actor.parts.Head.global_transform.affine_inverse() * sprite.global_transform
            )
            mat.set_shader_parameter("axis_x", transform.x)
            mat.set_shader_parameter("axis_y", transform.y)
            mat.set_shader_parameter("origin", transform.origin)
            mat.set_shader_parameter("back_view", bool(_hair.back_view))
            sprite.material = mat
        elif _original_hair_materials.has(key):
            sprite.material = _original_hair_materials[key]
            _original_hair_materials.erase(key)


func _restore_hair_materials() -> void:
    if not is_instance_valid(_hair):
        return
    for sprite: Sprite2D in [_hair.front, _hair.back, _hair.long_underlay]:
        if is_instance_valid(sprite) and _original_hair_materials.has(sprite.get_instance_id()):
            sprite.material = _original_hair_materials[sprite.get_instance_id()]
    _original_hair_materials.clear()


func _exit_tree() -> void:
    _restore_hair_materials()
    if is_instance_valid(_lining):
        _lining.queue_free()
    if is_instance_valid(_actor):
        _ear_visibility(false)
    for sprite: Sprite2D in layers.values():
        if is_instance_valid(sprite):
            sprite.queue_free()
    for sprite: Sprite2D in [hood_front, hood_fold]:
        if is_instance_valid(sprite):
            sprite.queue_free()
