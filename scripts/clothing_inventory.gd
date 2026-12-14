class_name ClothingInventory
extends RefCounted

## Pocket weights and capacities are measured in kilograms.
## The final CLOTHING_DATABASE dictionary is built once per inventory instance.

const OUTFIT_RECORDS: Dictionary = {
    # T-shirts: Human/Elf and Girl/Boy.
    "01_red": ["RED T-SHIRT", "tshirt"],
    "02_blue_star": ["BLUE STAR T-SHIRT", "tshirt"],
    "03_green": ["GREEN T-SHIRT", "tshirt"],
    "04_pink_heart": ["PINK HEART T-SHIRT", "tshirt"],
    "05_yellow": ["YELLOW T-SHIRT", "tshirt"],
    "06_white_blue_stripes": ["WHITE BLUE STRIPES T-SHIRT", "tshirt"],
    "07_orange_flower": ["ORANGE FLOWER T-SHIRT", "tshirt"],
    "08_teal": ["TEAL T-SHIRT", "tshirt"],
    "09_purple": ["PURPLE T-SHIRT", "tshirt"],
    "10_black_smiley": ["BLACK SMILEY T-SHIRT", "tshirt"],
    "11_green_raglan": ["GREEN RAGLAN T-SHIRT", "tshirt"],
    "12_blue_duck": ["BLUE DUCK T-SHIRT", "tshirt"],
    # Casual dresses: Human Girl and Elf Girl only.
    "d01_pink_collar": ["PINK COLLAR DRESS", "dress"],
    "d02_yellow_bow": ["YELLOW BOW DRESS", "dress"],
    "d03_lavender_flower_hem": ["LAVENDER FLOWER HEM", "dress"],
    "d04_blue_daisy": ["BLUE DAISY DRESS", "dress"],
    "d05_mint_heart_pocket": ["MINT HEART POCKET", "dress"],
    "d06_coral_gathered": ["CORAL GATHERED DRESS", "dress"],
    "d07_blue_stripe_bow": ["BLUE STRIPE BOW DRESS", "dress"],
    "d08_yellow_lace_collar": ["YELLOW LACE COLLAR", "dress"],
    "d09_purple_polkas": ["PURPLE POLKA DRESS", "dress"],
    "d10_blue_neck_bow": ["BLUE NECK BOW DRESS", "dress"],
    "d11_pink_flower_pocket": ["PINK FLOWER POCKET", "dress"],
    "d12_lime_ruffle": ["LIME RUFFLE DRESS", "dress"],
    # Pinafores: Human Girl and Elf Girl only.
    "d13_pink_pinafore_pocket": ["PINK PINAFORE POCKET", "dress"],
    "d14_yellow_ruffle_pinafore": ["YELLOW RUFFLE PINAFORE", "dress"],
    "d15_lavender_heart_pinafore": ["LAVENDER HEART PINAFORE", "dress"],
    "d16_blue_pinafore_pocket": ["BLUE PINAFORE POCKET", "dress"],
    "d17_mint_flower_pinafore": ["MINT FLOWER PINAFORE", "dress"],
    "d18_coral_gathered_pinafore": ["CORAL GATHERED PINAFORE", "dress"],
    "d19_blue_stripe_pinafore_pocket": ["STRIPE PINAFORE POCKET", "dress"],
    "d20_yellow_daisy_pinafore": ["YELLOW DAISY PINAFORE", "dress"],
    "d21_lavender_button_pinafore": ["LAVENDER BUTTON PINAFORE", "dress"],
    "d22_blue_heart_pocket": ["BLUE HEART POCKET", "dress"],
    "d23_pink_polka_pocket": ["PINK POLKA POCKET", "dress"],
    "d24_green_double_pocket": ["GREEN DOUBLE POCKET", "dress"],
    # Winter dresses: Human Girl and Elf Girl only.
    "d25_pink_cable_sweater": ["PINK CABLE SWEATER DRESS", "dress"],
    "d26_purple_snowflake_fur": ["PURPLE SNOWFLAKE FUR", "dress"],
    "d27_blue_pompom_fur": ["BLUE POMPOM FUR DRESS", "dress"],
    "d28_mint_fair_isle": ["MINT FAIR ISLE DRESS", "dress"],
    "d29_cream_pink_hearts": ["CREAM PINK HEARTS", "dress"],
    "d30_red_peter_pan": ["RED PETER PAN DRESS", "dress"],
    "d31_pink_sweater_double_pocket": ["PINK SWEATER TWO POCKETS", "dress"],
    "d32_navy_pink_bow": ["NAVY PINK BOW DRESS", "dress"],
    "d33_green_pompom": ["GREEN POMPOM DRESS", "dress"],
    "d34_blue_turtleneck_hem": ["BLUE TURTLENECK HEM", "dress"],
    "d35_cream_pink_belt": ["CREAM PINK BELT DRESS", "dress"],
    "d36_purple_snowflake_trim": ["PURPLE SNOWFLAKE TRIM", "dress"],
    # Formal dresses: Human Girl and Elf Girl only.
    "d37_red_pearl_bow": ["RED PEARL BOW DRESS", "dress"],
    "d38_lilac_collar_bow": ["LILAC COLLAR BOW DRESS", "dress"],
    "d39_teal_side_bow": ["TEAL SIDE BOW DRESS", "dress"],
    "d40_pink_tiered": ["PINK TIERED DRESS", "dress"],
    "d41_navy_heart_hem": ["NAVY HEART HEM DRESS", "dress"],
    "d42_yellow_pearl_lace": ["YELLOW PEARL LACE DRESS", "dress"],
    "d43_blue_side_bow_flowers": ["BLUE SIDE BOW FLOWERS", "dress"],
    "d44_purple_ruffle_hem": ["PURPLE RUFFLE HEM", "dress"],
    "d45_mint_collar_bow": ["MINT COLLAR BOW DRESS", "dress"],
    "d46_magenta_pearl_bow": ["MAGENTA PEARL BOW DRESS", "dress"],
    "d47_cream_gold_bow": ["CREAM GOLD BOW DRESS", "dress"],
    "d48_royal_blue_collar": ["ROYAL BLUE COLLAR DRESS", "dress"],
}

