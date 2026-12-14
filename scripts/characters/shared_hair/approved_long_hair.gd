extends RefCounted
## Exact native layers approved in the long-hair review, including revised Straight05.
const PATH = "res://resources/characters/shared_hair/approved_long_fits.json"
static var _styles: Dictionary = {}
static var _textures: Dictionary = {}
static var _loaded := false
static var _review_ids: Array = []

static func get_fit(id: String, age: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary:
			_styles = data.get("styles", {})
			_review_ids = data.get("installed_review_ids", [])
	if not _styles.has(id) or not _styles[id].has(age):
		return {}
	var fit: Dictionary = _styles[id][age]
	var result: Dictionary = {}
	for layer in fit:
		var path: String = fit[layer].texture
		if not _textures.has(path):
			var texture: Texture2D
			if ResourceLoader.exists(path, "Texture2D"):
				texture = ResourceLoader.load(path, "Texture2D") as Texture2D
			if texture == null and FileAccess.file_exists(path):
				var image := Image.new()
				if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
					texture = ImageTexture.create_from_image(image)
			if texture == null:
				push_error("Missing approved long hair: " + path)
				return {}
			_textures[path] = texture
		result[layer] = _textures[path]
	return result

static func mount_underlay(actor: Node2D, under: Sprite2D, texture: Texture2D) -> Sprite2D:
	if not is_instance_valid(under):
		under = Sprite2D.new()
		under.name = "LongHairBehindBody"
		actor.add_child(under)
		actor.move_child(under, 0)
	under.centered = false
	under.region_enabled = false
	under.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	under.position = Vector2(-60, -154)
	under.scale = Vector2.ONE
	under.z_index = 0
	under.texture = texture
	return under


static func is_layer_review(id: String) -> bool:
	get_fit(id, "child")
	return id in _review_ids
