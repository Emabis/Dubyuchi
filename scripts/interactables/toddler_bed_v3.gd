extends "res://scripts/interactables/bed_interactable.gd"
## Separate art-only bed version. The inherited sleep flow, timing, anchors,
## live character rig and coverage shader remain the original implementation.
const NEW_BASE = preload("res://assets/furniture/toddler_bed_v3/frame.png")
const NEW_PILLOW = preload("res://assets/furniture/toddler_bed_v3/pillow.png")
const NEW_BLANKETS = [
	preload("res://assets/furniture/toddler_bed_v3/blanket_0.png"),
	preload("res://assets/furniture/toddler_bed_v3/blanket_1.png"),
	preload("res://assets/furniture/toddler_bed_v3/blanket_2.png"),
	preload("res://assets/furniture/toddler_bed_v3/blanket_3.png"),
]
const FRONT_FRAME = preload("res://assets/furniture/toddler_bed_v3/frame_front.png")
const MOTIFS = {
	"daisy": preload("res://assets/furniture/toddler_bed_v3/daisy.png"),
	"rocket": preload("res://assets/furniture/toddler_bed_v3/rocket.png"),
	"star": preload("res://assets/furniture/toddler_bed_v3/star.png")
}
@export_enum("plain", "daisies", "rockets") var blanket_design: String = "plain"
var _variant_textures: Dictionary = {}


func set_variants(
	new_frame: String, new_pillow: String, new_blanket: String, announce: bool = true
) -> void:
	super.set_variants(new_frame, new_pillow, new_blanket, announce)
	bed_base.texture = _tinted(NEW_BASE, "frame", frame_variant)
	pillow.texture = _tinted(NEW_PILLOW, "pillow", pillow_variant)
	get_node("FrameFront").texture = _tinted(FRONT_FRAME, "frame", frame_variant)
	pillow.position = Vector2(0, -8)


func _refresh_blanket_texture() -> void:
	if blanket_front == null or blanket_variant.is_empty():
		return
	blanket_front.texture = _blanket_texture(_blanket_frame)
	blanket_back.visible = false
	_update_sleep_blanket_coverage()


func _tinted(source: Texture2D, part: String, variant: String) -> Texture2D:
	var key = "%s/%s/%s" % [source.resource_path, part, variant]
	if _variant_textures.has(key):
		return _variant_textures[key]
	var defaults = {"frame": "light_wood", "pillow": "white", "blanket": "green"}
	if variant == defaults[part]:
		_variant_textures[key] = source
		return source
	var targets = {
		"cream": Color("ebd1b1"),
		"light_wood": Color("c48c48"),
		"dark_wood": Color("795239"),
		"white": Color("eee9dc"),
		"pink": Color("d79da6"),
		"gray": Color("969a9c"),
		"green": Color("619f98"),
		"blue": Color("6c94b6"),
		"red": Color("b96862"),
		"plain": Color("c5b49c"),
		"stars": Color("56728f"),
		"dots": Color("cda971"),
		"patterned": Color("b8a0bb")
	}
	var image = source.get_image().duplicate()
	var target: Color = targets.get(variant, Color.WHITE)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var c = image.get_pixel(x, y)
			if c.a < 0.99:
				continue
			var selected = (
				(c.r > c.g * 1.18 and c.g > 0.15 and c.r > 0.3)
				if part == "frame"
				else ((c.g > c.r * 1.1) if part == "blanket" else c.r > 0.6)
			)
			if not selected:
				continue
			var value: float = (c.r + c.g + c.b) / 3.0
			var shade: float = (
				0.72
				if value < 0.38
				else (0.87 if value < 0.54 else (1.0 if value < 0.72 else 1.13))
			)
			var replacement: Color = target * shade
			replacement.a = 1.0
			image.set_pixel(x, y, replacement.clamp())
	var result = ImageTexture.create_from_image(image)
	# Distinct keys keep the inherited coverage cache valid across variants.
	result.resource_path = "v3://" + key
	_variant_textures[key] = result
	return result


