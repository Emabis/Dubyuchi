extends RefCounted
## Wardrobe references only. Clothing catalogs, rendering and capacity remain owned
## by the existing player/clothing APIs. No toy data or copied art is stored here.
const SLOT_COUNT := 9
var actor: Node
var slots: Array = []
var save_path := ""
var error_message := ""


func bind_player(player: Node, path_override: String = "") -> void:
    actor = player
    var identity := String(player.get_node("/root/GlobalData").current_character_id)
    if identity.is_empty():
        identity = "interaction_test_player"
    save_path = (
        path_override
        if not path_override.is_empty()
        else "user://wardrobe_%s.json" % identity.sha256_text()
    )
    slots = []
    slots.resize(SLOT_COUNT)
    if not FileAccess.file_exists(save_path):
        return
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path))
    if not parsed is Dictionary or parsed.get("version") != 1 or not parsed.get("slots") is Array:
        return
    for index in mini(SLOT_COUNT, parsed.slots.size()):
        if parsed.slots[index] is Dictionary and parsed.slots[index].get("items") is Array:
            slots[index] = parsed.slots[index].duplicate(true)


func available(category: String) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    if category == "MERFOLK":
        for id in actor.get_available_modular_item_ids("one_piece", "merfolk_traditional"):
            var item: Dictionary = actor.modular_clothing_catalog.get_item_data(id)
            result.append({
                "source": "modular", "id": id, "slot": "one_piece",
                "label": item.label, "clan": item.clan,
            })
        return result
    for id in actor.pocket_inventory.get_available_outfit_ids(actor.hair_gender):
        var data: Dictionary = actor.pocket_inventory.get_outfit_data(id)
        var slot := String(data.get("render_slot", "shirt"))
        var is_dress := String(data.get("garment_type", "")).contains("dress")
        if (
            (category == "CLOTHES" and slot in ["shirt", "outerwear"] and not is_dress)
            or (category == "DRESSES" and is_dress)
        ):
            result.append({"source": "legacy", "id": id, "slot": slot, "label": data.label})
    var categories := {
        "CLOTHES": ["shirt", "outerwear"],
        "PANTS": ["bottoms"],
        "SOCKS": ["socks"],
        "DRESSES": ["one_piece"]
    }
    for slot in categories.get(category, []):
        for id in actor.get_available_modular_item_ids(slot):
            var data: Dictionary = actor.modular_clothing_catalog.get_item_data(id)
            if category == "DRESSES" and (
                not String(data.get("garment_type", "")).contains("dress")
                or data.get("category") == "merfolk_traditional"
            ):
                continue
            result.append({"source": "modular", "id": id, "slot": slot, "label": data.label})
    return result


func valid_reference(ref: Dictionary) -> bool:
    var id := String(ref.get("id", ""))
    if ref.get("source") == "modular":
        var data: Dictionary = actor.modular_clothing_catalog.get_item_data(id)
        return (
            not data.is_empty()
            and data.get("slot") == ref.get("slot")
            and actor.can_equip_modular_clothing_item(id)
        )
    if ref.get("source") == "legacy":
        var data: Dictionary = actor.pocket_inventory.get_outfit_data(id)
        return (
            not data.is_empty()
            and data.get("render_slot") == ref.get("slot")
            and actor.pocket_inventory.can_wear_outfit(id, actor.hair_gender)
        )
    return false


func equip(ref: Dictionary) -> bool:
    error_message = ""
    if not valid_reference(ref):
        error_message = "This clothing is not available for this character."
        return false
    var ok: bool
    if ref.source == "modular":
        ok = actor.equip_modular_clothing_item(ref.id)
    else:
        actor.set_tshirt_style(ref.id)
        ok = (
            actor.tshirt_style == ref.id and actor.clothing_equipment.last_capacity_error.is_empty()
        )
    if not ok:
        error_message = actor.clothing_equipment.last_capacity_error
    return ok


func is_wearing_merfolk() -> bool:
    for item in actor.get_equipped_clothing_items():
        if item.slot == "one_piece" and item.get("category") == "merfolk_traditional":
            return true
    return false


func capture() -> Dictionary:
    var refs: Array = []
    for item in actor.get_equipped_clothing_items():
        var ref := {
            "id": String(item.get("id", "")),
            "slot": String(item.get("slot", "")),
            "source":
            (
                "modular"
                if actor.modular_clothing_catalog.has_item(String(item.get("id", "")))
                else "legacy"
            )
        }
        if not valid_reference(ref):
            error_message = "An equipped item has no compatible catalog reference; outfit was not saved."
            return {}
        refs.append(ref)
    return {"items": refs, "active_outfit": actor.tshirt_style}


func save_current(index: int) -> bool:
    error_message = ""
    if index < 0 or index >= SLOT_COUNT:
        return false
    var outfit := capture()
    if outfit.is_empty():
        return false
    return _commit(index, outfit)


func clear_slot(index: int) -> bool:
    if index < 0 or index >= SLOT_COUNT:
        return false
    return _commit(index, null)


