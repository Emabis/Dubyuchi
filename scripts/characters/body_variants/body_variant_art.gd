extends RefCounted
## Hand-authored native-pixel contours on the original Torso canvas, never resized.
const BaseArt = preload("res://scripts/characters/foundation/base_art.gd")
const PROFILE_PATH = "res://resources/characters/body_variants/profiles.json"
const SIZES = ["Flat", "A", "B", "C", "D", "DD", "F+"]
const STAGES = ["teen", "adult", "middle_aged", "elder"]
const INK = Color(0.12, 0.10, 0.09, 1)
const SHADE = Color(.78, .78, .78, 1)
const TEAL = Color("47878b")
const TEAL_SHADE = Color("30666b")
const TEAL_INK = Color("263e40")
static var profiles: Dictionary = {}
static var cache: Dictionary = {}


static func load_profiles() -> Dictionary:
    if profiles.is_empty():
        profiles = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH)).stages
    return profiles


static func span(image: Image, y: int) -> Vector2i:
    var left = image.get_width()
    var right = -1
    for x in image.get_width():
        if image.get_pixel(x, y).a > .5:
            left = mini(left, x)
            right = maxi(right, x)
    return Vector2i(left, right)


static func blank_like(source: Image) -> Image:
    var image = Image.create(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
    image.fill(Color.TRANSPARENT)
    return image


static func build(stage: String, size: String) -> Dictionary:
    if stage not in STAGES or size not in SIZES:
        return {}
    var key = stage + ":" + size
    if cache.has(key):
        return cache[key]
    var art = BaseArt.build(stage)
    var source: Image = art.images.Torso
    var torso: Image = source.duplicate()
    var p: Dictionary = load_profiles()[stage]
    var variant: Dictionary = p.variants[size]
    var start = int(p.start)
    var end = int(p.end)
    var top = int(p.top)
    var depth = int(variant.depth)
    var row_bounds = []
    # Preserve all non-chest pixels and all other original body parts exactly.
    for y in range(start, end):
        var bounds = span(source, y)
        var grow = int(variant.edge_offsets[(y - start) / 2])
        var left = bounds.x - grow
        var right = bounds.y + grow
        row_bounds.append([y, left, right])
        if grow == 0:
            continue
        for x in range(left, right + 1):
            torso.set_pixel(
                x,
                y,
                (
                    INK
                    if x == left or x == right
                    else (SHADE if x == left + 1 or x == right - 1 else Color.WHITE)
                )
            )
    # A restrained lower contour belongs to the body, independent of teal coverage.
    if depth > 0:
        var y = end - 4
        var b = span(torso, y)
        var center = (b.x + b.y) / 2
        var inset = maxi(3, 6 - depth / 2)
        for x in range(b.x + inset, b.y - inset + 1):
            var curve_y = y + (1 if absi(x - center) > 2 and absi(x - center) < 7 else 0)
            torso.set_pixel(x, curve_y, SHADE)
    var bra = blank_like(source)
    var rear_bra = blank_like(source)
    var center = (span(source, top).x + span(source, top).y) / 2
    for y in range(top, end):
        var b = span(torso, y)
        for x in range(b.x, b.y + 1):
            # Shoulder straps and a simple covered neckline, no neckline displacement.
            if y < top + 5 and absi(x - center) < (6 if y < top + 3 else 4):
                continue
            var edge = x == b.x or x == b.y
            var color = (
                TEAL_INK
                if edge
                else (TEAL_SHADE if y >= end - 2 or x == b.x + 1 or x == b.y - 1 else TEAL)
            )
            if depth > 0 and y == end - 4 and absi(x - center) > 2 and absi(x - center) < 8:
                color = TEAL_SHADE
            bra.set_pixel(x, y, color)
        # Back fit uses the unchanged base ribcage; front projection is not mirrored.
        var base_span = span(source, y)
        for x in range(base_span.x, base_span.y + 1):
            if y < top + 4 and absi(x - center) < 6:
                continue
            rear_bra.set_pixel(
                x,
                y,
                (
                    TEAL_INK
                    if x == base_span.x or x == base_span.y
                    else (TEAL_SHADE if y >= end - 2 else TEAL)
                )
            )
    var shorts = blank_like(source)
    if not p.shorts.is_empty():
        for y in range(int(p.shorts[0]), int(p.shorts[1])):
            # Clip the Teen shorts to Torso/Thigh pixels only; never recolor hands.
            for x in source.get_width():
                var opaque = (
                    source.get_pixel(x, y).a > .5
                    or art.images.ThighL.get_pixel(x, y).a > .5
                    or art.images.ThighR.get_pixel(x, y).a > .5
                )
                if not opaque or absi(x - center) > 14:
                    continue
                var edge = absi(x - center) >= 13
                shorts.set_pixel(
                    x,
                    y,
                    (
                        TEAL_INK
                        if edge
                        else (
                            TEAL_SHADE
                            if y < int(p.shorts[0]) + 2 or y >= int(p.shorts[1]) - 2
                            else TEAL
                        )
                    )
                )
        # Separate short legs with a small center seam, as in the approved Teen sheet.
        for y in range(int(p.shorts[1]) - 5, int(p.shorts[1])):
            for x in [center, center + 1]:
                if shorts.get_pixel(x, y).a > .5:
                    shorts.set_pixel(x, y, TEAL_INK if y >= int(p.shorts[1]) - 2 else TEAL_SHADE)
    var fit = {
        "stage": stage,
        "size": size,
        "canvas_size": [art.width, art.height],
        "origin": [art.origin.x, art.origin.y],
        "front_rows": row_bounds,
        "anchors":
        {
            "ChestCenter": Vector2(center, (start + end) / 2) + art.origin,
            "Underbust": Vector2(center, end) + art.origin,
            "Waist": Vector2(center, int(p.waist)) + art.origin,
            "ShoulderLeft": Vector2(span(source, top).x + 2, top) + art.origin,
            "ShoulderRight": Vector2(span(source, top).y - 2, top) + art.origin
        }
    }
    var result = {
        "front": ImageTexture.create_from_image(torso),
        "back": art.textures.Torso,
        "bra_front": ImageTexture.create_from_image(bra),
        "bra_back": ImageTexture.create_from_image(rear_bra),
        "shorts": ImageTexture.create_from_image(shorts),
        "fit": fit
    }
    cache[key] = result
    return result
