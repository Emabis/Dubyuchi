extends RefCounted
## Explicit version-1 room data. IDs only; no textures, raw nodes or UI geometry.
const ROOM := "res://scenes/universal_interaction_test_room.tscn"
const AtomicJSON = preload("res://scripts/persistence/atomic_json.gd")
const Outfits = preload("res://scripts/wardrobe/outfit_slots.gd")
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")
const Settings = preload("res://scripts/toys/pickup/toy_settings.gd")
const Needs = preload("res://scripts/needs/character_needs.gd")
const FaceMarkings = preload("res://scripts/appearance/face_markings.gd")
const JewelryCatalog = preload("res://scripts/characters/jewelry/jewelry_catalog.gd")
const BOX_PATH := "Interactables/OtherInteractables/ToyBox"
const APPEARANCE_FIELDS := [
    "age",
    "species",
    "hair_gender",
    "hair_color_name",
    "human_hair_style_index",
    "elf_hair_style_index",
    "eye_color",
    "mouth_index"
]
var error := ""


static func number(value: Variant, low: float, high: float) -> bool:
    return (
        (value is int or value is float)
        and is_finite(float(value))
        and value >= low
        and value <= high
    )


static func vector(value: Variant) -> bool:
    return (
        value is Array
        and value.size() == 2
        and number(value[0], -1000000, 1000000)
        and number(value[1], -1000000, 1000000)
    )


static func wardrobe_path(character_id: String) -> String:
    return "user://wardrobe_%s.json" % character_id.sha256_text()


func fail(message: String) -> bool:
    error = message
    return false


func appearance(actor: Node) -> Dictionary:
    var result := {}
    for key in APPEARANCE_FIELDS:
        result[key] = actor.get(key)
    if actor.independent_ears:
        result.ear_type = actor.ear_type
    var skin: Color = actor.skin_tone
    result.skin_rgba = [skin.r, skin.g, skin.b, skin.a]
    result.hood_up = actor._hood_is_up
    result.human_back = actor._human_hair_back_view_enabled
    result.elf_back = actor._elf_hair_back_view_enabled
    var hats := actor.get_node_or_null("ApprovedHats")
    result.hat_id = hats.hat_id if hats != null else ""
    result.toddler_updo_fastenings = actor.toddler_updo_fastenings.duplicate(true)
    var markings: Dictionary = actor.get_face_markings()
    if not markings.is_empty():
        result.face_markings = markings
    var jewelry: Dictionary = actor.get_node("Jewelry").selections()
    if not jewelry.is_empty():
        result.jewelry = jewelry
    return result


func capture(room: Node, character_id: String) -> Dictionary:
    error = ""
    var actor := room.get_node_or_null("Player")
    var inventory := room.get_node_or_null("ToyInventory")
    var box := room.get_node_or_null(BOX_PATH)
    if (
        actor == null
        or inventory == null
        or box == null
        or box.storage_data == null
        or not actor.has_node("CharacterNeeds")
    ):
        fail("Room components are not ready.")
        return {}
    var outfits = Outfits.new()
    outfits.actor = actor
    outfits.save_path = wardrobe_path(character_id)
    outfits.slots.resize(9)
    # Unlike the permissive legacy UI reader, a manual checkpoint must never
    # silently turn an unreadable wardrobe file into nine empty slots.
    if FileAccess.file_exists(outfits.save_path):
        var disk = AtomicJSON.parse(FileAccess.get_file_as_string(outfits.save_path))
        if (
            not disk is Dictionary
            or not number(disk.get("version"), 1, 1)
            or not disk.get("slots") is Array
            or disk.slots.size() != 9
        ):
            fail("Existing wardrobe file is invalid; checkpoint was not written.")
            return {}
        outfits.slots = disk.slots.duplicate(true)
    var equipped: Dictionary = outfits.capture()
    if equipped.is_empty():
        fail(outfits.error_message)
        return {}
    for saved in outfits.slots:
        if saved != null and not valid_outfit(saved, outfits):
            return {}
    if not valid_outfit(equipped, outfits):
        return {}
    var needs: Node = actor.get_node("CharacterNeeds")
    var timers := {}
    for need in Needs.NEEDS:
        timers[String(need)] = float(needs._decay_elapsed.get(need, 0.0))
    var rows := []
    for item in inventory.items:
        if not is_instance_valid(item) or item.controller != inventory:
            fail("Unregistered physical item.")
            return {}
        if item.state not in [Toy.State.WORLD, Toy.State.INVENTORY, Toy.State.STORED]:
            fail("Transient/unsupported item state cannot be saved.")
            return {}
        if item.state == Toy.State.STORED and item.storage_container != box.storage_data:
            fail("Stored item owner does not match its container.")
            return {}
        if item.state != Toy.State.STORED and item.storage_container != null:
            fail("Item has conflicting storage ownership.")
            return {}
        rows.append(
            {
                "item_id": item.item_id,
                "definition_id": String(item.definition.id),
                "state": Toy.State.keys()[item.state],
                "room_id": ROOM,
                "position": [item.global_position.x, item.global_position.y],
                "rotation": item.global_rotation
            }
        )
    var data := {
        "room_id": ROOM,
        "player_position": [actor.global_position.x, actor.global_position.y],
        "appearance": appearance(actor),
        "equipment": equipped,
        "outfit_slots": outfits.slots.duplicate(true),
        "needs": needs.export_state(),
        "decay_elapsed": timers,
        "items": rows,
        "inventory_slots": ids(inventory.slots),
        "held_item_id": null,
        "containers":
        [{"container_id": box.storage_data.container_id, "slots": ids(box.storage_data.slots)}]
    }
    if not validate(data):
        return {}
    if not actor.pocket_inventory.can_use_capacity(
        actor.clothing_equipment.get_inventory_capacity()
    ):
        fail("Current inventory exceeds existing clothing capacity.")
        return {}
    return data


