extends Resource
class_name HouseholdData

@export var household_id: String = ""
@export var nation_id: String = ""
@export var city_id: String = ""
@export var family_name: String = ""
@export var structure: String = "two_parents"
@export var wealth_band: String = "middle"
@export var member_ids: Array[String] = []
@export var parent_ids: Array[String] = []
@export var child_ids: Array[String] = []
@export var circumstances: Dictionary = {}


static func from_dict(data: Dictionary) -> HouseholdData:
    var household := HouseholdData.new()
    household.household_id = str(data.get("household_id", "")).strip_edges()
    household.nation_id = str(data.get("nation_id", "")).strip_edges()
    household.city_id = str(data.get("city_id", "")).strip_edges()
    household.family_name = str(data.get("family_name", "")).strip_edges()
    household.structure = str(data.get("structure", "two_parents")).strip_edges()
    household.wealth_band = str(data.get("wealth_band", "middle")).strip_edges()
    household.member_ids = _to_string_array(data.get("member_ids", []))
    household.parent_ids = _to_string_array(data.get("parent_ids", []))
    household.child_ids = _to_string_array(data.get("child_ids", []))
    if data.get("circumstances", {}) is Dictionary:
        household.circumstances = data.get("circumstances", {}).duplicate(true)
    return household


func to_dict() -> Dictionary:
    return {
        "household_id": household_id,
        "nation_id": nation_id,
        "city_id": city_id,
        "family_name": family_name,
        "structure": structure,
        "wealth_band": wealth_band,
        "member_ids": member_ids.duplicate(),
        "parent_ids": parent_ids.duplicate(),
        "child_ids": child_ids.duplicate(),
        "circumstances": circumstances.duplicate(true),
    }


static func _to_string_array(value: Variant) -> Array[String]:
    var result: Array[String] = []
    if value is Array:
        for item in value:
            result.append(str(item))
    return result
