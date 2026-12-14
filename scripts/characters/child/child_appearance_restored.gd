extends Node2D
## Restored approved eye shape and brows; independent appearance choices.
signal changed
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const ROOT := "res://assets/characters/child/face/restored/"
const EYE_COLORS: Array[String] = ["Green", "Brown", "Blue", "Hazel", "Dark Brown"]
const HAIR_COLORS: Array[String] = [
	"Blonde", "Strawberry Blonde", "Dark Brown", "Black", "Brown", "Ginger", "Light Brown"
]
const BROW_NAMES: Array[String] = [
	"Neutral", "Soft", "Raised", "Worried", "Sad", "Angry", "Happy", "Sleepy", "Shy", "Strong"
]
# Native body-canvas mounts recovered from the supplied lossless captures.
const EYE_MOUNT := Vector2(12, 27)
const BROW_MOUNT := Vector2(9, 17)
var eye_color: String = "Blue"
var hair_color: String = "Brown"
var eyebrow_id: int = 1
var _actor: Node
var _hair: Node
var eyes: Sprite2D
var brows: Sprite2D
var _blue: Image
var _brow_textures: Array[Texture2D] = []
var _eye_cache: Dictionary = {}
var _hair_cache: Dictionary = {}
var _bound_data: Resource


func _ready() -> void:
	_actor = get_parent()
	if _actor.get("life_stage") != "child":
		return
	if _actor.is_node_ready():
		_bind()
	else:
		_actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _image(path: String) -> Image:
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return image
	if ResourceLoader.exists(path, "Texture2D"):
		var texture: Texture2D = load(path)
		if texture != null:
			return texture.get_image()
	push_error("Missing restored Child appearance asset: " + path)
	return null


func _bind() -> void:
	if is_instance_valid(eyes):
		return
	var head: Sprite2D = _actor.get("parts")["Head"]
	var head_joint: Node2D = _actor.get("joints")["HeadJoint"]
	var anchor := Node2D.new()
	anchor.name = "RestoredChildFace"
	anchor.z_index = 1
	head_joint.add_child(anchor)
	# Eyes/brows sit above the head, below the existing front hair as in the previews.
	head_joint.move_child(anchor, head.get_index() + 1)
	eyes = Sprite2D.new()
	eyes.name = "ApprovedEyes"
	brows = Sprite2D.new()
	brows.name = "ApprovedBrows"
	for sprite: Sprite2D in [eyes, brows]:
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anchor.add_child(sprite)
	eyes.position = head.position + EYE_MOUNT
	brows.position = head.position + BROW_MOUNT
	_blue = _image(ROOT + "approved_eyes_blue.png")
	for i in range(1, 11):
		var image: Image = _image(ROOT + "approved_brows_%02d.png" % i)
		_brow_textures.append(ImageTexture.create_from_image(image) if image != null else null)
	_hair = _actor.get_node_or_null("ChildHair")
	if _hair != null:
		_hair.connect("changed", _refresh)
	_actor.connect("appearance_changed", _on_actor_changed)
	_sync_bound_data()
	_refresh()


func set_eye_color(value: String) -> bool:
	if value not in EYE_COLORS:
		return false
	eye_color = value
	_store("eye_color", value)
	_refresh()
	return true


func set_hair_color(value: String) -> bool:
	if value not in HAIR_COLORS:
		return false
	hair_color = value
	_store("hair_color", value)
	_refresh()
	return true


func set_eyebrow(value: int) -> bool:
	if value < 1 or value > 10:
		return false
	eyebrow_id = value
	_store("eyebrow_id", "BROW_%02d" % value)
	_refresh()
	return true


func _store(key: String, value: Variant) -> void:
	var data: Resource = _actor.get("character_data")
	if data != null:
		var metadata_value: Dictionary = data.get("metadata")
		metadata_value[key] = value
		data.emit_changed()