## Only these nine outfits have pockets. Every unlisted outfit receives
## has_pockets=false, max_item_count=0, and max_weight_capacity=0.0.
const POCKET_RULES: Dictionary = {
    "d05_mint_heart_pocket":
    {
        "has_pockets": true,
        "max_item_count": 1,
        "max_weight_capacity": 0.10,
    },
    "d11_pink_flower_pocket":
    {
        "has_pockets": true,
        "max_item_count": 1,
        "max_weight_capacity": 0.10,
    },
    "d13_pink_pinafore_pocket":
    {
        "has_pockets": true,
        "max_item_count": 1,
        "max_weight_capacity": 0.15,
    },
    "d16_blue_pinafore_pocket":
    {
        "has_pockets": true,
        "max_item_count": 1,
        "max_weight_capacity": 0.15,
    },
    "d19_blue_stripe_pinafore_pocket":
    {
        "has_pockets": true,
        "max_item_count": 1,
        "max_weight_capacity": 0.15,
    },
    "d22_blue_heart_pocket":
    {
        "has_pockets": true,
        "max_item_count": 1,
        "max_weight_capacity": 0.15,
    },
    "d23_pink_polka_pocket":
    {
        "has_pockets": true,
        "max_item_count": 1,
        "max_weight_capacity": 0.15,
    },
    "d24_green_double_pocket":
    {
        "has_pockets": true,
        "max_item_count": 2,
        "max_weight_capacity": 0.28,
    },
    "d31_pink_sweater_double_pocket":
    {
        "has_pockets": true,
        "max_item_count": 2,
        "max_weight_capacity": 0.22,
    },
}

