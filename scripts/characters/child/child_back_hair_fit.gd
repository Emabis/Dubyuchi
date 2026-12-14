extends RefCounted


## Back-only pixel fitting. Source PNGs and front textures are never changed.
## The approved head alpha defines the required wrap, not an invented ellipse.
static func build(source: Image, head: Image, size: Vector2i, top: int) -> Image:
	var crop := source.get_region(source.get_used_rect())
	var raw := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var mass_x := 0.0
	var count := 0
	for y in size.y:
		for x in size.x:
			var c := crop.get_pixel(x * crop.get_width() / size.x, y * crop.get_height() / size.y)
			raw.set_pixel(x, y, c)
			if c.a > 0:
				mass_x += x
				count += 1
	var left := roundi(47.5 - mass_x / count)
	var base_y := 23 + top
	var first := []
	var last := []
	var edge_left := []
	var edge_right := []
	var bounds := head.get_used_rect()
	var head_left := 48 - bounds.size.x / 2
	for y in size.y:
		var l := size.x
		var r := -1
		for x in size.x:
			if raw.get_pixel(x, y).a > 0:
				l = mini(l, x)
				r = maxi(r, x)
		first.append(l)
		last.append(r)
		var hl := 96
		var hr := -1
		var head_y := base_y + y - 23 + bounds.position.y
		if head_y >= bounds.position.y and head_y < bounds.end.y:
			for x in range(bounds.position.x, bounds.end.x):
				if head.get_pixel(x, head_y).a > 0:
					hl = mini(hl, head_left + x - bounds.position.x)
					hr = maxi(hr, head_left + x - bounds.position.x)
		edge_left.append(mini(left + l, hl - 1) if hr >= 0 else left + l)
		edge_right.append(maxi(left + r, hr + 1) if hr >= 0 else left + r)
	# Smooth the required contour itself, never a displacement that could amplify
	# a small nape notch into an oversized wing on a neighboring row.
	for y in range(1, size.y):
		edge_left[y] = mini(edge_left[y], edge_left[y - 1] + 2)
		edge_right[y] = maxi(edge_right[y], edge_right[y - 1] - 2)
	for y in range(size.y - 2, -1, -1):
		edge_left[y] = mini(edge_left[y], edge_left[y + 1] + 2)
		edge_right[y] = maxi(edge_right[y], edge_right[y + 1] - 2)
	var canvas := Image.create(96, 80, false, Image.FORMAT_RGBA8)
	canvas.fill(Color.TRANSPARENT)
	for y in size.y:
		if last[y] < first[y]:
			continue
		# The crown is part of the hairstyle design, not the coverage repair.
		# Keep its original scaled outline, including separated curl/puff tips.
		if base_y + y < 23:
			for x in size.x:
				if left + x >= 0 and left + x < 96 and base_y + y >= 0:
					canvas.set_pixel(left + x, base_y + y, raw.get_pixel(x, y))
			continue
		var dl: int = edge_left[y]
		var dr: int = edge_right[y]
		var sample_y := y
		# Extend a cut-short nape from its own back mass, not from a one-pixel tip.
		while sample_y > 0 and last[sample_y] - first[sample_y] + 1 < (dr - dl + 1) * 0.65:
			sample_y -= 1
		var py := base_y + y
		for x in range(dl, dr + 1):
			var sx := mini(
				int(last[sample_y]),
				(
					int(first[sample_y])
					+ (x - dl) * (int(last[sample_y]) - int(first[sample_y]) + 1) / (dr - dl + 1)
				)
			)
			var c := raw.get_pixel(sx, sample_y)
			# Preserve scallops outside the skull; close a gap only where it exposes head.
			var hx := x - head_left + bounds.position.x
			var hy := py - 23 + bounds.position.y
			var on_head := (
				hx >= bounds.position.x
				and hx < bounds.end.x
				and hy >= bounds.position.y
				and hy < bounds.end.y
				and head.get_pixel(hx, hy).a > 0
			)
			if c.a == 0 and on_head:
				for distance in size.x:
					var found := false
					for candidate in [sx - distance, sx + distance]:
						if (
							candidate >= first[sample_y]
							and candidate <= last[sample_y]
							and raw.get_pixel(candidate, sample_y).a > 0
						):
							c = raw.get_pixel(candidate, sample_y)
							found = true
							break
					if found:
						break
			if x >= 0 and x < 96 and py >= 0 and py < 80:
				canvas.set_pixel(x, py, c)
	# Remove residual crop bias using the visible mass, not the transparent canvas.
	mass_x = 0
	count = 0
	for y in 80:
		for x in 96:
			if canvas.get_pixel(x, y).a > 0:
				mass_x += x
				count += 1
	var correction := roundi(47.5 - mass_x / count)
	if correction != 0:
		var centered := Image.create(96, 80, false, Image.FORMAT_RGBA8)
		centered.fill(Color.TRANSPARENT)
		centered.blit_rect(canvas, Rect2i(0, 0, 96, 80), Vector2i(correction, 0))
		canvas = centered
	return canvas
