extends RefCounted
## Native clothing overlays. Body images are read-only; no scaling or body edits.
const BodyArt = preload("res://scripts/characters/body_variants/body_variant_art.gd")
const BaseArt = preload("res://scripts/characters/foundation/base_art.gd")
const PARTS = ["Torso", "UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR"]
const FITS = {"Flat": "Flat", "Slight": "A", "Small": "B", "Medium": "C", "Fuller": "D"}
const IDS = [
	"teen_girl_tee_01",
	"teen_girl_tee_02",
	"teen_girl_tee_03",
	"teen_girl_tee_04",
	"teen_girl_tee_05",
    "teen_girl_tee_06"
]
# Main, shade, highlight, outline. Deliberately limited opaque pixel palettes.
const PALETTES = [
	["d8d8d3", "a6aaa9", "eeeae0", "45484e"],
	["e8e5da", "c1c2bc", "f5f0e3", "292d40"],
	["eee0ba", "ccb992", "fff0d1", "65503c"],
	["81576d", "614051", "a07689", "412d3b"],
	["624337", "483027", "805b48", "31251f"],
	["46777b", "31575c", "68999a", "263c42"]
]
static var cache: Dictionary = {}


static func build(id: String, size: String, back: bool = false) -> Dictionary:
	if id not in IDS or size not in BodyArt.SIZES:
		return {}
	var key = id + ":" + size + ":" + str(back)
	if cache.has(key):
		return cache[key]
	var index = IDS.find(id)
	var base = BaseArt.build("teen")
	var source: Image = base.images.Torso if back else BodyArt.build("teen", size).front.get_image()
	var palette = []
	for html in PALETTES[index]:
		palette.append(Color(html))
	var images = {}
	var textures = {}
	for part in PARTS:
		images[part] = BodyArt.blank_like(source)
	var torso: Image = images.Torso
	var ease = 2 if index == 0 else 1
	var hem = 76 if index == 0 else 74
	for y in range(48, hem):
		var bounds = BodyArt.span(source, y)
		var left = bounds.x - ease
		var right = bounds.y + ease
		# Hems follow the waist, without borrowing the source's lower hand/hip bands.
		if y >= 70:
			left = 15 - ease
			right = 40 + ease
		for x in range(left, right + 1):
			var edge = x == left or x == right or y == hem - 1
			var color = palette[3] if edge else palette[0]
			if not edge and (x == left + 1 or x == right - 1 or y == hem - 2):
				color = palette[1]
			if index == 3 and not edge:
				color = Color("e7deca") if ((y - 49) / 4) % 2 == 0 else palette[0]
			if (
				not edge
				and index == 1
				and y < 56
				and (x < 22 - (y - 48) / 2 or x > 33 + (y - 48) / 2)
			):
				color = Color("252c44")
			torso.set_pixel(x, y, color)
	# Neck openings are garment cutouts; underlying body stays untouched.
	for y in range(48, 54):
		for x in range(21, 35):
			var opening = false
			if back:
				opening = y < 50 and x >= 23 and x <= 32
			elif index in [3, 4]:
				opening = y < 53 and absi(x - 28) < 53 - y
			else:
				opening = (
					y < 51 and x >= 23 - (1 if y == 48 else 0) and x <= 32 + (1 if y == 48 else 0)
				)
			if opening:
				torso.set_pixel(x, y, Color.TRANSPARENT)
	# Collar edging and reference-specific inserts.
	var collar = Color("252c44") if index == 1 else (Color("e7deca") if index == 5 else palette[1])
	for y in range(48, 54):
		for x in range(20, 36):
			if torso.get_pixel(x, y).a == 0:
				continue
			if (
				(x > 0 and torso.get_pixel(x - 1, y).a == 0)
				or (x < 55 and torso.get_pixel(x + 1, y).a == 0)
				or (y > 48 and torso.get_pixel(x, y - 1).a == 0)
			):
				torso.set_pixel(x, y, collar)
	if not back and index == 0:
		# Opaque dark undershirt fills the asymmetric neckline, not bare chest.
		for y in range(48, 53):
			for x in range(29, 38):
				if x >= 30 + (y - 48):
					torso.set_pixel(x, y, Color("28292b"))
		line(torso, Vector2i(20, 49), Vector2i(36, 54), palette[2])
	if index == 4:
		if not back:
			for y in range(49, 57):
				for x in range(28 - (57 - y), 28 + (57 - y)):
					if x >= 21 and x <= 34:
						torso.set_pixel(x, y, Color("f3eddb") if (x + y) % 3 else Color("cbc6b9"))
			for y in [58, 61, 64]:
				dot(torso, 28, y, palette[3])
				dot(torso, 28, y - 1, Color("e5c88d"))
				dot(torso, 29, y - 1, Color("b38b58"))
		for y in range(72, 76):
			for x in range(14, 42):
				if y == 75 and x % 3 == 0:
					continue
				torso.set_pixel(x, y, Color("f3eddb") if (x + y) % 3 else Color("bdb9ac"))
	# Restrained diagonal fabric folds on the shirt, not the underlying body.
	for side in [-1, 1]:
		line(torso, Vector2i(28 + side * 10, 69), Vector2i(28 + side * 7, 71), palette[1])
	if not back:
		graphic(torso, index, palette)
	# Sleeves stay with each original shoulder/elbow parent and its native origin.
	var sleeve_end = 64 if index == 0 else (59 if index in [2, 4] else 62)
	for part in PARTS:
		if part == "Torso":
			continue
		var arm: Image = base.images[part]
		var layer: Image = images[part]
		for y in range(48, sleeve_end):
			var bounds = BodyArt.span(arm, y)
			if bounds.x > bounds.y:
				continue
			var left = bounds.x - 1
			var right = bounds.y + 1
			for x in range(left, right + 1):
				var edge = x == left or x == right or y == sleeve_end - 1
				var color = palette[3] if edge else palette[0]
				if not edge and (x == left + 1 or x == right - 1 or y == sleeve_end - 2):
					color = palette[1]
				if index == 1:
					color = (
						Color("161c30")
						if edge
						else (
							Color("343d59")
							if x == left + 1 or y == sleeve_end - 2
							else Color("252c44")
						)
					)
				if index == 3 and not edge:
					color = Color("e7deca") if ((y - 49) / 4) % 2 == 0 else palette[0]
				if index == 5 and y == sleeve_end - 2:
					color = Color("e7deca")
				layer.set_pixel(x, y, color)
	for part in PARTS:
		textures[part] = ImageTexture.create_from_image(images[part])
	var result = {
		"textures": textures, "images": images, "origin": base.origin, "size": size, "back": back
	}
	cache[key] = result
	return result


