extends RefCounted
## Local copies only. Do not add test IDs to the player's registry.
const Data = preload("res://scripts/data/character_data.gd")
const SkinTones = preload("res://scripts/appearance/skin_palettes.gd")
var people := {}

func make(id: String, age: int, gender: String, source: Resource = null) -> CharacterData:
    var record := Data.from_dict(source.to_dict()) if source else Data.new()
    record.character_id = "foundation_" + id
    record.name = id.capitalize()
    record.is_player = false
    record.set_age(age)
    if not gender.is_empty():
        record.gender = gender
    if record.nation_id.is_empty():
        record.nation_id = "preview"
    if record.city_id.is_empty():
        record.city_id = "preview"
    people[id] = record
    return record

func initialize(room: Node) -> void:
    var registry := room.get_node_or_null("/root/CharacterRegistry")
    var src: Resource = registry.get_current_player() if registry else null
    var infant := make("baby", 1, "", src)
    room.actor.bind_character(infant)
    room.carry.options.babyTone = room.actor.skin_id
    for f in room.carry.manifest.fits:
        var id: String = f.id
        var stage := id.left(-2)
        var age: int = {"teen":16,"adult":28,"middle_aged":50,"elder":68}[stage]
        var person := make(id, age, "Girl" if id.ends_with("_f") else "Boy")
        person.metadata["body_fit"] = id
        person.metadata["carry_template"] = {"adultTone":room.carry.options.adultTone, "adultHair":room.carry.options.adultHair, "adultColor":room.carry.options.adultColor}
    select(room)

func select(room: Node) -> void:
    var option: Dictionary = room.carry.options
    room.carry.character_data = people[option.fit]
    option.merge(room.carry.character_data.metadata.carry_template, true)
    sync(room)

func sync(room: Node) -> void:
    var option: Dictionary = room.carry.options
    var person: CharacterData = room.carry.character_data
    for key in ["adultTone","adultHair","adultColor"]:
        person.metadata.carry_template[key] = option[key]
    person.metadata["appearance"] = {"skin_tone": SkinTones.RAMPS[option.adultTone].base.to_html()}
    var baby: CharacterData = room.actor.character_data
    var preview := {}
    for key in ["babyTone","babyHair","babyColor","outfit"]:
        preview[key] = option[key]
    baby.metadata["baby_template"] = preview
    if not baby.metadata.get("appearance") is Dictionary:
        baby.metadata.appearance = {}
    baby.metadata.appearance.skin_tone = SkinTones.RAMPS[option.babyTone].base.to_html()