func ids(slots: Array) -> Array:
    var result := []
    for item in slots:
        result.append(item.item_id if is_instance_valid(item) else null)
    return result


func valid_outfit(saved: Variant, outfits: RefCounted) -> bool:
    if (
        not saved is Dictionary
        or not saved.get("items") is Array
        or not saved.get("active_outfit") is String
    ):
        return fail("Invalid outfit structure.")
    var occupied := {}
    for ref in saved.items:
        if (
            not ref is Dictionary
            or not ref.get("id") is String
            or not ref.get("slot") is String
            or not ref.get("source") is String
        ):
            return fail("Invalid clothing reference.")
        if (
            occupied.has(ref.slot)
            or not outfits.valid_reference(ref)
            or not outfits._frames_exist(ref)
            or outfits.thumbnail(ref) == null
        ):
            return fail("Clothing ID, gender, slot or required asset is unavailable: " + ref.id)
        occupied[ref.slot] = true
    if not outfits.actor.pocket_inventory.can_wear_outfit(
        saved.active_outfit, outfits.actor.hair_gender
    ):
        return fail("Invalid existing active-outfit reference.")
    return true


func validate(data: Variant) -> bool:
    error = ""
    if not data is Dictionary or not data.get("room_id") is String or data.room_id != ROOM:
        return fail("Unsupported/missing room ID.")
    if not vector(data.get("player_position")):
        return fail("Invalid player position.")
    if data.get("held_item_id") != null or not data.has("held_item_id"):
        return fail(
            "HELD/Hand Slot is not implemented in the supplied project. Save was kept untouched."
        )
    var look = data.get("appearance")
    if not look is Dictionary:
        return fail("Missing appearance.")
    if look.has("ear_type") and look.ear_type not in ["HUMAN", "ELF"]:
        return fail("Invalid ear type.")
    if look.has("hat_id") and (not look.hat_id is String or not preload("res://scripts/characters/approved_hats/hat_catalog.gd").valid_hat(look.hat_id)):
        return fail("Invalid hat reference.")
    if look.has("toddler_updo_fastenings") and not preload("res://scripts/characters/toddler_straight_updos.gd").valid_choices(look.toddler_updo_fastenings):
        return fail("Invalid toddler updo fastening choices.")
    if look.has("face_markings") and (
        not look.face_markings is Dictionary or FaceMarkings.clean(look.face_markings) != look.face_markings
    ):
        return fail("Invalid facial marking choices.")
    if look.has("jewelry") and (not look.jewelry is Dictionary or JewelryCatalog.clean(look.jewelry) != look.jewelry):
        return fail("Invalid jewelry references.")
    for key in ["hood_up", "human_back", "elf_back"]:
        if not look.get(key) is bool:
            return fail("Invalid appearance flag.")
    if not number(look.get("age"), 0, 160) or int(look.age) != look.age:
        return fail("Invalid existing visual age.")
    for key in ["human_hair_style_index", "elf_hair_style_index", "mouth_index"]:
        if not number(look.get(key), 0, 1000) or int(look[key]) != look[key]:
            return fail("Invalid appearance index.")
    if (
        look.get("species") not in ["Human", "Elf"]
        or look.get("hair_gender") not in ["Girl", "Boy"]
    ):
        return fail("Unsupported appearance reference.")
    if (
        look.get("hair_color_name")
        not in ["Blond", "Strawberry Blond", "Dark Brown", "Black", "Light Brown", "Ginger"]
    ):
        return fail("Invalid hair color.")
    if look.get("eye_color") not in ["Blue", "Brown", "Dark Brown", "Green", "Hazel"]:
        return fail("Invalid eye color.")
    if not look.get("skin_rgba") is Array or look.skin_rgba.size() != 4:
        return fail("Invalid skin color.")
    for channel in look.skin_rgba:
        if not number(channel, 0, 1):
            return fail("Invalid skin color channel.")
    if not data.get("outfit_slots") is Array or data.outfit_slots.size() != 9:
        return fail("Exactly nine outfit slots are required.")
    if not data.get("equipment") is Dictionary:
        return fail("Missing current clothing.")
    var needs = data.get("needs")
    if (
        not needs is Dictionary
        or not number(needs.get("version"), 1, 1)
        or not needs.get("needs") is Dictionary
        or needs.needs.size() != 6
    ):
        return fail("Invalid Needs data.")
    if not data.get("decay_elapsed") is Dictionary or data.decay_elapsed.size() != 6:
        return fail("Missing active-time decay progress.")
    for need in Needs.NEEDS:
        if not number(needs.needs.get(String(need)), 0, 100):
            return fail("Invalid actual Need value.")
        if not number(data.decay_elapsed.get(String(need)), 0, 1000000):
            return fail("Invalid decay progress.")
    if not data.get("items") is Array or data.items.size() > 1000:
        return fail("Invalid physical item registry.")
    var known := {}
    for definition in Settings.TOYS:
        known[definition.id] = definition
    var items := {}
    for item in data.items:
        if (
            not item is Dictionary
            or not item.get("item_id") is String
            or item.item_id.is_empty()
            or items.has(item.item_id)
        ):
            return fail("Missing/duplicate unique item ID.")
        if not item.get("definition_id") is String or not known.has(item.definition_id):
            return fail("Unknown item definition; no replacement was manufactured.")
        if not ResourceLoader.exists(known[item.definition_id].texture):
            return fail("Required toy asset is missing.")
        if item.get("state") not in ["WORLD", "INVENTORY", "STORED"]:
            return fail("Transient/unsupported toy state.")
        if (
            not item.get("room_id") is String
            or item.room_id != ROOM
            or not vector(item.get("position"))
            or not number(item.get("rotation"), -1000000, 1000000)
        ):
            return fail("Invalid world item transform/room.")
        items[item.item_id] = item
    if not data.get("inventory_slots") is Array or data.inventory_slots.size() != 6:
        return fail("Exactly six pocket slots are required.")
    if not data.get("containers") is Array:
        return fail("Missing container data.")
    var ownership := {}
    if not _owners(data.inventory_slots, "INVENTORY", items, ownership):
        return false
    var container_ids := {}
    for container in data.containers:
        if (
            not container is Dictionary
            or not container.get("container_id") is String
            or container.container_id.is_empty()
            or container_ids.has(container.container_id)
            or not container.get("slots") is Array
        ):
            return fail("Invalid/duplicate container ID.")
        container_ids[container.container_id] = true
        if not _owners(container.slots, "STORED", items, ownership):
            return false
    for id in items:
        if (
            (items[id].state == "WORLD" and ownership.has(id))
            or (items[id].state != "WORLD" and not ownership.has(id))
        ):
            return fail("Item must resolve to exactly one ownership state: " + id)
    return true


