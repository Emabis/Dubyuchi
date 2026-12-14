extends RefCounted
## The approved base, highlight and shadow colors shared by Human and Elf.
const DEFAULT_COLOR := Color("d9a066")
const LEGACY_IDS := ["legacy_slate", "porcelain", "tan_gold", "med_brown_red", "brown_warm", "deep_neutral"]
const NATURAL_IDS := [
    "porcelain", "fair_gold", "fair_cool", "light_neutral", "light_cool",
    "tan_gold", "light_med_neutral", "light_med_gold", "olive_medium", "medium_neutral",
    "olive_deep", "med_brown_red", "med_brown_neutral", "brown_red", "brown_warm",
    "deep_warm", "deep_cool", "deep_neutral", "ebony",
]
const RAMPS := {
    "porcelain": {label = "Very fair", base = Color("efd4ba"), highlight = Color("f7e3cc"), shadow = Color("d4ad96"), legacy = 1},
    "fair_gold": {label = "Fair golden", base = Color("e9c19b"), highlight = Color("f4d3b0"), shadow = Color("c69a7a"), legacy = 2},
    "fair_cool": {label = "Fair cool", base = Color("e6bdb5"), highlight = Color("f0d1c9"), shadow = Color("c59a96"), legacy = 2},
    "light_neutral": {label = "Light neutral", base = Color("d7aa83"), highlight = Color("e5be9c"), shadow = Color("b6876c"), legacy = 2},
    "light_cool": {label = "Light cool", base = Color("cca291"), highlight = Color("ddb7a8"), shadow = Color("ab8077"), legacy = 2},
    "light_med_gold": {label = "Light-medium golden", base = Color("c49873"), highlight = Color("dab189"), shadow = Color("a77a58"), legacy = 2},
    "light_med_neutral": {label = "Light-medium neutral", base = Color("c89f8a"), highlight = Color("dbb49e"), shadow = Color("a98070"), legacy = 2},
    "medium_neutral": {label = "Medium neutral", base = Color("b48870"), highlight = Color("cda188"), shadow = Color("936a55"), legacy = 3},
    "tan_gold": {label = "Golden tan", base = Color("d9a066"), highlight = Color("e5b57e"), shadow = Color("b47e51"), legacy = 2},
    "olive_medium": {label = "Warm golden olive", base = Color("b9946c"), highlight = Color("d0ab80"), shadow = Color("967451"), legacy = 2},
    "olive_deep": {label = "Deep golden olive", base = Color("93734d"), highlight = Color("af8d61"), shadow = Color("6e5238"), legacy = 3},
    "med_brown_red": {label = "Warm medium brown", base = Color("a96842"), highlight = Color("bd825e"), shadow = Color("884c36"), legacy = 3},
    "med_brown_neutral": {label = "Neutral medium brown", base = Color("936b57"), highlight = Color("ae816c"), shadow = Color("755344"), legacy = 3},
    "brown_warm": {label = "Golden brown", base = Color("70452f"), highlight = Color("8a5c40"), shadow = Color("573326"), legacy = 4},
    "brown_red": {label = "Reddish brown", base = Color("815449"), highlight = Color("9b685d"), shadow = Color("633b37"), legacy = 4},
    "deep_warm": {label = "Warm deep brown", base = Color("63422e"), highlight = Color("82583e"), shadow = Color("4a3024"), legacy = 4},
    "deep_cool": {label = "Cool deep brown", base = Color("594037"), highlight = Color("75564a"), shadow = Color("422d28"), legacy = 4},
    "deep_neutral": {label = "Neutral deep brown", base = Color("4b3126"), highlight = Color("674838"), shadow = Color("35231d"), legacy = 5},
    "ebony": {label = "Very deep brown", base = Color("3a281f"), highlight = Color("563d30"), shadow = Color("291b15"), legacy = 5},
    "legacy_slate": {label = "Legacy slate", base = Color("333333"), highlight = Color("4a4951"), shadow = Color("24242b"), legacy = 0},
}
const TONE_IDS := [
    "legacy_slate", "porcelain", "tan_gold", "med_brown_red", "brown_warm",
    "deep_neutral", "fair_gold", "fair_cool", "light_neutral", "light_cool",
    "light_med_gold", "light_med_neutral", "medium_neutral", "olive_medium", "olive_deep",
    "med_brown_neutral", "brown_red", "deep_warm", "deep_cool", "ebony",
]
const TONES: Array[Color] = [
    RAMPS.legacy_slate.base, RAMPS.porcelain.base, RAMPS.tan_gold.base, RAMPS.med_brown_red.base,
    RAMPS.brown_warm.base, RAMPS.deep_neutral.base, RAMPS.fair_gold.base, RAMPS.fair_cool.base,
    RAMPS.light_neutral.base, RAMPS.light_cool.base, RAMPS.light_med_gold.base, RAMPS.light_med_neutral.base,
    RAMPS.medium_neutral.base, RAMPS.olive_medium.base, RAMPS.olive_deep.base, RAMPS.med_brown_neutral.base,
    RAMPS.brown_red.base, RAMPS.deep_warm.base, RAMPS.deep_cool.base, RAMPS.ebony.base,
]
const FORMER_BASES := {
    "f1d9c5": "porcelain",
    "ebc4a0": "fair_gold",
    "5d3e29": "deep_warm",
    "533944": "deep_cool",
    "3f281f": "deep_neutral",
    "321f23": "ebony",
    "fff4e6": "porcelain",
}
const OUTLINE_BASES := {
    "porcelain": Color("f1d9c5"),
    "fair_gold": Color("ebc4a0"),
    "deep_warm": Color("5d3e29"),
    "deep_cool": Color("533944"),
    "deep_neutral": Color("3f281f"),
    "ebony": Color("321f23"),
}
const SOFTNESS := {
    "baby": Vector2i(16, 16),
    "toddler": Vector2i(18, 22),
    "child": Vector2i(10, 13),
}
const BABY_HEADS := "res://assets/babies/heads/"


