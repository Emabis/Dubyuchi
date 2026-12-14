class_name ClothingEquipment
extends Node2D

signal equipment_changed(items: Array)

## Draw order is controlled by the matching sibling order in
## player_character.tscn. Every slot remains below the moving head stack.
const SLOT_ORDER: Array[String] = [
    "socks",
    "bottoms",
    "shirt",
    # Footwear stays above pants but below long one-piece outfits and coats, so
    # only the part below a dress/coat hem remains visible.
    "footwear",
    "one_piece",
    "outerwear",
]
const OVERALL_TYPES: Array[String] = ["overalls", "dungarees"]
const HIGH_CAPACITY_TYPES: Array[String] = [
    "overalls",
    "dungarees",
    "cargo_pants",
]

@onready var diaper_base: Node2D = $DiaperBase
@onready var diaper_front: AnimatedSprite2D = $DiaperBase/Front
@onready var diaper_back: AnimatedSprite2D = $DiaperBase/Back
@onready var shirt_hem_layer: Node2D = $ShirtHemLayer
@onready var shirt_hem_front: AnimatedSprite2D = $ShirtHemLayer/Front
@onready var shirt_hem_back: AnimatedSprite2D = $ShirtHemLayer/Back
@onready var overall_top_layer: Node2D = $OverallTopLayer
@onready var overall_top_front: AnimatedSprite2D = $OverallTopLayer/Front
@onready var overall_top_back: AnimatedSprite2D = $OverallTopLayer/Back
@onready var _slot_nodes: Dictionary = {
    "socks": $SocksLayer,
    "bottoms": $BottomsLayer,
    "shirt": $ShirtLayer,
    "one_piece": $OnePieceLayer,
    "outerwear": $OuterwearLayer,
    "footwear": $FootwearLayer,
}

var _equipped_items: Dictionary = {}
var _show_back_view: bool = false
var _body_visible: bool = true
var _animation: StringName = &"idle"
var _diaper_enabled: bool = true
var _legacy_active_slot: String = ""
## The existing pocket component supplies the acceptance check; no capacity data here.
var capacity_change_allowed: Callable
var last_capacity_error := ""
var _capacity_change_depth := 0


func _capacity_accepts(equipped: Dictionary) -> bool:
    last_capacity_error = ""
    if _capacity_change_depth > 0 or not capacity_change_allowed.is_valid():
        return true
    if capacity_change_allowed.call(_inventory_capacity_for(equipped)):
        return true
    last_capacity_error = "EMPTY POCKETS FIRST"
    return false


func _with_item(equipped: Dictionary, item: Dictionary) -> Dictionary:
    var next := equipped.duplicate()
    var normalized := _normalize_item(item)
    var slot: String = normalized.slot
    if slot == "outerwear" and OVERALL_TYPES.has(String(normalized.get("garment_type", ""))):
        next.erase("one_piece")
    next[slot] = normalized
    return next


func can_equip_capacity(item: Dictionary, legacy := false) -> bool:
    var next := _equipped_items.duplicate()
    if legacy:
        next.erase(_legacy_active_slot)
    var candidate := item.duplicate()
    if legacy:
        candidate["slot"] = candidate.get("render_slot", "shirt")
    return _capacity_accepts(_with_item(next, candidate))


func begin_capacity_change(final_items: Array) -> bool:
    if _capacity_change_depth > 0:
        return false
    var next: Dictionary = {}
    for slot in SLOT_ORDER:
        for item in final_items:
            if item.get("slot", "") == slot:
                next = _with_item(next, item)
    if not _capacity_accepts(next):
        return false
    _capacity_change_depth = 1
    return true


func end_capacity_change() -> void:
    if _capacity_change_depth == 0:
        return
    _capacity_change_depth = 0
    _notify_equipment_changed()


func is_capacity_change_active() -> bool:
    return _capacity_change_depth > 0


func _notify_equipment_changed() -> void:
    if _capacity_change_depth == 0:
        equipment_changed.emit(get_equipped_items())