func _owners(slots: Array, state: String, items: Dictionary, ownership: Dictionary) -> bool:
    for id in slots:
        if id == null:
            continue
        if not id is String or not items.has(id) or ownership.has(id) or items[id].state != state:
            return fail("Missing item or duplicate/conflicting ownership.")
        ownership[id] = state
    return true


func restore(room: Node, data: Dictionary) -> bool:
    # Called only on the newly staged room after structural validation.
    var actor: Node = room.get_node("Player")
    var inventory: Node = room.get_node("ToyInventory")
    var box: Node = room.get_node(BOX_PATH)
    box._connect_storage()
    if (
        data.containers.size() != 1
        or data.containers[0].container_id != box.storage_data.container_id
        or data.containers[0].slots.size() != box.storage_data.slots.size()
    ):
        return fail("Saved container ID/slot count does not match the existing room.")
    # Appearance fields are the player's existing choices; no default actor is spawned.
    var look: Dictionary = data.appearance
    actor.age = int(look.age)
    actor.update_movement_for_age()
    actor.set_hair_gender(look.hair_gender)
    if (
        look.human_hair_style_index >= actor.get_human_hair_style_count()
        or look.elf_hair_style_index >= actor.get_elf_hair_style_count()
        or look.mouth_index > 26
    ):
        return fail("Appearance index is not in the current character catalog.")
    actor.apply_skin_tone(
        Color(look.skin_rgba[0], look.skin_rgba[1], look.skin_rgba[2], look.skin_rgba[3])
    )
    actor.toddler_updo_fastenings = look.get("toddler_updo_fastenings", {}).duplicate(true)
    actor.set_hair_color(look.hair_color_name)
    actor.set_human_hair_style(int(look.human_hair_style_index))
    actor.set_elf_hair_style(int(look.elf_hair_style_index))
    actor.set_species(look.species)
    if look.has("ear_type"):
        actor.set_ear_type(look.ear_type)
    actor.set_eye_color(look.eye_color)
    actor.set_mouth_index(int(look.mouth_index))
    actor.set_face_markings(look.get("face_markings", {}))
    var outfits = Outfits.new()
    outfits.actor = actor
    for saved in data.outfit_slots:
        if saved != null and not valid_outfit(saved, outfits):
            return false
    if not valid_outfit(data.equipment, outfits):
        return false
    outfits.slots.resize(9)
    outfits.slots[0] = data.equipment
    if not outfits.wear(0):
        return fail("Could not reconstruct current clothing: " + outfits.error_message)
    # active_outfit is legacy selection metadata, independent of saved slot 1.
    actor.tshirt_style = data.equipment.active_outfit
    actor.pocket_inventory.equip_outfit(actor.tshirt_style, actor.hair_gender)
    actor._refresh_equipment_capacity()
    if outfits.capture() != data.equipment:
        return fail("Clothing rules rejected the saved layer combination.")
    if look.hood_up and not actor._current_outfit_is_hooded:
        return fail("Raised hood has no equipped hooded garment.")
    actor._apply_hood_hair_visibility(look.hood_up)
    if actor._current_outfit_is_hooded:
        actor._set_hood_endpoint(look.hood_up)
    actor.set_human_hair_back_view_enabled(look.human_back)
    actor.set_elf_hair_back_view_enabled(look.elf_back)
    var hats := actor.get_node_or_null("ApprovedHats")
    if hats != null and not hats.equip(str(look.get("hat_id", "")), false):
        return fail("Could not restore approved hat.")
    if not actor.get_node("Jewelry").apply_selection(look.get("jewelry", {}), false):
        return fail("Could not restore jewelry.")
    # Compare fields after existing setters, allowing native Color precision.
    var result := appearance(actor)
    for key in result:
        if key != "skin_rgba" and result[key] != look.get(key, "" if key == "hat_id" else null):
            return fail("Appearance reference could not be restored: " + key)
    var needs: Node = actor.get_node("CharacterNeeds")
    for need in Needs.NEEDS:
        if data.decay_elapsed[String(need)] >= float(needs.decay_interval_seconds[String(need)]):
            return fail("Saved decay progress is outside the existing interval.")
    needs.import_state(data.needs)
    needs._decay_elapsed = data.decay_elapsed.duplicate(true)
    # Remove only the staged room's default spawned toys. The save is authoritative.
    inventory.slots.fill(null)
    for toy in inventory.items:
        toy.free()
    inventory.items.clear()
    var definitions := {}
    for definition in Settings.TOYS:
        definitions[definition.id] = definition
    var by_id := {}
    for row in data.items:
        var toy = Toy.new()
        toy.definition = definitions[row.definition_id]
        toy.item_id = row.item_id
        toy.controller = inventory
        inventory._world_parent.add_child(toy)
        toy.set_state(Toy.State[row.state])
        toy.global_position = Vector2(row.position[0], row.position[1])
        toy.global_rotation = row.rotation
        inventory.items.append(toy)
        by_id[row.item_id] = toy
    # Insert in saved slot order; every admission uses the existing weight/count rules.
    for index in 6:
        var id = data.inventory_slots[index]
        if id == null:
            continue
        var toy: Node = by_id[id]
        if index >= inventory.usable_slot_count() or not inventory.pocket_rejection(toy).is_empty():
            return fail(
                "Saved pocket contents exceed the restored clothing's existing count/weight rules."
            )
        inventory.slots[index] = toy
    for index in box.storage_data.slots.size():
        var id = data.containers[0].slots[index]
        if id == null:
            continue
        var toy: Node = by_id[id]
        box.storage_data.slots[index] = toy
        toy.storage_container = box.storage_data
    actor.global_position = Vector2(data.player_position[0], data.player_position[1])
    actor.velocity = Vector2.ZERO
    box.storage_data.contents_changed.emit()
    inventory.inventory_changed.emit()
    # Load is a discontinuity, not a refill animation. Seed the existing view from
    # restored actual values so a frame of default 100 never flashes on screen.
    var hud: Node = room.get_node("NeedsHUD")
    for need in Needs.NEEDS:
        hud.target_values[need] = needs.get_need(need)
        hud.displayed_values[need] = needs.get_need(need)
        hud._render_need(need)
    return true
