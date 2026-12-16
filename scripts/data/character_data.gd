extends Resource
class_name CharacterData

@export var character_id: String = ""
@export var name: String = ""
@export var given_name: String = ""
@export var family_name: String = ""
const AgeStages = preload("res://scripts/aging/life_stages.gd")
signal stage_will_change(previous: String, current: String)
var _locked := false
var _birth: Dictionary = {}
var _years := 0
var _stage := "newborn"
@export var birthday: Dictionary:
    get: return _birth.duplicate(true) if _locked else _birth
    set(value):
        if not _locked:
            _birth = value.duplicate(true)
@export var age: int:
    get: return _years
    set(value):
        if not _locked:
            _years = maxi(0,value)
@export var life_stage: String:
    get: return _stage
    set(value):
        if not _locked:
            _stage = value
@export var sex: String = ""
@export var gender: String = ""
@export_range(1, 200, 1) var iq: int = 100
@export var nation_id: String = ""
@export var city_id: String = ""
@export var household_id: String = ""
@export var parent_ids: Array[String] = []
@export var sibling_ids: Array[String] = []
@export var genetics: Dictionary = {}
@export var metadata: Dictionary = {}
@export var is_player: bool = false

# Physical trait stored in the existing metadata dictionary: old schema-1
# records remain byte-shape compatible and need no parallel data class.
var ear_type: String:
    get:
        return str(metadata.get("ear_type", "HUMAN"))
    set(value):
        if value in ["HUMAN", "ELF"]:
            metadata["ear_type"] = value


static func life_stage_for_age(value: int) -> String:
    return AgeStages.stage(value)


func bind_world_date(birth: Dictionary, completed_years: int) -> void:
    # Only the registry can initialize a birth. Refreshes never replace it.
    if not _locked:
        _birth = birth.duplicate(true)
        _locked = true
    elif _birth != birth:
        return
    _years = maxi(0,completed_years)
    _stage = life_stage_for_age(_years)


static func from_dict(data: Dictionary) -> CharacterData:
    var character := CharacterData.new()
    character.character_id = str(data.get("character_id", "")).strip_edges()
    character.name = str(data.get("name", "")).strip_edges()
    character.given_name = str(data.get("given_name", "")).strip_edges()
    character.family_name = str(data.get("family_name", "")).strip_edges()
    character.birthday = _dictionary_copy(data.get("birthday", {}))
    character.age = maxi(int(data.get("age", 0)), 0)
    character.life_stage = (
        str(data.get("life_stage", life_stage_for_age(character.age))).strip_edges()
    )
    character.sex = str(data.get("sex", "")).strip_edges()
    character.gender = str(data.get("gender", character.sex)).strip_edges()
    character.iq = clampi(int(data.get("iq", 100)), 70, 145)
    character.nation_id = str(data.get("nation_id", "")).strip_edges()
    character.city_id = str(data.get("city_id", "")).strip_edges()
    character.household_id = str(data.get("household_id", "")).strip_edges()
    character.parent_ids = _to_string_array(data.get("parent_ids", []))
    character.sibling_ids = _to_string_array(data.get("sibling_ids", []))
    character.genetics = _dictionary_copy(data.get("genetics", {}))
    character.metadata = _dictionary_copy(data.get("metadata", {}))
    character.is_player = bool(data.get("is_player", false))
    return character


func set_age(new_age: int) -> void:
    # Generation and isolated appearance mannequins only.
    if _locked:
        return
    age = maxi(new_age, 0)
    life_stage = life_stage_for_age(age)


func get_learning_efficiency() -> float:
    # Learning systems can use this later. It is deliberately not a GPA value.
    return clampf(1.0 + float(iq - 100) * 0.008, 0.75, 1.35)


func validate() -> PackedStringArray:
    var errors := PackedStringArray()
    if character_id.is_empty():
        errors.append("character_id is required")
    if name.is_empty():
        errors.append("name is required")
    if nation_id.is_empty():
        errors.append("nation_id is required")
    if city_id.is_empty():
        errors.append("city_id is required")
    if iq < 70 or iq > 145:
        errors.append("iq must be within 70..145")
    if age < 0:
        errors.append("age cannot be negative")
    if ear_type not in ["HUMAN", "ELF"]:
        errors.append("unsupported ear_type")
    if life_stage != life_stage_for_age(age):
        errors.append("life_stage does not match age")
    return errors


func to_dict() -> Dictionary:
    return {
        "character_id": character_id,
        "name": name,
        "given_name": given_name,
        "family_name": family_name,
        "birthday": birthday.duplicate(true),
        "age": age,
        "life_stage": life_stage,
        "sex": sex,
        "gender": gender,
        "iq": iq,
        "nation_id": nation_id,
        "city_id": city_id,
        "household_id": household_id,
        "parent_ids": parent_ids.duplicate(),
        "sibling_ids": sibling_ids.duplicate(),
        "genetics": genetics.duplicate(true),
        "metadata": metadata.duplicate(true),
        "is_player": is_player,
    }


static func _to_string_array(value: Variant) -> Array[String]:
    var result: Array[String] = []
    if value is Array:
        for item in value:
            result.append(str(item))
    return result


static func _dictionary_copy(value: Variant) -> Dictionary:
    if value is Dictionary:
        return value.duplicate(true)
    return {}
