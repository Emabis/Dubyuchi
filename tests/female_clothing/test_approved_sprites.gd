extends SceneTree
## Checks every approved fit in the real age scene, plus saves and legacy slots.
const Catalog = preload("res://scripts/characters/female_clothing/female_catalog.gd")
const Art = preload("res://scripts/characters/female_clothing/female_fit_art.gd")
const Bodies = preload("res://scripts/characters/body_variants/body_variant_art.gd")
const Data = preload("res://scripts/data/character_data.gd")
var failures: Array = []
var cases = 0

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)
        push_error(message)

func snapshot(actor: Node) -> Dictionary:
    var result = {}
    for part in actor.parts:
        var sprite = actor.parts[part]
        result[part] = [sprite.texture.get_image().get_data().hex_encode().sha256_text(), sprite.position, sprite.scale, sprite.rotation, sprite.self_modulate]
    return result

func run() -> void:
    check(Catalog.ids().size() == 325, "Approved library must contain 325 approved garments and shoes")
    for stage in Catalog.STAGES:
        var actor = load("res://scenes/characters/foundation/" + stage + "_base.tscn").instantiate()
        root.add_child(actor)
        var body = actor.get_node("BodyVariants")
        var hair = actor.get_node("AgeHair")
        var clothing = actor.get_node("FemaleClothing")
        var data = Data.new()
        data.life_stage = stage
        data.gender = "Female"
        data.metadata = {"unrelated": {"kept": true}}
        actor.bind_character(data)
        for size in Bodies.SIZES:
            body.set_body_size(size)
            for id in Catalog.ids():
                for slot in Catalog.SLOTS:
                    clothing.unequip_slot(slot)
                check(clothing.equip_item(id), "Equip failed: " + stage + id)
                var item = Catalog.get_item(id)
                for hood in ([false, true] if item.hooded else [false]):
                    if item.hooded:
                        check(clothing.set_hood_up(hood), "Hood state failed")
                    for back in [false, true]:
                        hair.set_back_view(back)
                        var before = snapshot(actor)
                        var traits = body.export_body_traits()
                        clothing._refresh()
                        var art = Art.build(id, stage, size, back, hood)
                        if art.is_empty():
                            check(false, "Missing approved fit: " + id + stage + size)
                            continue
                        var merged = Image.create(art.canvas.x, art.canvas.y, false, Image.FORMAT_RGBA8)
                        # Preview PNGs use Godot's white, zero-alpha background.
                        merged.fill(art.source.get_pixel(0, 0))
                        for part in Art.PARTS:
                            var sprite = clothing.layers[item.slot][part]
                            var source = actor.parts["Head" if part == "Hood" else part]
                            check(sprite.get_parent() == source.get_parent(), "Wrong supporting joint: " + part)
                            check(sprite.global_position == actor.global_position + art.origin, "Canvas alignment: " + stage + part)
                            check(sprite.scale == Vector2.ONE and sprite.self_modulate == Color.WHITE, "Pixel scale or color changed")
                            var im: Image = sprite.texture.get_image()
                            merged.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
                        check(merged.get_data() == art.source.get_data(), "Runtime changed approved pixels: " + id + stage + size + art.view)
                        var record = item.fits[stage][size][art.view]
                        check(art.source.get_data().hex_encode().sha256_text() == record.pixel_sha256, "Importer changed approved pixels")
                        check(snapshot(actor) == before, "Body sprite/transform/tint changed")
                        check(body.export_body_traits() == traits, "Body proportions changed")
                        cases += 1
                var expected = clothing.export_selection()
                var restored = Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
                actor.bind_character(restored)
                data = restored
                check(clothing.export_selection() == expected, "Save/load lost clothing: " + id)
                check(data.metadata.unrelated.kept, "Unrelated metadata changed")
            print("VERIFIED: ", stage, " / ", size)
        for slot in Catalog.SLOTS:
            clothing.unequip_slot(slot)
        hair.set_back_view(false)
        check(not clothing.set_hood_up(true), "Non-hooded state accepted")
        check(body.bra.visible, "Base coverage did not restore")
        data.gender = "Male"
        actor.bind_character(data)
        check(clothing.get_available_item_ids().is_empty() and not clothing.equip_item("white_tshirt"), "Male eligibility failed")
        data.gender = "Female"
        actor.bind_character(data)
        check(clothing.get_available_item_ids().size() == 325, "Female eligibility failed")
        var previous = clothing.export_selection()
        check(not clothing.equip_item("unapproved_test_garment"), "Unapproved garment enabled")
        check(previous == clothing.export_selection(), "Rejected equip changed selection")
        for young in ["child", "toddler", "infant", "newborn"]:
            actor.life_stage = young
            check(not clothing.is_eligible(), "Young age eligibility failed")
        actor.life_stage = stage
        if stage == "teen":
            var legacy = actor.get_node("TeenClothing")
            var old_id = legacy.Art.IDS[0]
            check(legacy.equip_item(old_id), "Legacy shirt failed")
            clothing.equip_item("white_tshirt")
            check(not legacy.layers.Torso.visible, "Duplicate legacy shirt")
            clothing.unequip_slot("shirt")
            check(legacy.layers.Torso.visible and legacy.shirt_id == old_id, "Legacy shirt did not restore")
            clothing.equip_item("white_tshirt")
            legacy.equip_item(old_id)
            check(not clothing.equipped.has("shirt"), "Legacy slot conflict")
            # Existing joints carry the exact assigned clothing part.
            clothing.equip_item("navy_long_sleeve")
            var layer = clothing.layers.shirt.UpperArmL
            var position = layer.position
            actor.joints.ShoulderL.rotation = 0.1
            check(layer.get_parent() == actor.joints.ShoulderL and layer.position == position, "Clothing detached from arm")
            actor.joints.ShoulderL.rotation = 0
        actor.free()
    check(cases == 19656, "Incomplete approved-fit coverage")
    for stage in Catalog.STAGES:
        var room = load("res://scenes/test_rooms/character_bases/" + stage + "_test_room.tscn").instantiate()
        root.add_child(room)
        check(room.actors.size() == 1, "Age room actor missing")
        check(room.buttons.has("FEMALE CLOTHING") and room.buttons.has("BACK TO MENU"), "Age room navigation missing")
        room.buttons["FEMALE CLOTHING"].pressed.emit()
        check(room.buttons.has("REMOVE SELECTED SLOT"), "Library controls missing")
        room.free()
    print("APPROVED_SPRITES: ", cases, " exact age/size/view/hood fits; ", failures.size(), " failures")
    quit(0 if failures.is_empty() else 1)
