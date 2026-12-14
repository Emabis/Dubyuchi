extends RefCounted
## Exact unchanged hair layers for all 52 approved updo styles and five ages.
const PATH = "res://resources/characters/shared_hair/approved_updo_fits.json"
static var _styles: Dictionary = {}
static var _textures: Dictionary = {}
static var _loaded := false

static func get_fit(id: String, age: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary:
			_styles = data.get("styles", {})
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
				push_error("Missing approved updo hair: " + path)
				return {}
			_textures[path] = texture
		result[layer] = _textures[path]
	return result

