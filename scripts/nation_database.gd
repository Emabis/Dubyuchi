extends Node

signal database_loaded(nation_count: int, city_count: int)

const DATA_PATH: String = "res://data/nations.json"
const NationDataScript = preload("res://scripts/data/nation_data.gd")

var _nations_by_id: Dictionary = {}
var _aliases: Dictionary = {}
var _ordered_nations: Array[NationData] = []
var _city_count: int = 0
var source_metadata: Dictionary = {}


func _ready() -> void:
    reload_database()


func reload_database() -> bool:
    _nations_by_id.clear()
    _aliases.clear()
    _ordered_nations.clear()
    _city_count = 0
    source_metadata.clear()

    if not FileAccess.file_exists(DATA_PATH):
        push_error("Nation database is missing: " + DATA_PATH)
        return false

    var text := FileAccess.get_file_as_string(DATA_PATH)
    var parsed: Variant = JSON.parse_string(text)
    if not (parsed is Dictionary):
        push_error("Nation database root must be a Dictionary.")
        return false

    var root: Dictionary = parsed
    if root.get("source", {}) is Dictionary:
        source_metadata = root.get("source", {}).duplicate(true)

    var nation_values: Variant = root.get("nations", [])
    if not (nation_values is Array):
        push_error("Nation database nations field must be an Array.")
        return false

    for nation_value in nation_values:
        if not (nation_value is Dictionary):
            push_warning("Skipped a non-Dictionary nation record.")
            continue
        var nation: NationData = NationDataScript.from_dict(nation_value)
        var canonical_id := normalize_nation_id(nation.nation_id)
        if canonical_id.is_empty():
            push_warning("Skipped a nation with no ID.")
            continue
        if _nations_by_id.has(canonical_id):
            push_error("Duplicate nation ID: " + canonical_id)
            continue

        nation.nation_id = canonical_id
        _nations_by_id[canonical_id] = nation
        _ordered_nations.append(nation)
        _aliases[canonical_id] = canonical_id
        for alias in nation.legacy_ids:
            _aliases[normalize_nation_id(alias)] = canonical_id
        _city_count += nation.cities.size()

    var errors := validate_database()
    for error in errors:
        push_error("Nation database: " + error)
    if not errors.is_empty():
        return false

    database_loaded.emit(_ordered_nations.size(), _city_count)
    return true


func normalize_nation_id(value: String) -> String:
    return value.strip_edges().to_lower().replace("-", "_").replace(" ", "_")


func resolve_nation_id(value: String) -> String:
    var normalized := normalize_nation_id(value)
    return str(_aliases.get(normalized, normalized))


func has_nation(nation_id: String) -> bool:
    return _nations_by_id.has(resolve_nation_id(nation_id))


func get_nation(nation_id: String) -> NationData:
    return _nations_by_id.get(resolve_nation_id(nation_id)) as NationData


func get_all_nations() -> Array[NationData]:
    return _ordered_nations.duplicate()


func get_city(nation_id: String, city_id: String) -> CityData:
    var nation := get_nation(nation_id)
    if nation == null:
        return null
    return nation.get_city(city_id)


func has_city(nation_id: String, city_id: String) -> bool:
    return get_city(nation_id, city_id) != null


func get_random_nation(rng: RandomNumberGenerator) -> NationData:
    if _ordered_nations.is_empty():
        return null

    var total_weight := 0.0
    for nation in _ordered_nations:
        total_weight += nation.get_birth_weight()
    if total_weight <= 0.0:
        return _ordered_nations[rng.randi_range(0, _ordered_nations.size() - 1)]

    var roll := rng.randf_range(0.0, total_weight)
    for nation in _ordered_nations:
        roll -= nation.get_birth_weight()
        if roll <= 0.0:
            return nation
    return _ordered_nations.back()


func get_random_city(nation_id: String, rng: RandomNumberGenerator) -> CityData:
    var nation := get_nation(nation_id)
    if nation == null or nation.cities.is_empty():
        return null

    var total_weight := 0.0
    for city in nation.cities:
        total_weight += maxf(city.birth_weight, 0.0)
    if total_weight <= 0.0:
        return nation.cities[rng.randi_range(0, nation.cities.size() - 1)]

    var roll := rng.randf_range(0.0, total_weight)
    for city in nation.cities:
        roll -= maxf(city.birth_weight, 0.0)
        if roll <= 0.0:
            return city
    return nation.cities.back()


func validate_database() -> PackedStringArray:
    var errors := PackedStringArray()
    if _ordered_nations.size() != 9:
        errors.append("expected 9 nations, found %d" % _ordered_nations.size())

    var global_city_keys: Dictionary = {}
    for nation in _ordered_nations:
        if nation.name.is_empty():
            errors.append("%s has no display name" % nation.nation_id)
        if nation.government.is_empty():
            errors.append("%s has no government definition" % nation.nation_id)
        if nation.cities.is_empty():
            errors.append("%s has no cities" % nation.nation_id)
        if not nation.has_city(nation.capital_city_id):
            errors.append("%s capital_city_id is not in its city list" % nation.nation_id)
        for city in nation.cities:
            if city.city_id.is_empty() or city.name.is_empty():
                errors.append("%s contains a city with a missing ID or name" % nation.nation_id)
            var city_key := "%s/%s" % [nation.nation_id, city.city_id]
            if global_city_keys.has(city_key):
                errors.append("duplicate city key: " + city_key)
            global_city_keys[city_key] = true
    return errors


func get_database_summary() -> Dictionary:
    return {
        "nation_count": _ordered_nations.size(),
        "city_count": _city_count,
        "nation_ids": _nations_by_id.keys(),
        "source": source_metadata.duplicate(true),
    }
