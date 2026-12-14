extends RefCounted
const PATH = "res://resources/characters/approved_hats/catalog.json"
const SPRITES = preload("res://resources/characters/approved_hats/sprites.res")
static var _data: Dictionary = {}
static var _raw: Dictionary = {}
static var _blocks: Dictionary = {}
static var _tinted: Dictionary = {}
static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data
static func valid_hat(id: String) -> bool:
	return id.is_empty() or data().hats.has(id)
static func age_hair_ramp(color: String) -> PackedColorArray:
	var palette: Dictionary = data().colors[color]
	return PackedColorArray([Color(palette["2f1912"]), Color(palette["592a1a"]),
		Color(palette["844126"]), Color(palette["a2532d"])])
static func texture(ref: Variant, color: String = "", gray: bool = false,
		afro_ramp := PackedColorArray(), gray_base := Color.TRANSPARENT) -> Texture2D:
	if ref == null:
		return null
	var key: String = ref.asset
	if not _raw.has(key):
		var info: Array = SPRITES.layouts[key]
		var b: int = int(info[0])
		if not _blocks.has(b):
			if _blocks.size() >= 2:
				_blocks.erase(_blocks.keys()[0])
			_blocks[b] = SPRITES.blocks[b].decompress(int(SPRITES.sizes[b]), FileAccess.COMPRESSION_ZSTD)
		var indices: PackedByteArray = _blocks[b]
		if indices.is_empty():
			push_error("Cannot decode approved hat sprites")
			return null
		var rgba := PackedByteArray()
		rgba.resize(int(info[2]) * int(info[3]) * 4)
		for i in rgba.size() / 4:
			var at: int = indices[int(info[1]) + i] * 4
			for channel in 4:
				rgba[i * 4 + channel] = SPRITES.palette[at + channel]
		if _raw.size() >= 192:
			_raw.erase(_raw.keys()[0])
		_raw[key] = ImageTexture.create_from_image(Image.create_from_data(int(info[2]), int(info[3]), false, Image.FORMAT_RGBA8, rgba))
	if color.is_empty() or (color == "Brown" and not gray):
		return _raw[key]
	var ck := key + color + str(gray) + str(afro_ramp) + gray_base.to_html()
	if _tinted.has(ck):
		return _tinted[ck]
	var im: Image = _raw[key].get_image()
	var pixels := im.get_data()
	var palette: Dictionary = data().colors.get(color, data().colors.Brown)
	var base := Color(palette.a2532d) if gray_base.a == 0.0 else gray_base
	var base_rgb := [base.r8, base.g8, base.b8]
	for i in range(0, pixels.size(), 4):
		if not pixels[i + 3]:
			continue
		if gray:
			var lum := (float(pixels[i]) * .299 + float(pixels[i + 1]) * .587 + float(pixels[i + 2]) * .114) / 255.0
			if not afro_ramp.is_empty():
				var tone := int(lum >= 0.20) + int(lum >= 0.57) + int(lum >= 0.875)
				var shade := afro_ramp[tone]
				pixels[i] = shade.r8
				pixels[i + 1] = shade.g8
				pixels[i + 2] = shade.b8
			else:
				for k in 3:
					pixels[i + k] = roundi(base_rgb[k] * lum)
		else:
			var hex := "%02x%02x%02x" % [pixels[i], pixels[i + 1], pixels[i + 2]]
			if palette.has(hex):
				for k in 3:
					pixels[i + k] = str(palette[hex]).substr(k * 2, 2).hex_to_int()
	var tex := ImageTexture.create_from_image(Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, pixels))
	if _tinted.size() >= 96:
		_tinted.erase(_tinted.keys()[0])
	_tinted[ck] = tex
	return tex
