extends RefCounted
## Shared item IDs and one equipment slot per category for every character.
const SLOTS := ["necklace", "choker", "earring", "bracelet", "watch", "ring"]
const LABELS := {
    "necklace": "Necklace / pendant", "choker": "Choker", "earring": "Earrings",
    "bracelet": "Bracelet", "watch": "Watch", "ring": "Ring",
}
const META := "jewelry"
const KidArt = preload("res://scripts/characters/jewelry/kid_jewelry_art.gd")
const FACE_DATA = "res://scripts/characters/jewelry/face_accessories.json"
static var _face_data: Dictionary = {}
static var _items: Dictionary = {}


# ID, label, finish, native pixel design.
const ITEMS := {
    "necklace": [
        ["fine_gold_chain", "Fine Gold Chain", "gold", "fine"],
        ["silver_moon", "Silver Crescent Pendant", "silver", "moon"],
        ["rose_heart", "Rose Heart Pendant", "rose", "heart"],
        ["teal_drop", "Teal Drop Pendant", "teal", "drop"],
        ["pearl_necklace", "Pearl Necklace", "pearl", "pearls"],
        ["gold_star", "Gold Star Pendant", "gold", "star"],
        ["bronze_key", "Bronze Key Pendant", "bronze", "key"],
        ["garnet_gem", "Garnet Gem Pendant", "garnet", "diamond"],
        ["silver_bar", "Silver Bar Pendant", "silver", "bar"],
        ["jade_leaf", "Jade Leaf Pendant", "jade", "leaf"],
        ["etched_coin", "Etched Coin Necklace", "bronze", "coin"],
        ["jet_double_chain", "Jet Double Chain", "jet", "double"],
    ],
    "choker": [
        ["velvet_choker", "Velvet Ribbon", "jet", "velvet"],
        ["lace_choker", "Garnet Scalloped Lace", "garnet", "lace"],
        ["pearl_choker", "Seed Pearl Choker", "pearl", "pearls"],
        ["gold_collar", "Slim Gold Collar", "gold", "fine"],
        ["teal_choker", "Teal Gem Choker", "teal", "diamond"],
        ["rose_choker", "Rose Double Cord", "rose", "double"],
    ],
    "earring": [
        ["gold_studs", "Gold Studs", "gold", "stud"],
        ["pearl_studs", "Pearl Studs", "pearl", "round"],
        ["silver_hoops", "Silver Hoops", "silver", "hoop"],
        ["rose_huggies", "Rose Huggies", "rose", "huggie"],
        ["teal_drops", "Teal Teardrops", "teal", "drop"],
        ["gold_stars", "Gold Star Studs", "gold", "star"],
        ["silver_moons", "Silver Crescent Studs", "silver", "moon"],
        ["bronze_threaders", "Bronze Threaders", "bronze", "thread"],
        ["garnet_earrings", "Garnet Diamond Drops", "garnet", "diamond"],
        ["jade_earrings", "Jade Leaf Drops", "jade", "leaf"],
        ["rose_hearts", "Rose Heart Studs", "rose", "heart"],
        ["jet_earring_bars", "Jet Bar Earrings", "jet", "bar"],
    ],
    "bracelet": [
        ["gold_bangle", "Gold Bangle", "gold", "fine"],
        ["silver_cuff", "Brushed Silver Cuff", "silver", "cuff"],
        ["teal_bracelet", "Teal Bead Bracelet", "teal", "beads"],
        ["pearl_bracelet", "Pearl Bracelet", "pearl", "pearls"],
        ["rose_link_bracelet", "Rose Link Bracelet", "rose", "links"],
        ["woven_cord", "Woven Garnet Cord", "garnet", "woven"],
        ["jade_bracelet", "Jade Charm Bracelet", "jade", "charm"],
        ["bronze_wrap", "Bronze Double Wrap", "bronze", "double"],
    ],
    "watch": [
        ["silver_dial", "Silver Dress Watch", "silver", "dial"],
        ["bronze_field_watch", "Bronze Field Watch", "bronze", "field"],
        ["jet_digital", "Jet Digital Watch", "jet", "digital"],
        ["rose_square", "Rose Square Watch", "rose", "square"],
        ["teal_sport", "Teal Sport Watch", "teal", "sport"],
        ["gold_oval", "Gold Oval Watch", "gold", "oval"],
    ],
    "ring": [
        ["gold_band", "Gold Band", "gold", "band"],
        ["silver_signet", "Silver Signet Ring", "silver", "signet"],
        ["garnet_solitaire", "Garnet Solitaire", "garnet", "diamond"],
        ["jade_ring", "Jade Stone Ring", "jade", "leaf"],
        ["pearl_twist", "Pearl Twist Ring", "pearl", "round"],
        ["rose_stack", "Rose Stacked Rings", "rose", "double"],
    ],
}
static func collection(stage: String) -> String:
    return stage if stage in ["toddler", "child", "swaddle"] else "older"


static func face_data() -> Dictionary:
    if _face_data.is_empty():
        _face_data = JSON.parse_string(FileAccess.get_file_as_string(FACE_DATA))
    return _face_data


static func jewelry_rows(slot: String, stage: String) -> Array:
    if stage in ["toddler", "child"]:
        return KidArt.catalog(stage, slot).map(
            func(row: Array) -> Array: return [KidArt.key(stage, row[0]), row[1], row[2], str(row[3]) if slot == "necklace" else ""]
        )
    return ITEMS[slot]


static func items_for(stage: String, slot: String) -> Array:
    if stage == "swaddle":
        return []
    if slot == "face":
        return face_data().collections[collection(stage)]
    return jewelry_rows(slot, stage).map(func(row: Array) -> Dictionary: return {"id":row[0], "name":row[1]})


static func item(id: String) -> Dictionary:
    if _items.is_empty():
        for stage in ["toddler", "child", "older"]:
            for slot in SLOTS:
                for row in jewelry_rows(slot, stage):
                    _items[row[0]] = {"id":row[0], "name":row[1], "label":row[1], "finish":row[2], "design":row[3], "slot":slot, "collection":stage}
            for row in items_for(stage, "face"):
                var value: Dictionary = row.duplicate()
                value.slot = "face"
                value.collection = stage
                _items[row.id] = value
    return _items.get(id, {})


static func clean(value: Variant, stage := "") -> Dictionary:
    var result := {}
    if not value is Dictionary or stage == "swaddle":
        return result
    for slot in SLOTS + ["face"]:
        var id: Variant = value.get(slot)
        if not id is String:
            continue
        var accessory := item(id)
        if accessory.get("slot") == slot and (stage.is_empty() or accessory.collection == collection(stage)):
            result[slot] = id
    var face := item(result.get("face", ""))
    if face.get("kind") in ["patch", "mono"] and value.get("eye") == "right":
        result.eye = "right"
    if face.has("group") and face.group != "Other" and value.get("mask") == true:
        result.mask = true
    return result