func equip_item(item: Dictionary) -> bool:
    var normalized: Dictionary = _normalize_item(item)
    var slot: String = String(normalized.get("slot", ""))
    if not SLOT_ORDER.has(slot):
        push_error("CLOTHING EQUIP BLOCKED: Unknown slot '%s'." % slot)
        return false

    if not can_equip_capacity(normalized):
        return false

    var front_frames: SpriteFrames = _resolve_sprite_frames(normalized.get("front_frames"))
    var back_frames: SpriteFrames = _resolve_sprite_frames(normalized.get("back_frames"))
    if front_frames == null or back_frames == null:
        push_error(
            (
                "CLOTHING EQUIP BLOCKED: %s needs front and back SpriteFrames."
                % String(normalized.get("id", "unknown_item"))
            )
        )
        return false

    var layer: Node2D = _slot_nodes[slot] as Node2D
    if slot == "one_piece":
        # The approved neckline was fitted above the neck skin and below the hair.
        layer.z_index = 0 if normalized.get("complete_outfit", false) else -2
    var front: AnimatedSprite2D = layer.get_node("Front") as AnimatedSprite2D
    var back: AnimatedSprite2D = layer.get_node("Back") as AnimatedSprite2D
    var garment_type: String = String(normalized.get("garment_type", ""))
    # Overalls replace a one-piece outfit so the shirt can remain active beneath
    # the straps. Pants stay equipped but become hidden until overalls come off.
    if slot == "outerwear" and OVERALL_TYPES.has(garment_type):
        if _equipped_items.has("one_piece"):
            _equipped_items.erase("one_piece")
            _clear_slot_frames("one_piece")
    front.sprite_frames = front_frames
    back.sprite_frames = back_frames
    normalized["front_frames"] = front_frames
    normalized["back_frames"] = back_frames
    _equipped_items[slot] = normalized
    _refresh_auxiliary_frames()
    _refresh_visibility()
    _notify_equipment_changed()
    return true


func equip_legacy_outfit(
    outfit_data: Dictionary, front_frames: SpriteFrames, back_frames: SpriteFrames
) -> bool:
    if not can_equip_capacity(outfit_data, true):
        return false
    # Replace only the previous full-outfit layer. Modular pants, socks, and
    # footwear remain equipped so a shirt can be combined with them and shoes
    # can remain beneath a dress or coat.
    if not _legacy_active_slot.is_empty():
        _equipped_items.erase(_legacy_active_slot)
        _clear_slot_frames(_legacy_active_slot)
    var item: Dictionary = outfit_data.duplicate(true)
    item["id"] = String(outfit_data.get("id", "legacy_outfit"))
    item["slot"] = String(outfit_data.get("render_slot", "shirt"))
    item["front_frames"] = front_frames
    item["back_frames"] = back_frames
    _legacy_active_slot = String(item["slot"])
    return equip_item(item)


func unequip_slot(slot: String) -> bool:
    var normalized_slot: String = slot.strip_edges().to_lower()
    if not SLOT_ORDER.has(normalized_slot):
        return false
    if not _equipped_items.has(normalized_slot):
        return false
    var next := _equipped_items.duplicate()
    next.erase(normalized_slot)
    if not _capacity_accepts(next):
        return false
    _equipped_items.erase(normalized_slot)
    _clear_slot_frames(normalized_slot)
    if _legacy_active_slot == normalized_slot:
        _legacy_active_slot = ""
    _refresh_auxiliary_frames()
    _refresh_visibility()
    _notify_equipment_changed()
    return true


func clear_all_equipment(emit_change: bool = true) -> void:
    if not _capacity_accepts({}):
        return
    _equipped_items.clear()
    _legacy_active_slot = ""
    for slot: String in SLOT_ORDER:
        _clear_slot_frames(slot)
    _clear_auxiliary_frames()
    _refresh_visibility()
    if emit_change:
        _notify_equipment_changed()


func set_back_view(enabled: bool) -> void:
    _show_back_view = enabled
    _refresh_visibility()


func set_body_visible(enabled: bool) -> void:
    _body_visible = enabled
    _refresh_visibility()


func set_diaper_enabled(enabled: bool) -> void:
    _diaper_enabled = enabled
    _refresh_visibility()


