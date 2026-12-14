extends Sprite2D
## Wears the approved standing front/back Mermaid outfits on the live age base.
signal changed
const ROOT := "res://assets/characters/clan_clothing/merfolk/mermaid/"
const FRAME := Rect2i(-92, -182, 184, 246)
const META := "mermaid_outfits"
const REGULAR_LAYER_NAMES := [
    "ChildClothing_", "ChildOuterwear", "ChildHood", "HoodInnerFabric",
    "TeenShirt_", "Female_", "Male_", "BodyBaseBra", "BodyBaseShorts",
]
static var _catalog: Dictionary = {}
static var _atlas: Image

var equipped_id := ""
var error_message := ""
var _actor: Node2D
var _hair: Node
var _variant: Node
var _bound_data: Resource
var _hidden: Dictionary = {}
var _queued := false


func _ready() -> void:
    _actor = get_parent()
    centered = false
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    position = Vector2(FRAME.position)
    _hair = _actor.get_node("ChildHair" if _actor.life_stage == "child" else "AgeHair")
    _variant = _actor.get_node_or_null("BodyVariants")
    _actor.appearance_changed.connect(_appearance_changed)
    _hair.changed.connect(_queue_refresh)
    if _variant != null:
        _variant.changed.connect(_queue_refresh)
    _appearance_changed()


func _load_assets() -> bool:
    if _atlas != null:
        return true
    var contents: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "youth-catalog.json"))
    if not contents is Dictionary or not contents.has("looks") or not contents.has("regions"):
        return false
    var path := ROOT + "youth-atlas.png"
    var native: Image
    if ResourceLoader.exists(path, "Texture2D"):
        var imported := load(path) as Texture2D
        if imported != null:
            native = imported.get_image()
    if native == null:
        native = Image.load_from_file(path)
    if native == null or native.is_empty():
        return false
    if native.is_compressed() and native.decompress() != OK:
        return false
    native.convert(Image.FORMAT_RGBA8)
    _atlas = native
    _catalog = contents
    return true


func outfits() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    if _load_assets():
        for id: String in _catalog.looks:
            var item: Dictionary = _catalog.looks[id]
            if item.stage == _actor.life_stage:
                result.append({"id": id, "name": item.name, "collection": item.collection})
    return result


func set_back_view(back: bool) -> void:
    _hair.set_back_view(back)


func is_back_view() -> bool:
    return _hair.back_view


func equip(id: String) -> bool:
    error_message = ""
    if id.is_empty():
        equipped_id = ""
        _restore_layers()
        _save()
        changed.emit()
        return true
    if not _load_assets() or not _catalog.looks.has(id) or _catalog.looks[id].stage != _actor.life_stage:
        error_message = "This Mermaid outfit is unavailable for this life stage."
        return false
    if not _fits_current_body():
        error_message = "Choose the original Teen body fit for this outfit."
        return false
    var frame := _compose(_catalog.looks[id])
    if frame == null:
        error_message = "The Mermaid outfit artwork could not be loaded."
        return false
    equipped_id = id
    _apply(frame)
    _save()
    changed.emit()
    return true


func _fits_current_body() -> bool:
    return _variant == null or not _variant.enabled or _variant.body_size == "Flat"


func _save() -> void:
    if _actor.character_data == null:
        return
    var metadata: Dictionary = _actor.character_data.metadata
    var per_age: Dictionary = metadata.get(META, {}) if metadata.get(META, {}) is Dictionary else {}
    per_age[_actor.life_stage] = equipped_id
    metadata[META] = per_age
    _actor.character_data.emit_changed()


func _appearance_changed() -> void:
    var data: Resource = _actor.character_data
    if data != _bound_data:
        _bound_data = data
        equipped_id = ""
        if data != null and _load_assets():
            var stored: Variant = data.metadata.get(META, {})
            if stored is Dictionary:
                var id := str(stored.get(_actor.life_stage, ""))
                if _catalog.looks.has(id) and _catalog.looks[id].stage == _actor.life_stage:
                    equipped_id = id
    _queue_refresh()


func _queue_refresh() -> void:
    if not _queued:
        _queued = true
        _refresh.call_deferred()


