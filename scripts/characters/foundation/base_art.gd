extends RefCounted
## Deterministic native-pixel import of approved art, used by real Sprite2Ds.
## Source sheets stay untouched. Part masks partition every body pixel once.
const Profiles = preload("res://scripts/characters/foundation/base_profiles.gd")
const BODY = preload("res://assets/characters/foundation/approved_bodies.png")
const HORNS = preload("res://assets/characters/foundation/approved_horns.png")
const ROUND = preload("res://assets/body_parts/05_ear_round.png")
const POINTED = preload("res://assets/body_parts/04_ear_pointed.png")
const NAMES := [
	"Head",
	"Neck",
	"Torso",
	"UpperArmL",
	"LowerArmL",
	"HandL",
	"UpperArmR",
	"LowerArmR",
	"HandR",
	"ThighL",
	"CalfL",
	"FootL",
	"ThighR",
	"CalfR",
    "FootR"
]
static var cache := {}


static func owner(p: Vector2i, d: Dictionary) -> String:
	if p.y < d.head_end:
		return "Head"
	if p.y < d.head_end + 8:
		return "Neck"
	if p.y < d.arm_end:
		var inset := lerpf(
			6.0, -7.0, clampf(float(p.y - d.head_end) / float(d.arm_end - d.head_end), 0, 1)
		)
		var edge := float(d.arm_inner) + inset
		if p.x < edge or p.x > 2 * d.center - edge:
			var side := "L" if p.x < d.center else "R"
			if p.y < d.elbow:
				return "UpperArm" + side
			if p.y < d.wrist:
				return "LowerArm" + side
			return "Hand" + side
	if p.y < d.hip:
		return "Torso"
	var side := "L" if p.x < d.center else "R"
	if p.y < d.knee:
		return "Thigh" + side
	if p.y < d.foot:
		return "Calf" + side
	return "Foot" + side


static func body_color(c: Color) -> Color:
	if maxf(c.r, maxf(c.g, c.b)) > 0.53:
		return Color.TRANSPARENT
	if c.get_luminance() < 0.085:
		return Color(0.12, 0.10, 0.09, 1)
	# Three flat tintable tones, not smooth source shading. Same self_modulate
	# skin approach as the existing toddler; skin is never baked into parts.
	var shade := 1.0 if c.get_luminance() > 0.17 else 0.78
	return Color(shade, shade, shade, 1)


static func build(stage: String) -> Dictionary:
	if cache.has(stage):
		return cache[stage]
	var d := Profiles.profile(stage)
	if d.is_empty():
		return {}
	var source := BODY.get_image()
	var w := ceili(float(d.right - d.left) / 4.0)
	var h := ceili(float(Profiles.FLOOR_Y - d.top) / 4.0)
	var parts := {}
	var complete := Image.create(w, h, false, Image.FORMAT_RGBA8)
	complete.fill(Color.TRANSPARENT)
	for key in NAMES:
		var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
		im.fill(Color.TRANSPARENT)
		parts[key] = im
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var at := Vector2i(d.left + x * 4 + 4, mini(d.top + y * 4 + 4, Profiles.FLOOR_Y - 1))
			var c := body_color(source.get_pixelv(at))
			if c.a == 0:
				continue
			for dy in mini(2, h - y):
				for dx in mini(2, w - x):
					parts[owner(at, d)].set_pixel(x + dx, y + dy, c)
					complete.set_pixel(x + dx, y + dy, c)
	var origin := Vector2(-float(d.center - d.left) / 4.0, -h).round()
	var textures := {}
	for key in parts:
		textures[key] = ImageTexture.create_from_image(parts[key])
	var result := {
		"textures": textures,
		"images": parts,
		"complete": complete,
		"origin": origin,
		"height": h,
		"width": w,
		"profile": d
	}
	result.horns = horn_parts(d)
	result.human_ear = ear_texture(ROUND, Vector2i(6, 8))
	result.elf_ear = ear_texture(POINTED, Vector2i(12, 10))
	# Anchor to actual head pixels, not the canvas containing the arms/body.
	var head: Image = parts.Head
	var head_bounds := head.get_used_rect()
	var ear_y := head_bounds.position.y + roundi(head_bounds.size.y * 0.62)
	var left := head.get_width()
	var right := -1
	for x in head.get_width():
		if head.get_pixel(x, ear_y).a > 0:
			left = mini(left, x)
			right = maxi(right, x)
	result.ear_edges = [origin + Vector2(left, ear_y), origin + Vector2(right + 1, ear_y)]
	cache[stage] = result
	return result


