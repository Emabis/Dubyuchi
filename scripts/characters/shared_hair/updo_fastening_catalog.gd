extends RefCounted
## Frozen native layers from the final approved reviews; never recolor fastenings.
const PATH := "res://resources/characters/shared_hair/approved_updo_fastenings.json"
static var _data: Dictionary = {}
static var _textures: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data

static func record(age: String, id: String) -> Dictionary:
	return data().records.get(age + "__" + id, {})

static func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		var tex: Texture2D
		if ResourceLoader.exists(path, "Texture2D"):
			tex = load(path) as Texture2D
		if tex == null and FileAccess.file_exists(path):
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
				tex = ImageTexture.create_from_image(image)
		assert(tex != null, "Missing approved fastening: " + path)
		_textures[path] = tex
	return _textures[path]