func set_blanket_design(design: String) -> void:
	blanket_design = design if design in ["plain", "daisies", "rockets"] else "plain"
	persistent_state["blanket_design"] = blanket_design
	_refresh_blanket_texture()


func get_persistent_state() -> Dictionary:
	var result = super.get_persistent_state()
	result["blanket_design"] = blanket_design
	return result


func apply_persistent_state(state: Dictionary) -> void:
	super.apply_persistent_state(state)
	set_blanket_design(String(state.get("blanket_design", "plain")))


func _blanket_texture(index: int) -> Texture2D:
	var source: Texture2D = NEW_BLANKETS[index]
	var key = "cloth/%s/%s/%s" % [index, blanket_variant, blanket_design]
	if _variant_textures.has(key):
		return _variant_textures[key]
	var image = source.get_image().duplicate()
	image.resize(48, 95, Image.INTERPOLATE_NEAREST)
	var palette = [
		Color("2e5753"), Color("40817c"), Color("619f98"), Color("77b2a6"), Color("b7cbae")
	]
	var shades = [0.52, 0.79, 1.0, 1.16, 1.0]
	var colors = {
		"green": Color("619f98"),
		"cream": Color("cdbb99"),
		"blue": Color("678da8"),
		"pink": Color("cf909e"),
		"red": Color("b56d65"),
		"stars": Color("425b7b"),
		"dots": Color("c2a46c"),
		"plain": Color("b6b39e")
	}
	var base: Color = colors.get(blanket_variant, colors.green)
	var motifs = []
	if blanket_design == "daisies":
		for pos in [
			Vector2i(13, 44), Vector2i(29, 45), Vector2i(21, 56), Vector2i(11, 65), Vector2i(32, 64)
		]:
			motifs.append(["daisy", pos])
	elif blanket_design == "rockets":
		for pos in [Vector2i(13, 46), Vector2i(29, 59)]:
			motifs.append(["rocket", pos])
		for pos in [Vector2i(30, 45), Vector2i(11, 61), Vector2i(23, 65)]:
			motifs.append(["star", pos])
	elif blanket_variant == "stars":
		for pos in [
			Vector2i(13, 44), Vector2i(29, 45), Vector2i(21, 56), Vector2i(11, 65), Vector2i(32, 64)
		]:
			motifs.append(["star", pos])
	var images = {}
	for name in MOTIFS:
		images[name] = MOTIFS[name].get_image()
	for y in range(95):
		for x in range(48):
			var c = image.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var shade = palette.find(c)
			if shade < 0:
				continue
			var replacement: Color = (
				c
				if blanket_variant == "green"
				else ((base.lightened(0.55)) if shade == 4 else (base * shades[shade]).clamp())
			)
			# Reuse one pattern field on every cloth pose. Small fabric-coordinate
			# shifts and crease shading keep motifs attached to the folded surface.
			if shade < 4:
				var fabric = Vector2i(x, y)
				if index > 0 and y < 52:
					fabric.y += roundi(float(index) * float(x - 7) / 34.0)
				for item in motifs:
					var texture: Image = images[item[0]]
					var uv = fabric - item[1] + texture.get_size() / 2
					if (
						uv.x >= 0
						and uv.y >= 0
						and uv.x < texture.get_width()
						and uv.y < texture.get_height()
					):
						var pattern = texture.get_pixelv(uv)
						if pattern.a > 0.5:
							replacement = (pattern * minf(1.0, shades[shade])).clamp()
				if (
					blanket_variant == "dots"
					and blanket_design == "plain"
					and posmod(fabric.x, 8) == 2
					and posmod(fabric.y, 9) == 3
				):
					replacement = Color("eee1b9") * minf(1.0, shades[shade])
			replacement.a = 1.0
			image.set_pixel(x, y, replacement)
	image.resize(192, 380, Image.INTERPOLATE_NEAREST)
	var result = ImageTexture.create_from_image(image)
	result.resource_path = "v3://" + key
	_variant_textures[key] = result
	return result
