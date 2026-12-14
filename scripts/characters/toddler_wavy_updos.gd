extends RefCounted
## Approved 43×64 native layers. Rear hair renders behind the original head and ears.
const ROOT := "res://assets/hair/approved_toddler_wavy_updos"
const OPTIONS := ["acc06", "acc07", "acc02"]
static var _textures: Dictionary = {}

static func number(actor: Node, race: String) -> int:
    if actor.hair_gender != "Girl":
        return 0
    var index: int = actor.elf_hair_style_index - actor.ELF_UPDO_HAIR_START_INDEX if race == "Elf" else actor.human_hair_style_index - actor.HUMAN_UPDO_HAIR_START_INDEX
    return index - 9 if index >= 10 and index < 20 else 0

static func key(race: String, n: int) -> String:
    return "%s_wavy_%02d" % [race, n]

static func texture(path: String) -> Texture2D:
    if not _textures.has(path):
        _textures[path] = load(path) as Texture2D
    return _textures[path]

static func apply(actor: Node, race: String) -> void:
    var n := number(actor, race)
    if n == 0:
        return
    var choice: String = str(actor.toddler_updo_fastenings.get(key(race, n), "acc06"))
    if choice not in OPTIONS:
        choice = "acc06"
    var folder := "%s/%s/%02d/%s/%s" % [ROOT, race, n, actor.hair_color_name.replace(" ", "-"), choice]
    apply_layers(actor, race, folder)

static func apply_layers(actor: Node, race: String, folder: String, padding: float = 0.0) -> void:
    var layers: Array = [actor.elf_hair_front, actor.elf_hair_rear, actor.elf_hair_back_view] if race == "Elf" else [actor.human_hair_front, actor.human_hair_back, actor.human_hair_back_view]
    for i in 3:
        layers[i].texture = texture("%s/%s.png" % [folder, ["front", "rear", "back"][i]])
        layers[i].self_modulate = Color.WHITE
        layers[i].set_instance_shader_parameter(&"hair_precolored", true)
        layers[i].set_instance_shader_parameter(&"hair_texture_padding", padding)
    var front: Sprite2D = actor.elf_hair_tie_front if race == "Elf" else actor.human_hair_tie_front
    var back: Sprite2D = actor.elf_hair_tie_back_view if race == "Elf" else actor.human_hair_tie_back_view
    front.texture = texture(folder + "/tie_front.png")
    back.texture = texture(folder + "/tie_back.png")
