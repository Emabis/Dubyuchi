extends Resource
class_name NationData

const CityDataScript = preload("res://scripts/data/city_data.gd")

@export var nation_id: String = ""
@export var legacy_ids: Array[String] = []
@export var name: String = ""
@export var demonym: String = ""
@export var capital_city_id: String = ""
@export var government: String = ""
@export var climate: String = ""
@export var culture_summary: String = ""
@export var description: String = ""
@export var population_estimate: int = 0
@export var cities: Array[CityData] = []
@export var economy: Dictionary = {}
@export var society: Dictionary = {}
@export var generation: Dictionary = {}
@export var background: Dictionary = {}


static func from_dict(data: Dictionary) -> NationData:
    var nation := NationData.new()
    nation.nation_id = str(data.get("id", "")).strip_edges()
    nation.legacy_ids = _to_string_array(data.get("legacy_ids", []))
    nation.name = str(data.get("name", "")).strip_edges()
    nation.demonym = str(data.get("demonym", "")).strip_edges()
    nation.capital_city_id = str(data.get("capital_city_id", "")).strip_edges()
    nation.government = str(data.get("government", "")).strip_edges()
    nation.climate = str(data.get("climate", "")).strip_edges()
    nation.culture_summary = str(data.get("culture_summary", "")).strip_edges()
    nation.description = str(data.get("description", "")).strip_edges()
    nation.population_estimate = maxi(int(data.get("population_estimate", 0)), 0)
    nation.economy = _dictionary_copy(data.get("economy", {}))
    nation.society = _dictionary_copy(data.get("society", {}))
    nation.generation = _dictionary_copy(data.get("generation", {}))
    nation.background = _dictionary_copy(data.get("background", {}))

    for city_value in data.get("cities", []):
        if city_value is Dictionary:
            nation.cities.append(CityDataScript.from_dict(city_value))
    return nation


func get_city(city_id: String) -> CityData:
    for city in cities:
        if city.city_id == city_id:
            return city
    return null


func has_city(city_id: String) -> bool:
    return get_city(city_id) != null


func get_birth_weight() -> float:
    return maxf(float(generation.get("birth_weight", 1.0)), 0.0)


func get_male_birth_percent() -> float:
    return clampf(float(society.get("male_percent", 50.0)), 0.0, 100.0)


func get_average_fertility() -> float:
    return maxf(float(society.get("fertility_children", 3.0)), 0.0)


func to_dict() -> Dictionary:
    var city_data: Array[Dictionary] = []
    for city in cities:
        city_data.append(city.to_dict())
    return {
        "id": nation_id,
        "legacy_ids": legacy_ids.duplicate(),
        "name": name,
        "demonym": demonym,
        "capital_city_id": capital_city_id,
        "government": government,
        "climate": climate,
        "culture_summary": culture_summary,
        "description": description,
        "population_estimate": population_estimate,
        "cities": city_data,
        "economy": economy.duplicate(true),
        "society": society.duplicate(true),
        "generation": generation.duplicate(true),
        "background": background.duplicate(true),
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