## Small-world items for a toddler. Weight values are kilograms.
const ITEM_DATABASE: Dictionary = {
    "button": {"label": "Button", "weight": 0.002},
    "leaf": {"label": "Leaf", "weight": 0.003},
    "flower": {"label": "Flower", "weight": 0.004},
    "feather": {"label": "Feather", "weight": 0.005},
    "crayon": {"label": "Crayon", "weight": 0.008},
    "toy_block": {"label": "Toy Block", "weight": 0.025},
    "pebble": {"label": "Pebble", "weight": 0.035},
    "snack_bar": {"label": "Snack Bar", "weight": 0.045},
    "toy_car": {"label": "Small Toy Car", "weight": 0.060},
    "teddy_bear": {"label": "Teddy Bear", "weight": 0.080},
    "toy_dinosaur": {"label": "Toy Dinosaur", "weight": 0.100},
    "toy_ball": {"label": "Ball", "weight": 0.040},
    "toy_airplane": {"label": "Toy Airplane", "weight": 0.080},
    "small_doll": {"label": "Small Doll", "weight": 0.090},
    "apple": {"label": "Apple", "weight": 0.150},
    "rock": {"label": "Rock", "weight": 0.180},
}

var clothing_database: Dictionary = {}
var outfit_order: Array[String] = []
var equipped_outfit_id: String = "01_red"
var _pocket_items_by_outfit: Dictionary = {}
var _equipment_capacity_override: Dictionary = {}
signal capacity_changed
var _physical_inventory: WeakRef


func bind_physical_inventory(inventory: Node) -> void:
    # The existing six-slot array remains the sole owner of physical pocket items.
    _physical_inventory = weakref(inventory)


func physical_inventory() -> Node:
    return _physical_inventory.get_ref() if _physical_inventory != null else null


func get_usable_slot_count(capacity: Dictionary = {}) -> int:
    var selected := get_current_capacity() if capacity.is_empty() else capacity
    if not bool(selected.get("has_pockets", false)):
        return 0
    var count := maxi(0, int(selected.get("max_item_count", 0)))
    var inventory := physical_inventory()
    return mini(count, inventory.slots.size()) if inventory != null else count


func get_pickup_rejection(item_id: String) -> String:
    if not ITEM_DATABASE.has(item_id):
        return "UNKNOWN ITEM"
    var capacity := get_current_capacity()
    var limit := get_usable_slot_count(capacity)
    if limit == 0:
        return "NO POCKETS"
    if get_current_pocket_items().size() >= limit:
        return "POCKETS FULL"
    var inventory := physical_inventory()
    if inventory != null and inventory.first_free_pocket_slot() < 0:
        return "POCKETS FULL"
    if (
        get_current_pocket_weight() + float(ITEM_DATABASE[item_id].weight)
        > float(capacity.max_weight_capacity) + 0.000001
    ):
        return "TOO HEAVY"
    return ""


func can_use_capacity(capacity: Dictionary) -> bool:
    var count := get_usable_slot_count(capacity)
    if get_current_pocket_items().size() > count:
        return false
    if get_current_pocket_weight() > float(capacity.get("max_weight_capacity", 0.0)) + 0.000001:
        return false
    var inventory := physical_inventory()
    return inventory == null or not inventory.has_occupied_slot_after(count)


func _init() -> void:
    clothing_database = _build_clothing_database()


func _build_clothing_database() -> Dictionary:
    var database: Dictionary = {}
    for outfit_key: Variant in OUTFIT_RECORDS.keys():
        var outfit_id: String = String(outfit_key)
        outfit_order.append(outfit_id)
        var record: Array = OUTFIT_RECORDS[outfit_id]
        var category: String = String(record[1])
        var pocket_rule: Dictionary = (
            POCKET_RULES
            . get(
                outfit_id,
                {
                    "has_pockets": false,
                    "max_item_count": 0,
                    "max_weight_capacity": 0.0,
                }
            )
        )
        database[outfit_id] = {
            "label": String(record[0]),
            "category": category,
            "allowed_genders": ["Girl", "Boy"] if category == "tshirt" else ["Girl"],
            "has_pockets": bool(pocket_rule["has_pockets"]),
            "max_item_count": int(pocket_rule["max_item_count"]),
            "max_weight_capacity": float(pocket_rule["max_weight_capacity"]),
            "hooded": false,
            "render_slot": "one_piece" if category == "dress" else "shirt",
            "garment_type": "dress" if category == "dress" else "shirt",
            "covers_diaper": category == "dress",
            "hides_bottoms": category == "dress",
            "hides_shirt": category == "dress",
            "storage_slots": int(pocket_rule["max_item_count"]),
            "storage_weight": float(pocket_rule["max_weight_capacity"]),
        }
    _append_seasonal_outfits(database)
    return database