func _refresh() -> void:
    _queued = false
    if equipped_id.is_empty() or not _fits_current_body():
        _restore_layers()
    else:
        var frame := _compose(_catalog.looks[equipped_id])
        if frame != null:
            _apply(frame)
    changed.emit()


func _apply(frame: Image) -> void:
    texture = ImageTexture.create_from_image(frame)
    for node in _actor.find_children("*", "Sprite2D", true, false):
        if node == self or node == _actor.parts.Head:
            continue
        var label := String(node.name)
        var ordinary := REGULAR_LAYER_NAMES.any(func(prefix): return label.begins_with(prefix))
        if ordinary or node in _actor.parts.values():
            if not _hidden.has(node):
                _hidden[node] = node.visibility_layer
            node.visibility_layer = 0


func _restore_layers() -> void:
    texture = null
    for node in _hidden:
        if is_instance_valid(node):
            node.visibility_layer = _hidden[node]
    _hidden.clear()


func _compose(item: Dictionary) -> Image:
    var body := _project_body()
    var frame := body.duplicate() as Image
    # Same narrow visual separation as the approved Teen fitting under footwear.
    if item.stage == "teen":
        frame.fill_rect(Rect2i(91, 166, 2, 16), Color.TRANSPARENT)
    var side := "back" if is_back_view() else "front"
    for step: Dictionary in item.views[side]:
        if step.has("hands"):
            for value: Array in step.hands:
                var box := _rect(value)
                frame.blend_rect(body, box, box.position)
        elif step.has("hand_mask"):
            var mask: Dictionary = step.hand_mask
            var region := _rect(_catalog.regions[mask.asset])
            var at := Vector2i(int(mask.at[0]), int(mask.at[1]))
            var glove := _atlas.get_region(region)
            var skin_region := body.get_region(Rect2i(at, region.size))
            frame.blit_rect_mask(skin_region, glove, Rect2i(Vector2i.ZERO, region.size), at)
        elif _catalog.regions.has(step.asset):
            frame.blend_rect(_atlas, _rect(_catalog.regions[step.asset]), Vector2i(int(step.at[0]), int(step.at[1])))
        else:
            return null
    return frame


func _project_body() -> Image:
    var image := Image.create(FRAME.size.x, FRAME.size.y, false, Image.FORMAT_RGBA8)
    # Read the existing skinned sprites in the rig's draw order. Head, ears and
    # hair stay on their live anchors above the outfit.
    var pieces: Array = _actor.parts.values()
    var relative := _actor.global_transform.affine_inverse()
    for sprite in _actor.rig.find_children("*", "Sprite2D", true, false):
        if sprite == _actor.parts.Head or sprite not in pieces or not sprite.visible or sprite.texture == null:
            continue
        var native: Image = sprite.texture.get_image()
        if native == null:
            continue
        if native.is_compressed():
            native.decompress()
        var transform: Transform2D = relative * sprite.global_transform
        var rect: Rect2 = sprite.get_rect()
        var bounds: Rect2 = (transform * rect).intersection(Rect2(FRAME))
        var inverse := transform.affine_inverse()
        for y in range(floori(bounds.position.y), ceili(bounds.end.y)):
            for x in range(floori(bounds.position.x), ceili(bounds.end.x)):
                var uv := (inverse * Vector2(x + 0.5, y + 0.5) - rect.position) / rect.size
                if uv.x < 0 or uv.x >= 1 or uv.y < 0 or uv.y >= 1:
                    continue
                var pixel := Vector2i(uv * Vector2(native.get_size()))
                if sprite.flip_h:
                    pixel.x = native.get_width() - 1 - pixel.x
                if sprite.flip_v:
                    pixel.y = native.get_height() - 1 - pixel.y
                var color: Color = native.get_pixelv(pixel) * sprite.self_modulate
                if color.a > 0:
                    var at := Vector2i(x, y) - FRAME.position
                    image.set_pixelv(at, color if color.a >= 1.0 else image.get_pixelv(at).blend(color))
    return image


func _rect(values: Array) -> Rect2i:
    return Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3]))
