extends Node2D
## Shared female garment IDs; each overlay follows the existing body's joints.
## Selection persists in the existing CharacterData metadata/save pipeline.
signal changed
const Catalog = preload("res://scripts/characters/female_clothing/female_catalog.gd")
const Art = preload("res://scripts/characters/female_clothing/female_fit_art.gd")
const TEEN_FITS = {"Flat": "Flat", "Slight": "A", "Small": "B", "Medium": "C", "Fuller": "D"}
var actor: Node2D
var body: Node
var hair: Node
var layers: Dictionary = {}
var equipped: Dictionary = {}
var hood_up: bool = false
var _bound_data: Resource
var _refreshing: bool = false
var _covered_hair: bool = false
var _hair_z: Array = []
var _arm_originals: Dictionary = {}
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
            sprite.name = "Female_" + slot + "_" + part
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
            return identity in ["female", "girl", "woman", "f"]
    # Unbound foundation-room mannequins use the existing Girl/Boy browser filter.
    return hair != null and hair.hair_gender == "Girl"


func get_available_item_ids(slot: String = "") -> Array:
    return Catalog.ids(slot) if is_eligible() else []


func get_equipped_items() -> Dictionary:
    return equipped.duplicate(true)


func equip_item(id: String) -> bool:
    if id not in get_available_item_ids():
        return false
    var item = Catalog.get_item(id)
    var previous_hood = _hood_item()
    if item.slot == "dress":
        equipped.erase("bottoms")
        if not item.get("under_top", false):
            equipped.erase("shirt")
    elif item.slot in ["shirt", "bottoms"] and equipped.has("dress"):
        var dress = Catalog.get_item(equipped.dress)
        if item.slot == "bottoms" or not dress.get("under_top", false):
            equipped.erase("dress")
    equipped[item.slot] = id
    if _hood_item() != previous_hood:
        hood_up = false
    _store()
    _refresh()
    return true


func unequip_slot(slot: String) -> bool:
    if slot not in Catalog.SLOTS:
        return false
    equipped.erase(slot)
    if _hood_item().is_empty():
        hood_up = false
    _store()
    _refresh()
    return true


func clear_upper_for_legacy() -> void:
    equipped.erase("shirt")
    equipped.erase("dress")
    _store()
    _refresh()


func _hood_item() -> String:
    for slot in ["outerwear", "shirt", "dress"]:
        var id = str(equipped.get(slot, ""))
        if not id.is_empty() and Catalog.get_item(id).get("hooded", false):
            return id
    return ""


func set_hood_up(value: bool) -> bool:
    if not is_eligible() or _hood_item().is_empty():
        return false
    hood_up = value
    _store()
    _refresh()
    return true


func set_fit_preset(label: String) -> bool:
    if not is_eligible():
        return false
    if actor.life_stage == "teen":
        return body.set_body_size(TEEN_FITS[label]) if TEEN_FITS.has(label) else false
    return body.set_body_size(label)


func export_selection() -> Dictionary:
    return {"version": 1, "items": get_equipped_items(), "hood_up": hood_up}


func _read_selection(saved: Dictionary) -> void:
    equipped.clear()
    var values = saved.get("items", {})
    if values is Dictionary:
        for slot in Catalog.SLOTS:
            var id = str(values.get(slot, ""))
            var item = Catalog.get_item(id)
            if not item.is_empty() and item.slot == slot:
                equipped[slot] = id
    if equipped.has("dress"):
        equipped.erase("bottoms")
        if not Catalog.get_item(equipped.dress).get("under_top", false):
            equipped.erase("shirt")
    hood_up = saved.get("hood_up", false) == true and not _hood_item().is_empty()


func _store() -> void:
    if actor.character_data == null:
        return
    actor.character_data.metadata["female_clothing"] = export_selection()
    actor.character_data.emit_changed()


func _on_appearance_changed() -> void:
    var data: Resource = actor.character_data
    if data != _bound_data:
        _bound_data = data
        equipped.clear()
        hood_up = false
        if data != null:
            var saved = data.metadata.get("female_clothing", {})
            if saved is Dictionary:
                _read_selection(saved)
    _refresh()