func _append_seasonal_outfits(database: Dictionary) -> void:
    var file := FileAccess.open("res://assets/clothing/seasonal/manifest.json", FileAccess.READ)
    if file == null:
        push_error("Seasonal clothing manifest could not be opened.")
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not (parsed is Dictionary):
        push_error("Seasonal clothing manifest is not valid JSON.")
        return
    var manifest: Dictionary = parsed
    var seasonal_outfits: Array = manifest.get("outfits", [])
    for raw_outfit: Variant in seasonal_outfits:
        if not (raw_outfit is Dictionary):
            continue
        var outfit: Dictionary = raw_outfit
        var outfit_id: String = String(outfit.get("id", ""))
        if outfit_id.is_empty() or database.has(outfit_id):
            continue
        var details: Array = outfit.get("details", [])
        var kind: String = String(outfit.get("kind", ""))
        var has_two_pockets: bool = details.has("double_pockets")
        var has_one_pocket: bool = details.has("flower_pocket")
        var has_pockets: bool = has_two_pockets or has_one_pocket
        var max_item_count: int = 2 if has_two_pockets else (1 if has_one_pocket else 0)
        var max_weight_capacity: float = 0.0
        if has_pockets:
            if kind in ["winter_coat", "winter_snowsuit"]:
                max_weight_capacity = 0.28
            elif kind == "raincoat":
                max_weight_capacity = 0.24
            elif has_two_pockets:
                max_weight_capacity = 0.20
            else:
                max_weight_capacity = 0.10
        var allowed_genders: Array[String] = ["Girl"]
        if String(outfit.get("allowed", "girl")) == "all":
            allowed_genders = ["Girl", "Boy"]
        var outerwear_kinds: Array[String] = [
            "spring_coat_dress",
            "winter_coat",
            "raincoat",
        ]
        var render_slot: String = "outerwear" if outerwear_kinds.has(kind) else "one_piece"
        outfit_order.append(outfit_id)
        database[outfit_id] = {
            "label": String(outfit.get("label", outfit_id)),
            "category": "seasonal",
            "seasonal_kind": kind,
            "allowed_genders": allowed_genders,
            "has_pockets": has_pockets,
            "max_item_count": max_item_count,
            "max_weight_capacity": max_weight_capacity,
            "hooded": details.has("hooded"),
            "render_slot": render_slot,
            "garment_type": kind,
            "covers_diaper": true,
            # Seasonal one-pieces and full-length coats both cover the hips/legs.
            # Mask modular pants so their color cannot leak through coat pockets,
            # dresses, swimsuits, pajamas, raincoats, or winter coats.
            "hides_bottoms": true,
            "hides_shirt": render_slot == "one_piece",
            "storage_slots": max_item_count,
            "storage_weight": max_weight_capacity,
        }


func can_wear_outfit(outfit_id: String, gender: String) -> bool:
    if not clothing_database.has(outfit_id):
        return false
    var outfit: Dictionary = clothing_database[outfit_id]
    var allowed_genders: Array = outfit["allowed_genders"]
    return allowed_genders.has(gender)


func get_available_outfit_ids(gender: String) -> Array[String]:
    var available: Array[String] = []
    for outfit_id: String in outfit_order:
        if can_wear_outfit(outfit_id, gender):
            available.append(outfit_id)
    return available


func equip_outfit(outfit_id: String, gender: String) -> bool:
    if not clothing_database.has(outfit_id):
        print("OUTFIT BLOCKED: Unknown outfit '%s'." % outfit_id)
        return false
    if not can_wear_outfit(outfit_id, gender):
        print(
            (
                "OUTFIT BLOCKED: %s is not available for the %s base."
                % [get_outfit_label(outfit_id), gender]
            )
        )
        return false
    equipped_outfit_id = outfit_id
    if not _pocket_items_by_outfit.has(outfit_id):
        _pocket_items_by_outfit[outfit_id] = []
    return true


func get_outfit_label(outfit_id: String = "") -> String:
    var selected_outfit_id: String = equipped_outfit_id if outfit_id.is_empty() else outfit_id
    if not clothing_database.has(selected_outfit_id):
        return "UNKNOWN OUTFIT"
    return String(clothing_database[selected_outfit_id]["label"])