func _sync_bound_data() -> void:
	var data: Resource = _actor.get("character_data")
	if data == _bound_data:
		return
	_bound_data = data
	if data == null:
		return
	var values: Dictionary = data.get("metadata")
	var ec: String = str(values.get("eye_color", "Blue"))
	var hc: String = str(values.get("hair_color", "Brown"))
	var bi: int = str(values.get("eyebrow_id", "BROW_01")).trim_prefix("BROW_").to_int()
	eye_color = ec if ec in EYE_COLORS else "Blue"
	hair_color = hc if hc in HAIR_COLORS else "Brown"
	eyebrow_id = clampi(bi, 1, 10)


func _on_actor_changed() -> void:
	_sync_bound_data()
	_refresh()


func _eye_texture() -> Texture2D:
	if _eye_cache.has(eye_color):
		return _eye_cache[eye_color]
	if _blue == null:
		return null
	var im: Image = _blue.duplicate()
	# Only the blue iris pixels change. Eye silhouette, whites and lashes stay exact.
	var tone: Vector3 = (
		{
			"Green": Vector3(0.27, 0.48, 0.91),
			"Brown": Vector3(0.068, 0.62, 0.70),
			"Hazel": Vector3(0.13, 0.58, 0.91),
			"Dark Brown": Vector3(0.064, 0.52, 0.47)
		}
		. get(eye_color, Vector3.ZERO)
	)
	if eye_color != "Blue":
		for y in im.get_height():
			for x in im.get_width():
				var c: Color = im.get_pixel(x, y)
				if c.a > 0 and c.b > c.r + 0.035 and c.g > c.r + 0.02:
					im.set_pixel(x, y, Color.from_hsv(tone.x, tone.y, c.v * tone.z, c.a))
	var texture := ImageTexture.create_from_image(im)
	_eye_cache[eye_color] = texture
	return texture


func _hair_texture(source: Texture2D) -> Texture2D:
	if hair_color == "Brown":
		return source
	var key: String = str(source.get_instance_id()) + ":" + hair_color
	if _hair_cache.has(key):
		return _hair_cache[key]
	var im: Image = source.get_image().duplicate()
	# Keep every original alpha/edge pixel and its relative shading.
	var tone: Vector3 = {
		"Blonde": Vector3(0.115, 0.55, 1.36),
		"Strawberry Blonde": Vector3(0.073, 0.48, 1.22),
		"Dark Brown": Vector3(0.064, 0.61, 0.57),
		"Black": Vector3(0.61, 0.15, 0.34),
		"Ginger": Vector3(0.051, 0.77, 1.12),
		"Light Brown": Vector3(0.087, 0.47, 1.02)
	}[hair_color]
	for y in im.get_height():
		for x in im.get_width():
			var c: Color = im.get_pixel(x, y)
			if c.a == 0:
				continue
			var saturation: float = tone.y * (0.78 + 0.22 * c.s)
			im.set_pixel(x, y, Color.from_hsv(tone.x, saturation, minf(c.v * tone.z, 0.94), c.a))
	var texture := ImageTexture.create_from_image(im)
	_hair_cache[key] = texture
	return texture


func _refresh() -> void:
	if not is_instance_valid(eyes):
		return
	var back: bool = _hair != null and bool(_hair.get("back_view"))
	eyes.texture = _eye_texture()
	eyes.visible = not back
	brows.texture = _brow_textures[eyebrow_id - 1]
	var skin := SkinPalettes.outline_tone(_actor.get("skin_tone"))
	brows.self_modulate = Color("090c0e") if skin.get_luminance() < 0.25 else Color("24323a")
	brows.visible = not back
	if _hair != null:
		var cache: Dictionary = _hair.get("_cache")
		for view: String in ["front", "back"]:
			var path: String = _hair.call("asset_path", view)
			var original: Texture2D = cache.get(path) as Texture2D
			var sprite: Sprite2D = _hair.get(view)
			if original != null and sprite != null:
				sprite.texture = _hair_texture(original)
		var under: Sprite2D = _hair.get("long_underlay")
		if is_instance_valid(under):
			var front: Sprite2D = _hair.get("front")
			under.texture = front.texture
		if _hair.has_method("refresh_short_rear"):
			_hair.refresh_short_rear(self)
		if _hair.has_method("refresh_long_rear"):
			_hair.refresh_long_rear(self)
		if _hair.has_method("refresh_medium_rear"):
			_hair.refresh_medium_rear(self)
	changed.emit()
