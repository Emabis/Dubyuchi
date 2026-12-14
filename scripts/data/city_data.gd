extends Resource
class_name CityData

@export var city_id: String = ""
@export var name: String = ""
@export var is_capital: bool = false
@export_range(0.0, 100.0, 0.01) var birth_weight: float = 1.0
@export var context: String = ""


static func from_dict(data: Dictionary) -> CityData:
    var city := CityData.new()
    city.city_id = str(data.get("id", "")).strip_edges()
    city.name = str(data.get("name", "")).strip_edges()
    city.is_capital = bool(data.get("is_capital", false))
    city.birth_weight = maxf(float(data.get("birth_weight", 1.0)), 0.0)
    city.context = str(data.get("context", "")).strip_edges()
    return city


func to_dict() -> Dictionary:
    return {
        "id": city_id,
        "name": name,
        "is_capital": is_capital,
        "birth_weight": birth_weight,
        "context": context,
    }
