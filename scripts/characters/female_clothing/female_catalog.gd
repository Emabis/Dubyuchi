extends RefCounted
## Garment identity is shared by the four eligible female life stages.
const PATH = "res://resources/characters/female_clothing/catalog.json"
const STAGES = ["teen", "adult", "middle_aged", "elder"]
const SLOTS = ["shirt", "bottoms", "dress", "outerwear", "footwear"]
static var items: Dictionary = {}


static func all_items() -> Dictionary:
    if items.is_empty():
        var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
        if data is Dictionary:
            items = data.get("items", {})
    return items


static func get_item(id: String) -> Dictionary:
    return all_items().get(id, {})


static func ids(slot: String = "") -> Array:
    var result = []
    for id in all_items():
        if slot.is_empty() or items[id].slot == slot:
            result.append(id)
    return result
