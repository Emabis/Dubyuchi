extends RefCounted
## Exact user-approved native medium-hair layers. No runtime scaling or redrawing.
const MANIFEST_PATH := "res://resources/characters/shared_hair/approved_medium_fits.json"
static var _styles: Dictionary = {}
static var _textures: Dictionary = {}
static var _loaded := false

static func get_fit(style_id: String, age: String, view: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if data is Dictionary:
			_styles = data.get("styles", {})
	if not _styles.has(style_id):
		return {}
	var ages: Dictionary = _styles[style_id]
	if not ages.has(age) or not ages[age].has(view):
		return {}
	var fit: Dictionary = ages[age][view]
	var path: String = fit.texture
	if not _textures.has(path):
		var texture: Texture2D
		if ResourceLoader.exists(path, "Texture2D"):
			texture = ResourceLoader.load(path, "Texture2D") as Texture2D
		if texture == null and FileAccess.file_exists(path):
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
				texture = ImageTexture.create_from_image(image)
		if texture == null:
			push_error("Missing approved medium-hair sprite: " + path)
			return {}
		_textures[path] = texture
	return {
		"texture": _textures[path],
		"position": Vector2(fit.actor_offset[0], fit.actor_offset[1])
	}

static func mount(sprite: Sprite2D, actor: Node2D, fit: Dictionary) -> void:
	# The review's offsets are in original actor coordinates, not head-anchor space.
	# Converting spaces also preserves fitting under translated/scaled room parents.
	sprite.region_enabled = false
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE
	sprite.position = sprite.get_parent().to_local(actor.to_global(fit.position)).round()


static func mount_rear(actor: Node2D, under: Sprite2D, texture: Texture2D) -> Sprite2D:
	if not is_instance_valid(under):
		under = Sprite2D.new()
		under.name = "MediumHairBehindBody"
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
