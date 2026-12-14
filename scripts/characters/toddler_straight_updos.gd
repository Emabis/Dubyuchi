extends RefCounted
## Approved native layers with hair and fastenings kept separate.
const ClassicStraight = preload("res://scripts/characters/toddler_classic_straight.gd")
const RegularWavy = preload("res://scripts/characters/toddler_regular_wavy.gd")
const Wavy = preload("res://scripts/characters/toddler_wavy_updos.gd")
const HatCatalog = preload("res://scripts/characters/approved_hats/hat_catalog.gd")
const ROOT := "res://assets/hair/approved_toddler_straight_updos"
const CURLY_ROOT := "res://assets/hair/approved_toddler_curly_updos"
const COILY_ROOT := "res://assets/hair/approved_toddler_coily_updos"
const RIBBON_DEFAULT := "acc02"
const OPTIONS := ["acc06", "acc07", "acc02"]
const NAMES := ["Teal elastic tie", "Lavender scrunchie", "Navy ribbon"]
const SAVE_KEY := "toddler_updo_fastenings"
const AFRO_MATCHED_COLORS := {
    "Blond": "Blonde", "Strawberry Blond": "Strawberry Blonde", "Black": "Black", "Ginger": "Ginger",
}
const CURLY_BROWN_RAMPS := {
    "Dark Brown": [Color("#000000"), Color("#170d09"), Color("#2b1811"), Color("#3a2118")],
    "Light Brown": [Color("#000000"), Color("#372417"), Color("#67432b"), Color("#8a5a3a")],
}
const AFRO_TONE_PARAMETERS := [&"hair_afro_outline", &"hair_afro_shadow", &"hair_afro_body", &"hair_afro_light"]
static var _textures: Dictionary = {}

static func updo_index(actor: Node, race: String) -> int:
    if actor.hair_gender != "Girl":
        return -1
    if race == "Elf":
        return actor.elf_hair_style_index - actor.ELF_UPDO_HAIR_START_INDEX
    return actor.human_hair_style_index - actor.HUMAN_UPDO_HAIR_START_INDEX

static func number(actor: Node, race: String) -> int:
    var index := updo_index(actor, race)
    return index + 1 if index >= 0 and index < 10 else 0

static func key(race: String, n: int) -> String:
    return "%s_%02d" % [race, n]

static func curly_number(actor: Node, race: String) -> int:
    var index := updo_index(actor, race)
    return index - 19 if index >= 20 and index < 30 else 0

static func curly_key(race: String, n: int) -> String:
    return "%s_curly_%02d" % [race, n]

static func coily_number(actor: Node, race: String) -> int:
    var index := updo_index(actor, race)
    return index - 29 if index >= 30 and index < 40 else 0

static func coily_key(race: String, n: int) -> String:
    return "%s_coily_%02d" % [race, n]

static func active_number(actor: Node, race: String) -> int:
    var coily := coily_number(actor, race)
    if coily > 0:
        return coily
    var curly := curly_number(actor, race)
    if curly > 0:
        return curly
    var n := Wavy.number(actor, race)
    return n if n > 0 else number(actor, race)

static func active_key(actor: Node, race: String) -> String:
    var coily := coily_number(actor, race)
    if coily > 0:
        return coily_key(race, coily)
    var curly := curly_number(actor, race)
    if curly > 0:
        return curly_key(race, curly)
    var n := Wavy.number(actor, race)
    return Wavy.key(race, n) if n > 0 else key(race, number(actor, race))

static func active_choice(actor: Node, race: String) -> String:
    var uses_ribbon_default := curly_number(actor, race) > 0 or coily_number(actor, race) > 0
    var fallback := RIBBON_DEFAULT if uses_ribbon_default else "acc06"
    var choice := str(actor.toddler_updo_fastenings.get(active_key(actor, race), fallback))
    return choice if choice in OPTIONS else fallback

static func valid_choices(value: Variant) -> bool:
    if not value is Dictionary:
        return false
    for id in value:
        if not id is String or value[id] not in OPTIONS:
            return false
        var found := false
        for race in ["Human", "Elf"]:
            for n in range(1, 11):
                if id in [key(race, n), Wavy.key(race, n), curly_key(race, n), coily_key(race, n)]:
                    found = true
        if not found:
            return false
    return true

static func sprites(actor: Node, race: String) -> Array:
    if race == "Elf":
        return [actor.elf_hair_front, actor.elf_hair_rear, actor.elf_hair_back_view]
    return [actor.human_hair_front, actor.human_hair_back, actor.human_hair_back_view]

