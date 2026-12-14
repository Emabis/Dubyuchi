extends "res://scripts/interactables/toddler_bed_v3.gd"
## Appearance-only extension of the approved fitted bed.
const COLORS = {
    "pink": "d996b2",
    "purple": "ac97d0",
    "yellow": "e1c571",
    "mint": "82bba6",
    "blue": "87b6d2",
    "red": "d27b80"
}
const LOOKS = [
    {
        "id": "plain_pink",
        "name": "Soft Pink",
        "category": "Plain colors",
        "color": "pink",
        "pattern": "plain"
    },
    {
        "id": "plain_purple",
        "name": "Lavender",
        "category": "Plain colors",
        "color": "purple",
        "pattern": "plain"
    },
    {
        "id": "plain_yellow",
        "name": "Butter Yellow",
        "category": "Plain colors",
        "color": "yellow",
        "pattern": "plain"
    },
    {
        "id": "plain_mint",
        "name": "Soft Mint",
        "category": "Plain colors",
        "color": "mint",
        "pattern": "plain"
    },
    {
        "id": "plain_blue",
        "name": "Sky Blue",
        "category": "Plain colors",
        "color": "blue",
        "pattern": "plain"
    },
    {
        "id": "plain_red",
        "name": "Soft Red",
        "category": "Plain colors",
        "color": "red",
        "pattern": "plain"
    },
    {
        "id": "hearts",
        "name": "Rose Hearts",
        "category": "Girly designs",
        "color": "pink",
        "pattern": "hearts"
    },
    {
        "id": "daisies",
        "name": "Daisy Garden",
        "category": "Girly designs",
        "color": "yellow",
        "pattern": "daisies"
    },
    {
        "id": "bows",
        "name": "Lilac Bows",
        "category": "Girly designs",
        "color": "purple",
        "pattern": "bows"
    },
    {
        "id": "butterflies",
        "name": "Butterfly Meadow",
        "category": "Girly designs",
        "color": "mint",
        "pattern": "butterflies"
    },
    {
        "id": "pastel_stars",
        "name": "Pastel Stars",
        "category": "Girly designs",
        "color": "purple",
        "pattern": "pastel_stars"
    },
    {
        "id": "dots",
        "name": "Pearl Dots",
        "category": "Girly designs",
        "color": "pink",
        "pattern": "dots"
    },
    {
        "id": "stripes",
        "name": "Sky Stripes",
        "category": "Tomboy designs",
        "color": "blue",
        "pattern": "stripes"
    },
    {
        "id": "checks",
        "name": "Mint Checks",
        "category": "Tomboy designs",
        "color": "mint",
        "pattern": "checks"
    },
    {
        "id": "balls",
        "name": "Play Ball",
        "category": "Tomboy designs",
        "color": "red",
        "pattern": "balls"
    },
    {
        "id": "rockets",
        "name": "Little Rockets",
        "category": "Tomboy designs",
        "color": "blue",
        "pattern": "rockets"
    },
    {
        "id": "stars",
        "name": "Adventure Stars",
        "category": "Tomboy designs",
        "color": "blue",
        "pattern": "stars"
    },
    {
        "id": "triangles",
        "name": "Triangle Confetti",
        "category": "Tomboy designs",
        "color": "yellow",
        "pattern": "triangles"
    }
]
@export_enum(
    "plain_pink",
    "plain_purple",
    "plain_yellow",
    "plain_mint",
    "plain_blue",
    "plain_red",
    "hearts",
    "daisies",
    "bows",
    "butterflies",
    "pastel_stars",
    "dots",
    "stripes",
    "checks",
    "balls",
    "rockets",
    "stars",
    "triangles"
)
var blanket_look_id: String = "plain_mint"
const EXTRA_MOTIFS = {
    "heart": preload("res://assets/furniture/toddler_bed_collection/heart.png"),
    "bow": preload("res://assets/furniture/toddler_bed_collection/bow.png"),
    "butterfly": preload("res://assets/furniture/toddler_bed_collection/butterfly.png"),
    "ball": preload("res://assets/furniture/toddler_bed_collection/ball.png")
}
var blanket_color_id = "mint"
var blanket_pattern_id = "plain"


func _ready() -> void:
    _select_data(blanket_look_id)
    super._ready()


func _select_data(id: String):
    for look in LOOKS:
        if look.id == id:
            blanket_look_id = id
            blanket_color_id = look.color
            blanket_pattern_id = look.pattern
            return true
    return false


func select_blanket_look(id: String) -> bool:
    if not _select_data(id):
        return false
    _refresh_blanket_texture()
    bed_variant_changed.emit(self, frame_variant, pillow_variant, get_look_name())
    return true


func set_blanket_appearance(color: String, pattern: String) -> bool:
    var patterns = ["plain"]
    for look in LOOKS:
        if look.pattern not in patterns:
            patterns.append(look.pattern)
    if not COLORS.has(color) or pattern not in patterns:
        return false
    blanket_color_id = color
    blanket_pattern_id = pattern
    blanket_look_id = "custom"
    for look in LOOKS:
        if look.color == color and look.pattern == pattern:
            blanket_look_id = look.id
            break
    _refresh_blanket_texture()
    bed_variant_changed.emit(self, frame_variant, pillow_variant, get_look_name())
    return true