func set_active_outfit_offset(offset: Vector2) -> void:
    for slot: String in SLOT_ORDER:
        (_slot_nodes[slot] as Node2D).position = Vector2.ZERO
    shirt_hem_layer.position = Vector2.ZERO
    overall_top_layer.position = Vector2.ZERO
    if _slot_nodes.has(_legacy_active_slot):
        (_slot_nodes[_legacy_active_slot] as Node2D).position = offset
        if _legacy_active_slot == "shirt":
            shirt_hem_layer.position = offset


func sync_animation(animation: StringName, frame: int) -> void:
    var previous_animation := _animation
    _animation = animation
    if previous_animation != animation and wears_complete_outfit():
        _refresh_visibility()
    _sync_sprite(diaper_front, animation, frame)
    _sync_sprite(diaper_back, animation, frame)
    for slot: String in SLOT_ORDER:
        var layer: Node2D = _slot_nodes[slot] as Node2D
        _sync_sprite(layer.get_node("Front") as AnimatedSprite2D, animation, frame)
        _sync_sprite(layer.get_node("Back") as AnimatedSprite2D, animation, frame)
    _sync_sprite(shirt_hem_front, animation, frame)
    _sync_sprite(shirt_hem_back, animation, frame)
    _sync_sprite(overall_top_front, animation, frame)
    _sync_sprite(overall_top_back, animation, frame)


func get_equipped_items() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for slot: String in SLOT_ORDER:
        if not _equipped_items.has(slot):
            continue
        var item: Dictionary = _equipped_items[slot]
        result.append(item.duplicate(true))
    return result


func get_inventory_capacity() -> Dictionary:
    return _inventory_capacity_for(_equipped_items)


func wears_complete_outfit() -> bool:
    return _has_complete_outfit(_equipped_items)


func _has_complete_outfit(equipped: Dictionary) -> bool:
    var outfit: Dictionary = equipped.get("one_piece", {})
    return bool(outfit.get("complete_outfit", false))


func _inventory_capacity_for(equipped: Dictionary) -> Dictionary:
    var slot_count: int = 0
    var weight_capacity: float = 0.0
    var bottoms_hidden: bool = _bottoms_hidden_for(equipped)
    var shirt_hidden: bool = _shirt_hidden_for(equipped)
    var socks_hidden: bool = _socks_hidden_for(equipped)
    var complete_outfit: bool = _has_complete_outfit(equipped)
    for slot: String in SLOT_ORDER:
        if not equipped.has(slot):
            continue
        if complete_outfit and slot != "one_piece":
            continue
        if slot == "bottoms" and bottoms_hidden:
            continue
        if slot == "shirt" and shirt_hidden:
            continue
        if slot == "socks" and socks_hidden:
            continue
        var item: Dictionary = equipped[slot]
        slot_count += int(item.get("storage_slots", 0))
        weight_capacity += float(item.get("storage_weight", 0.0))
    return {
        "has_pockets": slot_count > 0 and weight_capacity > 0.0,
        "max_item_count": slot_count,
        "max_weight_capacity": weight_capacity,
    }


func is_diaper_visible() -> bool:
    return diaper_base.visible


func are_socks_visible() -> bool:
    return (_slot_nodes["socks"] as Node2D).visible


func are_bottoms_visible() -> bool:
    return (_slot_nodes["bottoms"] as Node2D).visible


