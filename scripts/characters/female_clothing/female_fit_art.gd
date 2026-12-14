extends RefCounted
## Partitions exact approved PNG pixels among the existing character joints.
## No reference images, resampling, generated fit, or duplicate boundary pixels.
const Catalog = preload("res://scripts/characters/female_clothing/female_catalog.gd")
const Base = preload("res://scripts/characters/foundation/base_art.gd")
const Bodies = preload("res://scripts/characters/body_variants/body_variant_art.gd")
const PAD = 8
const PARTS = ["Neck", "Torso", "UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR", "ThighL", "ThighR", "CalfL", "CalfR", "FootL", "FootR", "Hood"]
static var cache: Dictionary = {}


static func row_span(image: Image, y: int) -> Vector2i:
    var first = image.get_width()
    var last = -1
    if y >= 0 and y < image.get_height():
        for x in image.get_width():
            if image.get_pixel(x, y).a > 0.5:
                first = mini(first, x)
                last = maxi(last, x)
    return Vector2i(first, last)


static func build(id: String, stage: String, size: String, back: bool, hood_up: bool) -> Dictionary:
    var item = Catalog.get_item(id)
    if item.is_empty() or stage not in Catalog.STAGES or size not in Bodies.SIZES:
        return {}
    var view = "back" if back else "front"
    if item.hooded:
        view += "_hood_up" if hood_up else "_hood_down"
    var key = "|".join([id, stage, size, view])
    if cache.has(key):
        return cache[key]
    var record: Dictionary = item.fits.get(stage, {}).get(size, {}).get(view, {})
    if record.is_empty():
        return {}
    var texture: Texture2D = load(record.path)
    if texture == null:
        push_error("Missing approved clothing sprite: " + str(record.path))
        return {}
    var source = texture.get_image()
    source.convert(Image.FORMAT_RGBA8)
    var base = Base.build(stage)
    var origin = Vector2(record.origin[0], record.origin[1])
    if source.get_size() != Vector2i(record.width, record.height) or origin != base.origin - Vector2(PAD, PAD):
        push_error("Approved clothing canvas mismatch: " + key)
        return {}
    var images: Dictionary = {}
    var textures: Dictionary = {}
    for part in PARTS:
        images[part] = Image.create(record.width, record.height, false, Image.FORMAT_RGBA8)
    var profile: Dictionary = Bodies.load_profiles()[stage]
    var torso: Image = Bodies.build(stage, size)["back" if back else "front"].get_image()
    var top = int(profile.top)
    var head_bottom = base.images.Head.get_used_rect().end.y
    var neck_half_width = ceili(base.images.Neck.get_used_rect().size.x / 2.0) + 3
    var center = roundi((float(base.profile.center) - float(base.profile.left)) / 4.0)
    var hip = roundi((float(base.profile.hip) - float(base.profile.top)) / 4.0)
    var knee = roundi((float(base.profile.knee) - float(base.profile.top)) / 4.0)
    var elbow = roundi((float(base.profile.elbow) - float(base.profile.top)) / 4.0)
    # Shoes use the original foot masks, whose split can differ from torso center.
    var foot_split = base.images.FootR.get_used_rect().position.x
    var foot_rows = {
        "L": base.images.FootL.get_used_rect().position.y,
        "R": base.images.FootR.get_used_rect().position.y
    }
    var calf_rows = {
        "L": base.images.CalfL.get_used_rect().position.y,
        "R": base.images.CalfR.get_used_rect().position.y
    }
    var arm_rows: Dictionary = {}
    for part in ["UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR"]:
        arm_rows[part] = []
        for y in base.height:
            arm_rows[part].append(row_span(base.images[part], y))
    var torso_rows: Array = []
    for y in base.height:
        # Exclude the detached hand marks present in some original Torso masks.
        var span = Vector2i(base.width, -1)
        for x in range(maxi(0, center - 16), mini(base.width, center + 17)):
            if torso.get_pixel(x, y).a > 0.5:
                span.x = mini(span.x, x)
                span.y = maxi(span.y, x)
        torso_rows.append(span)
    for py in source.get_height():
        for px in source.get_width():
            var color = source.get_pixel(px, py)
            if color.a == 0:
                continue
            var x = px - PAD
            var y = py - PAD
            var owner = "Torso"
            if item.kind == "footwear":
                var shoe_side = "L" if x < foot_split else "R"
                if y >= foot_rows[shoe_side]:
                    owner = "Foot" + shoe_side
                elif y >= calf_rows[shoe_side]:
                    owner = "Calf" + shoe_side
                else:
                    owner = "Thigh" + shoe_side
            elif item.hooded and hood_up and y < head_bottom:
                owner = "Hood"
            elif item.hooded and not hood_up and y < top + 9 and absi(x - center) <= neck_half_width:
                owner = "Neck"
            elif y < top + 2:
                owner = "Neck"
            elif item.kind in ["pants", "shorts", "onepiece"] and y >= hip:
                owner = ("Thigh" if y < knee else "Calf") + ("L" if x < center else "R")
            elif item.kind == "dress" and y >= int(profile.waist):
                # Keep the bodice and skirt on one supporting body part. A flared
                # skirt edge must not get assigned to a nearby forearm or leg.
                owner = "Torso"
            elif item.sleeve != "none" and y >= 0 and y < base.height:
                var side = "L" if x < center else "R"
                var arm_part = ("UpperArm" if y < elbow else "LowerArm") + side
                var arm: Vector2i = arm_rows[arm_part][y]
                var trunk: Vector2i = torso_rows[y]
                if arm.y >= arm.x and trunk.y >= trunk.x:
                    var edge = roundi((arm.y + trunk.x) / 2.0) if side == "L" else roundi((arm.x + trunk.y) / 2.0)
                    if (side == "L" and x <= edge) or (side == "R" and x >= edge):
                        owner = arm_part
                elif arm.y >= arm.x:
                    owner = arm_part
            images[owner].set_pixel(px, py, color)
    for part in PARTS:
        textures[part] = ImageTexture.create_from_image(images[part])
    var result = {"images": images, "textures": textures, "source": source,
        "source_path": record.path, "texture_scale": Vector2.ONE,
        "offset": origin - base.origin, "canvas": source.get_size(),
        "origin": origin, "view": view}
    if cache.size() >= 16:
        cache.erase(cache.keys()[0])
    cache[key] = result
    return result