static func reset_palette(actor: Node, race: String) -> void:
    for sprite in sprites(actor, race):
        sprite.set_instance_shader_parameter(&"hair_precolored", false)
        sprite.set_instance_shader_parameter(&"hair_texture_padding", 0.0)
        sprite.set_instance_shader_parameter(&"hair_use_afro_ramp", false)

static func regular_afro_source(path: String) -> bool:
    return "/coily/" in path and "/updo/" not in path

static func afro_ramp(color: String) -> PackedColorArray:
    var matching_name: String = AFRO_MATCHED_COLORS.get(color, "")
    return PackedColorArray() if matching_name.is_empty() else HatCatalog.age_hair_ramp(matching_name)

static func apply_regular_hair_colors(actor: Node, race: String) -> void:
    var layers := sprites(actor, race)
    var front: Texture2D = layers[0].texture
    if front == null:
        return
    var path := front.resource_path
    var curly := "/curly/" in path and "/updo/" not in path
    if not curly and not regular_afro_source(path):
        return
    var color: String = actor.hair_color_name
    var ramp := PackedColorArray(CURLY_BROWN_RAMPS[color]) if curly and CURLY_BROWN_RAMPS.has(color) else afro_ramp(color)
    for sprite: Sprite2D in layers:
        sprite.set_instance_shader_parameter(&"hair_use_afro_ramp", not ramp.is_empty())
        for tone in ramp.size():
            sprite.set_instance_shader_parameter(AFRO_TONE_PARAMETERS[tone], ramp[tone])

static func texture(path: String) -> Texture2D:
    if not _textures.has(path):
        _textures[path] = load(path) as Texture2D
    return _textures[path]

static func apply(actor: Node, race: String) -> void:
    apply_regular_hair_colors(actor, race)
    if ClassicStraight.apply(actor, race):
        return
    if RegularWavy.apply(actor, race):
        return
    var curly := curly_number(actor, race)
    var coily := coily_number(actor, race)
    if curly > 0 or coily > 0:
        var color_folder: String = actor.hair_color_name.replace(" ", "-")
        var family := CURLY_ROOT if curly > 0 else COILY_ROOT
        var folder := "%s/%s/%02d/%s/%s" % [family, race, maxi(curly, coily), color_folder, active_choice(actor, race)]
        # Some Curly styles extend one pixel beyond the original tile.
        Wavy.apply_layers(actor, race, folder, 1.0 if curly > 0 else 0.0)
        return
    if Wavy.number(actor, race) > 0:
        Wavy.apply(actor, race)
        return
    var n := number(actor, race)
    if n == 0:
        return
    var folder := "%s/%s/%02d" % [ROOT, race, n]
    var layers := sprites(actor, race)
    var color: String = actor.hair_color_name.replace(" ", "-")
    var titles := ["front", "rear", "back"]
    for i in 3:
        layers[i].texture = texture("%s/%s/%s.png" % [folder, color, titles[i]])
        layers[i].self_modulate = Color.WHITE
        layers[i].set_instance_shader_parameter(&"hair_precolored", true)
    var choice: String = str(actor.toddler_updo_fastenings.get(key(race, n), "acc06"))
    if choice not in OPTIONS:
        choice = "acc06"
    var front: Sprite2D = actor.elf_hair_tie_front if race == "Elf" else actor.human_hair_tie_front
    var back: Sprite2D = actor.elf_hair_tie_back_view if race == "Elf" else actor.human_hair_tie_back_view
    front.texture = texture("%s/fastenings/%s/front.png" % [folder, choice])
    back.texture = texture("%s/fastenings/%s/back.png" % [folder, choice])

static func equip(actor: Node, choice: String) -> bool:
    var n := active_number(actor, actor.species)
    if n == 0 or choice not in OPTIONS:
        return false
    actor.toddler_updo_fastenings[active_key(actor, actor.species)] = choice
    apply(actor, actor.species)
    var data := character_data(actor)
    if data != null:
        data.metadata[SAVE_KEY] = actor.toddler_updo_fastenings.duplicate(true)
        data.emit_changed()
    return true

static func character_data(actor: Node) -> Resource:
    if actor.name != "Player" and not actor.sync_age_with_time_manager:
        return null
    var global := actor.get_node_or_null("/root/GlobalData")
    return global.get_current_character() if global != null else null

static func attach_controls(actor: Node) -> void:
    var data := character_data(actor)
    if data != null and valid_choices(data.metadata.get(SAVE_KEY, {})):
        actor.toddler_updo_fastenings = data.metadata.get(SAVE_KEY, {}).duplicate(true)
        apply(actor, "Human")
        apply(actor, "Elf")
    var controls: Node = load("res://scripts/characters/toddler_updos/controls.gd").new()
    controls.name = "ToddlerHairTies"
    controls.actor = actor
    actor.add_child(controls)