static func dot(im: Image, x: int, y: int, color: Color) -> void:
	if (
		x >= 0
		and x < im.get_width()
		and y >= 0
		and y < im.get_height()
		and im.get_pixel(x, y).a > .5
	):
		im.set_pixel(x, y, color)


static func line(im: Image, a: Vector2i, b: Vector2i, color: Color) -> void:
	var steps = maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(steps + 1):
		var p = Vector2(a).lerp(Vector2(b), float(i) / maxi(1, steps)).round()
		dot(im, int(p.x), int(p.y), color)


static func stamp(im: Image, x: int, y: int, rows: Array, color: Color) -> void:
	for j in rows.size():
		for i in rows[j].length():
			if rows[j][i] != ".":
				dot(im, x + i, y + j, color)


static func graphic(im: Image, index: int, p: Array) -> void:
	match index:
		0:
			# Varsity name mark and readable 33 at the actual native shirt resolution.
			stamp(
				im,
				19,
				55,
				["#.#.#.#.#.#.##.##", "#.#.#.#.###.#.#.#", "###.###.#.#.##.##"],
				Color("263958")
			)
			var three = ["####.", "...##", "...##", ".###.", "...##", "...##", "####."]
			stamp(im, 22, 60, three, Color("263958"))
			stamp(im, 29, 60, three, Color("263958"))
		2:
			# Two text-like strokes retain the slogan layout; full script cannot fit 24px.
			stamp(
				im, 21, 54, ["##.#.##.#.##.#", "#..##.#.##..#.", "..##.##.##.#.."], Color("9d6555")
			)
			stamp(
				im,
				21,
				60,
				[
					"...##......##.",
					"..####....###.",
					"...####..###..",
					"....#######...",
					"##...#####....",
					"###########...",
					"..###########.",
					"...##########.",
					"..####..###...",
                    ".####....###.."
				],
				Color("c9787d")
			)
			line(im, Vector2i(28, 65), Vector2i(25, 61), Color("df9693"))
			line(im, Vector2i(28, 65), Vector2i(32, 63), Color("df9693"))
			line(im, Vector2i(28, 65), Vector2i(32, 68), Color("a55060"))
			dot(im, 28, 65, Color("8b8752"))
		3:
			stamp(im, 34, 55, [".#.", "###", ".#.", "#.#"], Color("58919b"))
		5:
			stamp(
				im,
				22,
				55,
				[
					"..###...",
					".##.....",
					"##......",
					"##......",
					"##......",
					".##.....",
                    "..###..."
				],
				Color("e1c17c")
			)
			for at in [Vector2i(33, 56), Vector2i(35, 64), Vector2i(26, 68)]:
				stamp(im, at.x - 1, at.y - 1, [".#.", "###", ".#."], Color("e1c17c"))
			dot(im, 32, 61, Color("e1c17c"))
			dot(im, 30, 65, Color("e1c17c"))