func _refresh_visibility() -> void:
    var visible_items := _equipped_items
    var complete_outfit := wears_complete_outfit()
    if complete_outfit and _animation == &"fall":
        var outfit: Dictionary = _equipped_items["one_piece"]
        var side := "back_frames" if _show_back_view else "front_frames"
        var frames := outfit[side] as SpriteFrames
        if not frames.has_animation(&"fall"):
            # Use the already fitted lower layers until the character stands again.
            visible_items = _equipped_items.duplicate()
            visible_items.erase("one_piece")
            complete_outfit = false
    var bottoms_hidden := complete_outfit or _bottoms_hidden_for(visible_items)
    var shirt_hidden := complete_outfit or _shirt_hidden_for(visible_items)
    var socks_hidden := complete_outfit or _socks_hidden_for(visible_items)
    for slot: String in SLOT_ORDER:
        var layer: Node2D = _slot_nodes[slot] as Node2D
        var slot_visible: bool = _body_visible and visible_items.has(slot)
        if slot == "bottoms" and bottoms_hidden:
            slot_visible = false
        if slot == "shirt" and shirt_hidden:
            slot_visible = false
        if slot == "socks" and socks_hidden:
            slot_visible = false
        if complete_outfit and slot in ["footwear", "outerwear"]:
            slot_visible = false
        layer.visible = slot_visible
        var front: AnimatedSprite2D = layer.get_node("Front") as AnimatedSprite2D
        var back: AnimatedSprite2D = layer.get_node("Back") as AnimatedSprite2D
        front.visible = slot_visible and not _show_back_view
        back.visible = slot_visible and _show_back_view

    # A shirt hem is a small, bottom-dependent extension of the currently
    # equipped shirt.  Pants and jeans receive two rows of overlap; shorts and
    # skirts receive one.  This prevents a single generic rule from swallowing
    # short garments while still making the shirt sit over a waistband.
    var bottoms_visible: bool = (
        _body_visible and _equipped_items.has("bottoms") and not bottoms_hidden
    )
    var shirt_visible: bool = _body_visible and _equipped_items.has("shirt") and not shirt_hidden
    var show_shirt_hem: bool = (
        bottoms_visible
        and shirt_visible
        and shirt_hem_front.sprite_frames != null
        and shirt_hem_back.sprite_frames != null
    )
    shirt_hem_layer.visible = show_shirt_hem
    shirt_hem_front.visible = show_shirt_hem and not _show_back_view
    shirt_hem_back.visible = show_shirt_hem and _show_back_view

    # Overalls are split at the waist: legs remain below the shirt while the bib
    # and straps render above it.  Long dresses/coats hide both halves together.
    var show_overall_top: bool = (
        bottoms_visible
        and overall_top_front.sprite_frames != null
        and overall_top_back.sprite_frames != null
    )
    overall_top_layer.visible = show_overall_top
    overall_top_front.visible = show_overall_top and not _show_back_view
    overall_top_back.visible = show_overall_top and _show_back_view

    var show_diaper: bool = (
        _body_visible and _diaper_enabled and not _clothing_covers_diaper(visible_items)
    )
    diaper_base.visible = show_diaper
    diaper_front.visible = show_diaper and not _show_back_view
    diaper_back.visible = show_diaper and _show_back_view


func _refresh_auxiliary_frames() -> void:
    _clear_auxiliary_frames()
    if not _equipped_items.has("bottoms"):
        return
    var bottoms: Dictionary = _equipped_items["bottoms"]
    if bool(bottoms.get("has_upper_layer", false)):
        overall_top_front.sprite_frames = _resolve_sprite_frames(bottoms.get("upper_front_frames"))
        overall_top_back.sprite_frames = _resolve_sprite_frames(bottoms.get("upper_back_frames"))

    var overlap_profile: String = String(bottoms.get("shirt_overlap_profile", ""))
    if overlap_profile == "overall_split":
        return
    if not _equipped_items.has("shirt"):
        return
    var shirt: Dictionary = _equipped_items["shirt"]
    var hem_sets: Dictionary = shirt.get("hem_frame_sets", {})
    if not hem_sets.has(overlap_profile):
        return
    var selected_set: Dictionary = hem_sets[overlap_profile]
    shirt_hem_front.sprite_frames = _resolve_sprite_frames(selected_set.get("front"))
    shirt_hem_back.sprite_frames = _resolve_sprite_frames(selected_set.get("back"))


func _clear_auxiliary_frames() -> void:
    for sprite: AnimatedSprite2D in [
        shirt_hem_front,
        shirt_hem_back,
        overall_top_front,
        overall_top_back,
    ]:
        sprite.stop()
        sprite.sprite_frames = null
    shirt_hem_layer.visible = false
    overall_top_layer.visible = false