func get_outfit_data(outfit_id: String = "") -> Dictionary:
    var selected_outfit_id: String = equipped_outfit_id if outfit_id.is_empty() else outfit_id
    if not clothing_database.has(selected_outfit_id):
        return {}
    return clothing_database[selected_outfit_id].duplicate(true)


func get_current_pocket_items() -> Array[String]:
    var inventory := physical_inventory()
    if inventory != null:
        return inventory.get_pocket_item_types()
    var stored_items: Array = _pocket_items_by_outfit.get(equipped_outfit_id, [])
    var result: Array[String] = []
    for item: Variant in stored_items:
        result.append(String(item))
    return result


func get_current_pocket_weight() -> float:
    var total_weight: float = 0.0
    for item_id: String in get_current_pocket_items():
        if not ITEM_DATABASE.has(item_id):
            continue
        var item_data: Dictionary = ITEM_DATABASE[item_id]
        total_weight += float(item_data["weight"])
    return total_weight


func set_equipment_capacity(capacity: Dictionary) -> void:
    var max_item_count: int = maxi(0, int(capacity.get("max_item_count", 0)))
    var max_weight_capacity: float = maxf(0.0, float(capacity.get("max_weight_capacity", 0.0)))
    var updated: Dictionary = {
        "has_pockets": max_item_count > 0 and max_weight_capacity > 0.0,
        "max_item_count": max_item_count,
        "max_weight_capacity": max_weight_capacity,
    }
    if updated != _equipment_capacity_override:
        _equipment_capacity_override = updated
        capacity_changed.emit()


func clear_equipment_capacity_override() -> void:
    _equipment_capacity_override.clear()
    capacity_changed.emit()


func get_current_capacity() -> Dictionary:
    if not _equipment_capacity_override.is_empty():
        return _equipment_capacity_override.duplicate(true)
    var outfit: Dictionary = get_outfit_data()
    if outfit.is_empty():
        return {
            "has_pockets": false,
            "max_item_count": 0,
            "max_weight_capacity": 0.0,
        }
    return {
        "has_pockets": bool(outfit.get("has_pockets", false)),
        "max_item_count": int(outfit.get("max_item_count", 0)),
        "max_weight_capacity": float(outfit.get("max_weight_capacity", 0.0)),
    }


func try_pick_up_item(item_id: String) -> bool:
    var normalized_item_id: String = item_id.strip_edges().to_lower()
    var inventory := physical_inventory()
    if inventory != null:
        return inventory.pick_up_by_catalog_id(normalized_item_id)
    if not clothing_database.has(equipped_outfit_id):
        return false
    var reason := get_pickup_rejection(normalized_item_id)
    if not reason.is_empty():
        print("PICKUP BLOCKED: ", reason)
        return false
    var pocket_items := get_current_pocket_items()
    pocket_items.append(normalized_item_id)
    _pocket_items_by_outfit[equipped_outfit_id] = pocket_items
    print("PICKUP SUCCESS: ", get_pocket_summary())
    return true


func remove_item_from_pocket(item_id: String) -> bool:
    # Physical toys leave through validated Drop/Store; never silently delete one.
    if physical_inventory() != null:
        return false
    var normalized_item_id: String = item_id.strip_edges().to_lower()
    var pocket_items: Array[String] = get_current_pocket_items()
    var item_index: int = pocket_items.find(normalized_item_id)
    if item_index < 0:
        return false
    pocket_items.remove_at(item_index)
    _pocket_items_by_outfit[equipped_outfit_id] = pocket_items
    return true


func get_pocket_summary() -> String:
    var outfit: Dictionary = get_outfit_data()
    var capacity: Dictionary = get_current_capacity()
    if outfit.is_empty() or not bool(capacity["has_pockets"]):
        return "NO POCKETS"
    return (
        "POCKET %d/%d  %.3f/%.3f KG"
        % [
            get_current_pocket_items().size(),
            int(capacity["max_item_count"]),
            get_current_pocket_weight(),
            float(capacity["max_weight_capacity"]),
        ]
    )
