extends CharacterBody2D
## Approved sitting Baby on the shared native 64 px grid.
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const ART_ROOT := "res://assets/characters/sitting_baby/"
const SOURCE_ROLES := {
    "372417": "outline",
    "855333": "crease",
    "ba8354": "shadow",
    "d9a066": "base",
    "e3b27a": "highlight",
}

var facing := "front"
var skin_id := "tan_gold"
var has_hair := true
var equipped: Dictionary = {"diaper": "basic_diaper", "one_piece": "basic_onesie"}
var _fit: Dictionary = {}
var _sprites: Dictionary = {}
var _textures: Dictionary = {}


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var file := ART_ROOT + "fitting.json"
    _fit = JSON.parse_string(FileAccess.get_file_as_string(file))
    for entry: Dictionary in _fit.layers:
        var sprite := Sprite2D.new()
        sprite.name = entry.id
        sprite.centered = false
        sprite.position = -Vector2(_fit.origin[0], _fit.origin[1])
        add_child(sprite)
        _sprites[entry.id] = sprite
    _refresh()


func bind_character(data: Resource) -> void:
    var tone := SkinPalettes.character_color(data)
    var id := SkinPalettes.palette_id(tone)
    set_skin(id if not id.is_empty() else "tan_gold")


func set_skin(id: String) -> bool:
    if not SkinPalettes.RAMPS.has(id):
        return false
    skin_id = id
    _refresh()
    return true


func set_facing(direction: String) -> bool:
    if not _fit.views.has(direction):
        return false
    facing = direction
    _refresh()
    return true


func set_hair(enabled: bool) -> void:
    has_hair = enabled
    _refresh()


func set_equipment(slot: String, id: String) -> bool:
    if not _fit.slots.has(slot):
        return false
    if id.is_empty():
        equipped.erase(slot)
    elif not _fit.items.has(id) or _fit.items[id].slot != slot:
        return false
    else:
        equipped[slot] = id
    _refresh()
    return true


func attachment(id: String) -> Vector2:
    var point: Array = _fit.views[facing].anchors[id]
    return Vector2(point[0] - _fit.origin[0], point[1] - _fit.origin[1])


func skin_colors() -> Dictionary:
    var ramp := SkinPalettes.ramp_for(skin_id, "baby")
    var outline_base: Color = ramp.outline_base
    ramp.outline = outline_base * Color(55.0 / 217, 36.0 / 160, 23.0 / 102, 1.0)
    ramp.crease = outline_base * Color(133.0 / 217, 83.0 / 160, 51.0 / 102, 1.0)
    return ramp


func _refresh() -> void:
    if _sprites.is_empty():
        return
    var colors := skin_colors()
    var view: Dictionary = _fit.views[facing]
    for entry: Dictionary in _fit.layers:
        var sprite: Sprite2D = _sprites[entry.id]
        var filename: String = view.layers.get(entry.id, "")
        if entry.kind == "slot":
            var item_id: String = equipped.get(entry.id, "")
            filename = _fit.items[item_id].views[facing] if not item_id.is_empty() else ""
        if filename.is_empty() or (entry.kind == "hair" and not has_hair):
            sprite.hide()
            continue
        sprite.texture = _variant(filename, entry.kind == "skin", colors)
        sprite.show()


func _variant(filename: String, uses_skin: bool, colors: Dictionary) -> Texture2D:
    var key := filename + "/" + skin_id if uses_skin else filename
    if _textures.has(key):
        return _textures[key]
    var path := ART_ROOT + filename
    var image: Image
    if filename.begins_with("../resting_baby/") and has_method("rest_png"):
        image = call("rest_png", filename.trim_prefix("../"))
    elif ResourceLoader.exists(path, "Texture2D"):
        var source := load(path) as Texture2D
        if source != null:
            image = source.get_image()
    else:
        image = Image.load_from_file(path)
    if image == null:
        return null
    if uses_skin:
        image.convert(Image.FORMAT_RGBA8)
        var bounds := image.get_used_rect()
        for y in range(bounds.position.y, bounds.end.y):
            for x in range(bounds.position.x, bounds.end.x):
                var pixel := image.get_pixel(x, y)
                if pixel.a8 == 0:
                    continue
                var role: String = SOURCE_ROLES.get(pixel.to_html(false), "")
                if not role.is_empty():
                    image.set_pixel(x, y, colors[role])
    var texture := ImageTexture.create_from_image(image)
    _textures[key] = texture
    return texture
