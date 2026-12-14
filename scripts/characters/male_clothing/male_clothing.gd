extends Node2D
## Exact approved male fits on the existing joints; no artwork regeneration.
signal changed
const Catalog = preload("res://scripts/characters/male_clothing/male_catalog.gd")
const Art = preload("res://scripts/characters/male_clothing/male_fit_art.gd")
var actor: Node2D
var body: Node
var hair: Node
var layers: Dictionary = {}
var equipped: Dictionary = {}
var hood_up: bool = false
var _bound_data: Resource
var _refreshing: bool = false
var _covered_hair: bool = false
var _was_upper: bool = false
var _hair_z: Array = []
var _ear_visibility: Array = []

func _ready() -> void:
    actor = get_parent()
    if actor.get("life_stage") not in Catalog.STAGES:
        return
    if actor.is_node_ready():
        _bind()
    else:
        actor.ready.connect(_bind, CONNECT_ONE_SHOT)

func _bind() -> void:
    body = actor.get_node("BodyVariants")
    hair = actor.get_node("AgeHair")
    _hair_z = [hair.front.z_index, hair.back.z_index]
    for slot in Catalog.SLOTS:
        layers[slot] = {}
        for part in Art.PARTS:
            var original: Sprite2D = actor.parts["Head" if part == "Hood" else part]
            var sprite = Sprite2D.new()
            sprite.name = "Male_" + slot + "_" + part
            sprite.centered = false
            sprite.position = original.position
            sprite.texture_filter = TEXTURE_FILTER_NEAREST
            original.get_parent().add_child(sprite)
            layers[slot][part] = sprite
    actor.appearance_changed.connect(_on_appearance_changed)
    body.changed.connect(_refresh)
    hair.changed.connect(_refresh)
    _on_appearance_changed()

func is_eligible() -> bool:
    if actor == null or actor.life_stage not in Catalog.STAGES:
        return false
    var data: Resource = actor.character_data
    if data != null:
        if str(data.life_stage) in ["newborn", "baby", "infant", "toddler", "child"]:
            return false
        var identity = str(data.gender).strip_edges().to_lower()
        if identity.is_empty():
            identity = str(data.sex).strip_edges().to_lower()
        if not identity.is_empty():
            return identity in ["male", "boy", "man", "m"]
    return hair != null and hair.hair_gender == "Boy"

func get_available_item_ids(slot: String = "") -> Array:
    return Catalog.ids(slot) if is_eligible() else []

func get_equipped_items() -> Dictionary:
    return equipped.duplicate(true)

func equip_item(id: String) -> bool:
    if id not in get_available_item_ids():
        return false
    var item = Catalog.get_item(id)
    if item.slot == "shirt" and equipped.get("shirt", "") != id:
        hood_up = false
    equipped[item.slot] = id
    _store()
    _refresh()
    return true

func unequip_slot(slot: String) -> bool:
    if slot not in Catalog.SLOTS:
        return false
    equipped.erase(slot)
    if slot == "shirt":
        hood_up = false
    _store()
    _refresh()
    return true

func clear_upper_for_legacy() -> void:
    unequip_slot("shirt")

func _hood_item() -> String:
    var id = str(equipped.get("shirt", ""))
    return id if Catalog.get_item(id).get("hooded", false) else ""

func set_hood_up(value: bool) -> bool:
    if not is_eligible() or _hood_item().is_empty():
        return false
    hood_up = value
    _store()
    _refresh()
    return true

func export_selection() -> Dictionary:
    return {"version": 2, "items": get_equipped_items(), "hood_up": hood_up}

func _read_selection(saved: Dictionary) -> void:
    equipped.clear()
    var values = saved.get("items", {})
    if values is Dictionary:
        for slot in Catalog.SLOTS:
            var id = str(values.get(slot, ""))
            var item = Catalog.get_item(id)
            if not item.is_empty() and item.slot == slot:
                equipped[slot] = id
    hood_up = saved.get("hood_up", false) == true and not _hood_item().is_empty()

func _store() -> void:
    if actor.character_data == null:
        return
    actor.character_data.metadata["male_clothing"] = export_selection()
    actor.character_data.emit_changed()

func _on_appearance_changed() -> void:
    var data: Resource = actor.character_data
    if data != _bound_data:
        _bound_data = data
        equipped.clear()
        hood_up = false
        if data != null:
            var saved = data.metadata.get("male_clothing", {})
            if saved is Dictionary:
                _read_selection(saved)
    _refresh()

func _refresh() -> void:
    if _refreshing or layers.is_empty():
        return
    _refreshing = true
    var active = is_eligible()
    var upper = active and (equipped.has("shirt") or equipped.has("outerwear"))
    var lower = active and equipped.has("bottoms")
    var coverage_changed = body._male_upper_clothing_covers != upper
    body.set_male_clothing_coverage(upper, lower)
    var legacy = actor.get_node_or_null("TeenClothing")
    if coverage_changed and legacy != null:
        legacy._refresh()
    var hood_id = _hood_item() if active else ""
    for slot in Catalog.SLOTS:
        var id = str(equipped.get(slot, ""))
        var result = Art.build(id, actor.life_stage, hair.back_view, hood_up and id == hood_id) if active and not id.is_empty() else {}
        for part in layers[slot]:
            var sprite: Sprite2D = layers[slot][part]
            sprite.visible = not result.is_empty()
            sprite.texture = result.textures[part] if not result.is_empty() else null
            sprite.scale = Vector2.ONE
            var original: Sprite2D = actor.parts["Head" if part == "Hood" else part]
            sprite.position = original.position + result.get("offset", Vector2.ZERO)
            sprite.z_index = {"footwear": 1, "bottoms": 2, "shirt": 3, "outerwear": 4}[slot]
            if part == "Hood":
                sprite.visible = sprite.visible and id == hood_id
                sprite.z_index = 6
    var cover_hair = not hood_id.is_empty() and hood_up
    var female = actor.get_node_or_null("FemaleClothing")
    var female_hood = female != null and female._covered_hair
    if cover_hair or (_covered_hair and not female_hood):
        hair.front.visible = not cover_hair and not hair.back_view
        hair.back.visible = not cover_hair and hair.back_view
        if is_instance_valid(hair.long_underlay):
            hair.long_underlay.visible = not cover_hair and not hair.back_view and hair.style_index >= 120 and hair.style_index < 200
    if cover_hair and not _covered_hair:
        _ear_visibility.clear()
        for ear in actor.ears:
            _ear_visibility.append(ear.visible)
    if cover_hair:
        for ear in actor.ears:
            ear.hide()
    elif _covered_hair and not female_hood:
        for i in mini(actor.ears.size(), _ear_visibility.size()):
            actor.ears[i].visible = _ear_visibility[i]
    _covered_hair = cover_hair
    if upper:
        hair.front.z_index = 7
        hair.back.z_index = 7
    elif _was_upper and (female == null or not female.is_eligible()) and legacy == null:
        hair.front.z_index = _hair_z[0]
        hair.back.z_index = _hair_z[1]
    _was_upper = upper
    _refreshing = false
    changed.emit()