func _commit(index: int, value: Variant) -> bool:
    var next := slots.duplicate(true)
    next[index] = value
    var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
    if file == null:
        error_message = "Could not save this outfit."
        return false
    file.store_string(JSON.stringify({"version": 1, "slots": next}, "\t"))
    file.flush()
    var write_error := file.get_error()
    file.close()
    if write_error != OK or DirAccess.rename_absolute(save_path + ".tmp", save_path) != OK:
        error_message = "Could not save this outfit."
        return false
    slots = next
    return true


func wear(index: int) -> bool:
    error_message = ""
    if index < 0 or index >= SLOT_COUNT or not slots[index] is Dictionary:
        return false
    var saved: Dictionary = slots[index]
    var used_slots := {}
    for ref in saved.items:
        if not ref is Dictionary or not valid_reference(ref) or used_slots.has(ref.get("slot")):
            error_message = "Saved clothing is unavailable; current outfit was kept."
            return false
        used_slots[ref.slot] = true
    # Validate every resource before touching the live outfit.
    for ref in saved.items:
        if thumbnail(ref) == null or not _frames_exist(ref):
            error_message = "Saved clothing assets are missing; current outfit was kept."
            return false
    # Preflight the complete saved combination before any layers are removed.
    var final_items: Array = []
    for ref in saved.items:
        var item: Dictionary = (
            actor.modular_clothing_catalog.get_item_data(ref.id)
            if ref.source == "modular"
            else actor.pocket_inventory.get_outfit_data(ref.id)
        )
        item["slot"] = ref.slot
        final_items.append(item)
    if not actor.clothing_equipment.begin_capacity_change(final_items):
        error_message = actor.clothing_equipment.last_capacity_error
        return false
    var before: Array = actor.get_equipped_clothing_items()
    var previous_style: String = actor.tshirt_style
    for item in before:
        actor.unequip_modular_clothing_slot(item.slot)
    # Use existing legacy loading (including hems/hood/pocket metadata), then the
    # modular API. Stash previous legacy layers because its API replaces one slot.
    var legacy: Array = saved.items.filter(func(r): return r.source == "legacy")
    legacy.sort_custom(
        func(a, b):
            return a.id != saved.get("active_outfit", "") and b.id == saved.get("active_outfit", "")
    )
    var loaded: Array = []
    for ref in legacy:
        if not equip(ref):
            return _rollback(before, previous_style)
        for item in actor.get_equipped_clothing_items():
            if item.id == ref.id:
                loaded.append(item)
    for item in loaded:
        if not actor.equip_clothing_item(item):
            return _rollback(before, previous_style)
    # SLOT_ORDER is the existing architecture; overalls/dress exclusion stays there.
    for slot in actor.clothing_equipment.SLOT_ORDER:
        for ref in saved.items:
            if ref.source == "modular" and ref.slot == slot:
                if not equip(ref):
                    return _rollback(before, previous_style)
    actor._refresh_hood_from_equipment()
    actor.clothing_equipment.end_capacity_change()
    return true


func _rollback(items: Array, style: String) -> bool:
    for item in actor.get_equipped_clothing_items():
        actor.unequip_modular_clothing_slot(item.slot)
    for item in items:
        actor.equip_clothing_item(item)
    actor.tshirt_style = style
    actor._refresh_hood_from_equipment()
    actor.clothing_equipment.end_capacity_change()
    error_message = "Could not wear saved outfit; current clothing was restored."
    return false


func _frame_path(ref: Dictionary, side: String) -> String:
    if ref.get("source") == "modular":
        return String(
            actor.modular_clothing_catalog.get_item_data(ref.id).get(side + "_frames", "")
        )
    var data: Dictionary = actor.pocket_inventory.get_outfit_data(ref.id)
    var folder: String = {"tshirt": "tshirts", "dress": "dresses", "seasonal": "seasonal"}.get(
        data.get("category"), ""
    )
    return "res://assets/clothing/%s/%s/%s_frames.tres" % [folder, ref.id, side]


func _frames_exist(ref: Dictionary) -> bool:
    return (
        ResourceLoader.exists(_frame_path(ref, "front"))
        and ResourceLoader.exists(_frame_path(ref, "back"))
    )


func thumbnail(ref: Dictionary) -> Texture2D:
    if not valid_reference(ref) or not _frames_exist(ref):
        return null
    var frames := load(_frame_path(ref, "front")) as SpriteFrames
    if frames == null or not frames.has_animation(&"idle") or frames.get_frame_count(&"idle") == 0:
        return null
    var texture := frames.get_frame_texture(&"idle", 0)
    var bounds := texture.get_image().get_used_rect()
    if bounds.size == Vector2i.ZERO:
        return null
    var crop := AtlasTexture.new()
    crop.atlas = texture
    crop.region = Rect2(bounds)
    return crop


func label_for(ref: Dictionary) -> String:
    var data: Dictionary = (
        actor.modular_clothing_catalog.get_item_data(ref.get("id", ""))
        if ref.get("source") == "modular"
        else actor.pocket_inventory.get_outfit_data(ref.get("id", ""))
    )
    return String(data.get("label", ref.get("id", "Unavailable")))
