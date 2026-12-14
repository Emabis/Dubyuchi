extends "res://scripts/modular_clothing_catalog.gd"
## Combine approved Child top collections, preserving their source catalogs.
const BASE_CATALOG = preload("res://scripts/modular_clothing_catalog.gd")
const TSHIRTS_PATH = "res://assets/characters/child/clothing/tshirts/catalog.json"
const LONG_SLEEVES_PATH = "res://assets/characters/child/clothing/long_sleeves/catalog.json"

const HOODIES_PATH = "res://assets/characters/child/clothing/casual_hoodies/catalog.json"


func _init() -> void:
    super._init(TSHIRTS_PATH)
    for path: String in [
        LONG_SLEEVES_PATH,
        HOODIES_PATH,
        "res://assets/characters/child/clothing/girl_seasonal/catalog.json",
        "res://assets/characters/child/clothing/boy_seasonal/catalog.json",
        "res://assets/characters/child/clothing/girl_dresses/catalog.json",
        "res://assets/characters/child/clothing/boy_outfits/catalog.json",
        "res://assets/characters/child/clothing/sleepwear/catalog.json",
        "res://assets/characters/child/clothing/bottoms_collection/catalog.json"
    ]:
        var extra = BASE_CATALOG.new(path)
        for id: String in extra._ordered_ids:
            if _items_by_id.has(id):
                push_error("Duplicate Child shirt ID: " + id)
                continue
            _items_by_id[id] = extra.get_item_data(id)
            _ordered_ids.append(id)