func _refresh() -> void:
    if _refreshing or layers.is_empty():
        return
    _refreshing = true
    var active = is_eligible()
    var upper = (
        active and (equipped.has("shirt") or equipped.has("dress") or equipped.has("outerwear"))
    )
    var lower = active and (equipped.has("bottoms") or equipped.has("dress"))
    var legacy = actor.get_node_or_null("TeenClothing")
    if legacy != null:
        legacy.set_external_coverage(upper, lower)
    else:
        if body._upper_clothing_covers != upper or body._lower_clothing_covers != lower:
            body.set_clothing_coverage(upper, lower)
    _apply_dress_arms(active)
    var hood_id = _hood_item() if active else ""
    for slot in Catalog.SLOTS:
        var id = str(equipped.get(slot, ""))
        var result = (
            Art.build(
                id,
                actor.life_stage,
                body.body_size if body.enabled else "Flat",
                hair.back_view,
                hood_up and id == hood_id
            )
            if active and not id.is_empty()
            else {}
        )
        for part in layers[slot]:
            var sprite: Sprite2D = layers[slot][part]
            sprite.visible = not result.is_empty()
            sprite.texture = result.textures[part] if not result.is_empty() else null
            sprite.scale = result.get("texture_scale", Vector2.ONE)
            var original: Sprite2D = actor.parts["Head" if part == "Hood" else part]
            sprite.position = original.position + result.get("offset", Vector2.ZERO)
            sprite.z_index = {"footwear": 1, "bottoms": 2, "shirt": 3, "dress": 4, "outerwear": 5}[slot]
            if part == "Hood":
                sprite.visible = sprite.visible and id == hood_id
                sprite.z_index = 6
    var cover_hair = not hood_id.is_empty() and hood_up
    if cover_hair or _covered_hair:
        hair.front.visible = not cover_hair and not hair.back_view
        hair.back.visible = not cover_hair and hair.back_view
        if is_instance_valid(hair.long_underlay):
            hair.long_underlay.visible = (
                not cover_hair
                and not hair.back_view
                and hair.style_index >= 120
                and hair.style_index < 200
            )
    if cover_hair and not _covered_hair:
        _ear_visibility.clear()
        for ear in actor.ears:
            _ear_visibility.append(ear.visible)
    if cover_hair:
        for ear in actor.ears:
            ear.hide()
    elif _covered_hair:
        for i in mini(actor.ears.size(), _ear_visibility.size()):
            actor.ears[i].visible = _ear_visibility[i]
    _covered_hair = cover_hair
    if upper:
        hair.front.z_index = 7
        hair.back.z_index = 7
    elif legacy == null:
        hair.front.z_index = _hair_z[0]
        hair.back.z_index = _hair_z[1]
    hair.apply_approved_long_depth()
    _refreshing = false
    changed.emit()

# The approved asymmetric dress carries tintable replacements for its strap-side
# arm. Keep the original joints and tint, and restore their textures on unequip.
func _apply_dress_arms(active: bool) -> void:
    var dress = Catalog.get_item(str(equipped.get("dress", ""))) if active else {}
    var view = "back" if hair.back_view else "front"
    var overrides: Dictionary = dress.get("arm_parts", {}).get(actor.life_stage, {}).get(view, {})
    for part in _arm_originals.keys():
        if not overrides.has(part):
            var sprite: Sprite2D = actor.parts[part]
            sprite.texture = _arm_originals[part].texture
            sprite.offset = _arm_originals[part].offset
            _arm_originals.erase(part)
    for part in overrides:
        var sprite: Sprite2D = actor.parts[part]
        if not _arm_originals.has(part):
            _arm_originals[part] = {"texture": sprite.texture, "offset": sprite.offset}
        sprite.texture = load(overrides[part])
        sprite.offset = _arm_originals[part].offset - Vector2(Art.PAD, Art.PAD)