static func normalize(value: Color) -> Color:
    # Existing saves store either an RGBA value or a legacy genetics index.
    var id: String = FORMER_BASES.get(value.to_html(false), "") if value.a8 == 255 else ""
    return RAMPS[id].base if not id.is_empty() else value


static func palette_id(value: Color) -> String:
    var index := TONES.find(normalize(value))
    return TONE_IDS[index] if index >= 0 else ""


static func ramp_for(id: String, stage: String = "") -> Dictionary:
    if not RAMPS.has(id):
        return {}
    var result: Dictionary = RAMPS[id].duplicate()
    var softness: Vector2i = SOFTNESS.get(stage, Vector2i.ZERO) if id != "legacy_slate" else Vector2i.ZERO
    result.highlight = _soften(result.highlight, result.base, softness.x)
    result.shadow = _soften(result.shadow, result.base, softness.y)
    result.outline_base = OUTLINE_BASES.get(id, result.base)
    return result


static func outline_tone(value: Color) -> Color:
    return OUTLINE_BASES.get(palette_id(value), value)


static func _soften(shade: Color, base: Color, percent: int) -> Color:
    var start := Vector3i(shade.r8, shade.g8, shade.b8)
    var finish := Vector3i(base.r8, base.g8, base.b8)
    var rgb := start * (100 - percent) + finish * percent
    # Match the preview's rounding on values halfway between two pixel colors.
    @warning_ignore("integer_division")
    var channels := rgb / 100
    for i in 3:
        var remainder := rgb[i] % 100
        if remainder > 50 or (remainder == 50 and channels[i] % 2 == 1):
            channels[i] += 1
    return Color8(channels.x, channels.y, channels.z)


static func genes_id(genes: Dictionary) -> String:
    var saved := str(genes.get("skin_palette_id", ""))
    if RAMPS.has(saved):
        return saved
    var index := int(genes.get("skin_tone_index", -1))
    return LEGACY_IDS[index] if index >= 0 and index < LEGACY_IDS.size() else ""


static func character_color(data: Resource, fallback: Color = DEFAULT_COLOR) -> Color:
    if data == null:
        return fallback
    var look: Variant = data.metadata.get("appearance", {})
    if look is Dictionary:
        var saved: Variant = look.get("skin_tone")
        if saved is String and Color.html_is_valid(saved):
            return normalize(Color(saved))
    var id := genes_id(data.genetics)
    return RAMPS[id].base if not id.is_empty() else fallback


static func name_for(value: Color) -> String:
    var id := palette_id(value)
    return str(RAMPS[id].label) if not id.is_empty() else "#" + value.to_html(false).to_upper()


static func baby_color(data: Resource, legacy_type: String) -> Color:
    var fallback: Color = RAMPS.deep_warm.base if legacy_type == "dark" else RAMPS.light_neutral.base
    return character_color(data, fallback)


static func baby_head(data: Resource, legacy_type: String) -> Texture2D:
    var dark := legacy_type == "dark"
    var id := palette_id(baby_color(data, legacy_type))
    if not id.is_empty():
        var graded := load(BABY_HEADS + "skin_palettes/" + id + ".png") as Texture2D
        if graded != null:
            return graded
    return load(BABY_HEADS + ("head_dark.png" if dark else "head_light.png")) as Texture2D