func _clothing_covers_diaper(equipped: Dictionary) -> bool:
    for slot: String in SLOT_ORDER:
        if not equipped.has(slot):
            continue
        if slot in ["bottoms", "one_piece"]:
            return true
        var item: Dictionary = equipped[slot]
        if bool(item.get("covers_diaper", false)):
            return true
    return false


func _bottoms_hidden_for(equipped: Dictionary) -> bool:
    if equipped.has("one_piece"):
        var one_piece: Dictionary = equipped["one_piece"]
        return bool(one_piece.get("hides_bottoms", true))
    if not equipped.has("outerwear"):
        return false
    var outerwear: Dictionary = equipped["outerwear"]
    var garment_type: String = String(outerwear.get("garment_type", ""))
    return bool(outerwear.get("hides_bottoms", false)) or OVERALL_TYPES.has(garment_type)


func _shirt_hidden_for(equipped: Dictionary) -> bool:
    if not equipped.has("one_piece"):
        return false
    var one_piece: Dictionary = equipped["one_piece"]
    return bool(one_piece.get("hides_shirt", true))


func _socks_hidden_for(equipped: Dictionary) -> bool:
    if not equipped.has("footwear"):
        return false
    var footwear: Dictionary = equipped["footwear"]
    return bool(footwear.get("hides_socks", false))


func _normalize_item(item: Dictionary) -> Dictionary:
    var normalized: Dictionary = item.duplicate(true)
    var slot: String = String(normalized.get("slot", "")).to_lower()
    var garment_type: String = String(normalized.get("garment_type", slot)).to_lower()
    normalized["slot"] = slot
    normalized["garment_type"] = garment_type

    if not normalized.has("covers_diaper"):
        normalized["covers_diaper"] = (
            slot in ["bottoms", "one_piece"] or OVERALL_TYPES.has(garment_type)
        )
    if not normalized.has("hides_bottoms"):
        normalized["hides_bottoms"] = (
            slot == "one_piece" or (slot == "outerwear" and OVERALL_TYPES.has(garment_type))
        )
    if not normalized.has("hides_shirt"):
        normalized["hides_shirt"] = slot == "one_piece"

    if not normalized.has("storage_slots"):
        normalized["storage_slots"] = _default_storage_slots(garment_type)
    if not normalized.has("storage_weight"):
        normalized["storage_weight"] = _default_storage_weight(garment_type)
    return normalized


func _default_storage_slots(garment_type: String) -> int:
    if HIGH_CAPACITY_TYPES.has(garment_type):
        return 4
    match garment_type:
        "pants", "jeans":
            return 2
        "shorts", "skirt", "pinafore_skirt":
            return 1
        _:
            return 0


func _default_storage_weight(garment_type: String) -> float:
    if HIGH_CAPACITY_TYPES.has(garment_type):
        return 0.40
    match garment_type:
        "pants", "jeans":
            return 0.24
        "shorts":
            return 0.12
        "skirt", "pinafore_skirt":
            return 0.10
        _:
            return 0.0


func _resolve_sprite_frames(source: Variant) -> SpriteFrames:
    if source is SpriteFrames:
        return source as SpriteFrames
    if source is String:
        var resource_path: String = String(source)
        if ResourceLoader.exists(resource_path):
            return load(resource_path) as SpriteFrames
    return null


func _clear_slot_frames(slot: String) -> void:
    var layer: Node2D = _slot_nodes[slot] as Node2D
    var front: AnimatedSprite2D = layer.get_node("Front") as AnimatedSprite2D
    var back: AnimatedSprite2D = layer.get_node("Back") as AnimatedSprite2D
    front.stop()
    back.stop()
    front.sprite_frames = null
    back.sprite_frames = null
    layer.visible = false


func _sync_sprite(sprite: AnimatedSprite2D, animation: StringName, frame: int) -> void:
    if sprite.sprite_frames == null:
        return
    if not sprite.sprite_frames.has_animation(animation):
        return
    sprite.animation = animation
    sprite.frame = clampi(frame, 0, maxi(0, sprite.sprite_frames.get_frame_count(animation) - 1))
    sprite.pause()