static func ear_texture(texture: Texture2D, size: Vector2i) -> ImageTexture:
	var source := texture.get_image()
	var bounds := source.get_used_rect()
	var result := source.get_region(bounds)
	result.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
	# Alpha only 0/1 so nearest rendering cannot introduce fuzzy edges.
	for y in result.get_height():
		for x in result.get_width():
			var c := result.get_pixel(x, y)
			if c.a < 0.5:
				c = Color.TRANSPARENT
			else:
				c = (
					Color(0.18, 0.15, 0.12, 1)
					if c.get_luminance() < 0.35
					else Color(0.88, 0.88, 0.88, 1)
				)
			result.set_pixel(x, y, c)
	result.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(result)


static func horn_parts(d: Dictionary) -> Array:
	var result := []
	var source := HORNS.get_image()
	for key in ["horn_left", "horn_right"]:
		var r: Rect2i = d[key]
		var w := ceili(r.size.x / 4.0)
		var h := ceili(r.size.y / 4.0)
		var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
		im.fill(Color.TRANSPARENT)
		# Exact approved source region plus a root-side polygon excludes the head.
		for y in h:
			for x in w:
				var uv := Vector2((x + 0.5) / w, (y + 0.5) / h)
				var inner := uv.x if key == "horn_left" else 1.0 - uv.x
				if inner > 0.78 and uv.y > 0.67:
					continue
				var c := source.get_pixel(
					r.position.x + mini(x * 4 + 2, r.size.x - 1),
					r.position.y + mini(y * 4 + 2, r.size.y - 1)
				)
				if maxf(c.r, maxf(c.g, c.b)) > 0.58:
					continue
				if c.get_luminance() < 0.30:
					var near_core := false
					for oy in range(-1, 2):
						for ox in range(-1, 2):
							var sample_at := Vector2i(
								r.position.x + clampi((x + ox) * 4 + 2, 0, r.size.x - 1),
								r.position.y + clampi((y + oy) * 4 + 2, 0, r.size.y - 1)
							)
							var neighbor := source.get_pixelv(sample_at)
							if (
								neighbor.get_luminance() > 0.30
								and neighbor.get_luminance() < 0.58
								and neighbor.r > neighbor.b
							):
								near_core = true
					if not near_core:
						continue
				if c.get_luminance() < 0.09:
					c = Color("1a1412")
				elif c.get_luminance() > 0.34:
					c = Color("85746a")
				else:
					c = Color("574941")
				im.set_pixel(x, y, c)
		keep_largest_component(im)
		# Restore a continuous one-native-pixel outline after alpha keying.
		var silhouette := im.duplicate()
		for y in h:
			for x in w:
				if silhouette.get_pixel(x, y).a == 0:
					continue
				for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var at: Vector2i = Vector2i(x, y) + offset
					if (
						at.x < 0
						or at.y < 0
						or at.x >= w
						or at.y >= h
						or silhouette.get_pixelv(at).a == 0
					):
						im.set_pixel(x, y, Color("1a1412"))
						break
		var pos := (
			Vector2(
				float(r.position.x - d.horn_center) / 4.0,
				float(r.position.y - Profiles.FLOOR_Y) / 4.0
			)
			. round()
		)
		result.append({"texture": ImageTexture.create_from_image(im), "position": pos, "image": im})
	return result


static func keep_largest_component(im: Image) -> void:
	var seen := {}
	var largest: Array = []
	for y in im.get_height():
		for x in im.get_width():
			var start := Vector2i(x, y)
			if seen.has(start) or im.get_pixelv(start).a == 0:
				continue
			var queue: Array = [start]
			var component: Array = []
			seen[start] = true
			var index := 0
			while index < queue.size():
				var p: Vector2i = queue[index]
				index += 1
				component.append(p)
				for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var n: Vector2i = p + offset
					if (
						n.x < 0
						or n.y < 0
						or n.x >= im.get_width()
						or n.y >= im.get_height()
						or seen.has(n)
					):
						continue
					if im.get_pixelv(n).a > 0:
						seen[n] = true
						queue.append(n)
			if component.size() > largest.size():
				largest = component
	var keep := {}
	for p in largest:
		keep[p] = true
	for p in seen:
		if not keep.has(p):
			im.set_pixelv(p, Color.TRANSPARENT)
