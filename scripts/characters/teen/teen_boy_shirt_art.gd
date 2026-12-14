extends RefCounted
## Exact approved images, partitioned onto the existing body joints.
const Base = preload("res://scripts/characters/foundation/base_art.gd")
const IDS = [
    "teen_boy_tee_01",
    "teen_boy_tee_02",
    "teen_boy_tee_03",
    "teen_boy_tee_04",
    "teen_boy_tee_05",
    "teen_boy_tee_06"
]
const PARTS = ["Neck", "Torso", "UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR"]
const ROOT = "res://assets/characters/teen/boy_shirts/"
const DENSITY = 6
static var cache: Dictionary = {}


static func build(id: String, back: bool = false) -> Dictionary:
    if id not in IDS:
        return {}
    var key = id + ("_back" if back else "_front")
    if cache.has(key):
        return cache[key]
    var resource: Texture2D = load(
        ROOT + "tee_%02d_%s.png" % [IDS.find(id) + 1, "back" if back else "front"]
    )
    var full: Image = resource.get_image()
    full.convert(Image.FORMAT_RGBA8)
    # Godot may fill RGB under transparent pixels during import; normalize only
    # those invisible pixels so the stored template remains byte-comparable.
    for y in full.get_height():
        for x in full.get_width():
            if full.get_pixel(x, y).a == 0:
                full.set_pixel(x, y, Color(0, 0, 0, 0))
    var base = Base.build("teen")
    var images = {}
    var textures = {}
    for part in PARTS:
        var im = Image.create(336, 636, false, Image.FORMAT_RGBA8)
        for y in range(46 * DENSITY, 82 * DENSITY):
            for x in 336:
                if base.images[part].get_pixel(x / DENSITY, y / DENSITY).a > 0:
                    im.set_pixel(x, y, full.get_pixel(x, y))
        images[part] = im
        textures[part] = ImageTexture.create_from_image(im)
    var result = {
        "images": images, "textures": textures, "full": full, "texture_scale": Vector2.ONE / DENSITY
    }
    cache[key] = result
    return result