func get_look_name() -> String:
    for look in LOOKS:
        if look.id == blanket_look_id:
            return look.name
    return blanket_color_id.capitalize() + " " + blanket_pattern_id.capitalize()


func cycle_blanket_variant(direction: int = 1) -> void:
    var index = 0
    for i in range(LOOKS.size()):
        if LOOKS[i].id == blanket_look_id:
            index = i
            break
    select_blanket_look(LOOKS[posmod(index + direction, LOOKS.size())].id)


func get_variant_configuration() -> Dictionary:
    var result = super.get_variant_configuration()
    result.blanket_variant = get_look_name()
    return result


func get_persistent_state() -> Dictionary:
    var result = super.get_persistent_state()
    result.blanket_variant = blanket_variant
    result.blanket_look_id = blanket_look_id
    result.blanket_color_id = blanket_color_id
    result.blanket_pattern_id = blanket_pattern_id
    return result


func apply_persistent_state(state: Dictionary) -> void:
    super.apply_persistent_state(state)
    if state.has("blanket_color_id"):
        set_blanket_appearance(
            String(state.blanket_color_id), String(state.get("blanket_pattern_id", "plain"))
        )
    else:
        select_blanket_look(String(state.get("blanket_look_id", "plain_mint")))


func _blanket_texture(index: int) -> Texture2D:
    var key = "collection/%s/%s/%s" % [index, blanket_color_id, blanket_pattern_id]
    if _variant_textures.has(key):
        return _variant_textures[key]
    var image = NEW_BLANKETS[index].get_image().duplicate()
    image.resize(48, 95, Image.INTERPOLATE_NEAREST)
    var palette = [
        Color("2e5753"), Color("40817c"), Color("619f98"), Color("77b2a6"), Color("b7cbae")
    ]
    var shades = [0.52, 0.79, 1.0, 1.16, 1.0]
    var base = Color(COLORS[blanket_color_id])
    var motifs = []
    var pattern = blanket_pattern_id
    var places = [Vector2i(15, 44), Vector2i(29, 53), Vector2i(15, 62)]
    var kind = (
        {
            "hearts": "heart",
            "daisies": "daisy",
            "bows": "bow",
            "butterflies": "butterfly",
            "balls": "ball",
            "rockets": "rocket"
        }
        . get(pattern, "")
    )
    if kind != "":
        for pos in places:
            motifs.append([kind, pos])
    if pattern in ["pastel_stars", "stars", "rockets"]:
        for pos in [Vector2i(29, 44), Vector2i(12, 54), Vector2i(29, 63)]:
            motifs.append(["star", pos])
        if pattern != "rockets":
            for pos in places:
                motifs.append(["star", pos])
    var motif_images = {}
    for name in MOTIFS:
        motif_images[name] = MOTIFS[name].get_image()
    for name in EXTRA_MOTIFS:
        motif_images[name] = EXTRA_MOTIFS[name].get_image()
    for y in range(95):
        for x in range(48):
            var c = image.get_pixel(x, y)
            if c.a < 0.5:
                continue
            var shade = palette.find(c)
            if shade < 0:
                continue
            var replacement = (
                (base.lightened(0.50) if shade == 4 else (base * shades[shade])).clamp()
            )
            if shade < 4:
                var fabric = Vector2i(x, y)
                if index > 0 and y < 52:
                    fabric.y += roundi(float(index) * float(x - 7) / 34.0)
                var ink = Color.TRANSPARENT
                if pattern == "stripes" and posmod(fabric.y, 7) < 2:
                    ink = Color("e7f1e2")
                if pattern == "checks":
                    var a = posmod(fabric.x, 8) < 3
                    var b = posmod(fabric.y, 8) < 3
                    if a or b:
                        ink = Color("508c90") if a and b else Color("bed8c7")
                if pattern == "dots":
                    var dx = posmod(fabric.x, 9) - 4
                    var dy = posmod(fabric.y, 9) - 4
                    if dx * dx + dy * dy <= 2:
                        ink = Color("f8ead3")
                if pattern == "triangles":
                    var dx = posmod(fabric.x, 12) - 5
                    var dy = posmod(fabric.y, 10) - 3
                    if dy >= 0 and dy < 3 and abs(dx) <= dy:
                        ink = (
                            Color("78aeb8")
                            if posmod(fabric.x / 12 + fabric.y / 10, 2) == 0
                            else Color("d18c91")
                        )
                for item in motifs:
                    var stamp: Image = motif_images[item[0]]
                    var uv = fabric - item[1] + stamp.get_size() / 2
                    if (
                        uv.x >= 0
                        and uv.y >= 0
                        and uv.x < stamp.get_width()
                        and uv.y < stamp.get_height()
                    ):
                        var pixel = stamp.get_pixelv(uv)
                        if pixel.a > 0.5:
                            ink = pixel
                            if pattern == "pastel_stars":
                                ink = [Color("f4d793"), Color("e7bacd"), Color("c5e4dc")][posmod(
                                    item[1].x + item[1].y, 3
                                )]
                if ink.a > 0.5:
                    replacement = (ink * minf(1.0, shades[shade])).clamp()
            replacement.a = 1.0
            image.set_pixel(x, y, replacement)
    image.resize(192, 380, Image.INTERPOLATE_NEAREST)
    var result = ImageTexture.create_from_image(image)
    result.resource_path = "collection://" + key
    _variant_textures[key] = result
    return result
