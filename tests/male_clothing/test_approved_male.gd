extends SceneTree
const Catalog = preload("res://scripts/characters/male_clothing/male_catalog.gd")
const Art = preload("res://scripts/characters/male_clothing/male_fit_art.gd")
const FemaleArt = preload("res://scripts/characters/female_clothing/female_fit_art.gd")
const Data = preload("res://scripts/data/character_data.gd")
var failures: Array = []
var cases = 0
var female_cases = 0

func _initialize() -> void:
    call_deferred("run")
func check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)
        push_error(message)
func visible_equal(a: Image, b: Image) -> bool:
    if a.get_size() != b.get_size():
        return false
    for y in a.get_height():
        for x in a.get_width():
            var left = a.get_pixel(x, y)
            var right = b.get_pixel(x, y)
            if left.a != right.a or (left.a > 0 and left != right):
                return false
    return true
func snapshot(actor: Node) -> Dictionary:
    var result = {}
    for part in actor.parts:
        var sprite = actor.parts[part]
        result[part] = [sprite.texture.get_image().get_data(), sprite.position, sprite.scale, sprite.rotation, sprite.self_modulate]
    return result
func key_m(pressed: bool) -> void:
    var key = InputEventKey.new()
    key.keycode = KEY_M
    key.pressed = pressed
    Input.parse_input_event(key)
func run() -> void:
    check(Catalog.ids().size() == 269, "Expected 224 existing garments plus 45 approved shoes")
    check(Catalog.ids("shirt").size() == 124 and Catalog.ids("bottoms").size() == 81 and Catalog.ids("outerwear").size() == 19, "Wrong categories")
    for stage in Catalog.STAGES:
        var actor = load("res://scenes/characters/foundation/" + stage + "_base.tscn").instantiate()
        root.add_child(actor)
        var body = actor.get_node("BodyVariants")
        var hair = actor.get_node("AgeHair")
        var clothing = actor.get_node("MaleClothing")
        var female = actor.get_node("FemaleClothing")
        var data = Data.new()
        data.life_stage = stage
        data.gender = "Male"
        data.metadata = {"unrelated": 7}
        actor.bind_character(data)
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
                    var art = Art.build(id, stage, back, hood)
                    check(not art.is_empty(), "Missing fit: " + id + stage)
                    if art.is_empty():
                        continue
                    var merged = Image.create(art.canvas.x, art.canvas.y, false, Image.FORMAT_RGBA8)
                    merged.fill(Color.TRANSPARENT)
                    for part in Art.PARTS:
                        var sprite = clothing.layers[item.slot][part]
                        var original = actor.parts["Head" if part == "Hood" else part]
                        check(sprite.get_parent() == original.get_parent(), "Wrong joint: " + part)
                        check(sprite.global_position == actor.global_position + art.origin, "Wrong origin: " + stage + part)
                        check(sprite.scale == Vector2.ONE and sprite.self_modulate == Color.WHITE, "Scale/color changed")
                        var im: Image = sprite.texture.get_image()
                        merged.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
                    check(visible_equal(merged, art.source), "Approved pixels changed: " + id + stage + art.view)
                    # Legacy PNGs store white RGB beneath zero alpha, while the
                    # new approved footwear stores black. Invisible RGB is not art.
                    var record = item.fits[stage][art.view]
                    var approved_image = Image.load_from_file(record.path)
                    approved_image.convert(Image.FORMAT_RGBA8)
                    check(visible_equal(art.source, approved_image) and FileAccess.get_sha256(record.path) == record.sha256, "Importer changed approved pixels or source PNG bytes")
                    check(snapshot(actor) == before, "Original body changed")
                    check(body.export_body_traits() == traits, "Proportions changed")
                    if hood:
                        check(not hair.front.visible and not hair.back.visible, "Hair visible through hood")
                    cases += 1
            var expected = clothing.export_selection()
            data = Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
            actor.bind_character(data)
            check(clothing.export_selection() == expected and data.metadata.unrelated == 7, "Save/load failed")
        clothing.equip_item("white_hoodie")
        clothing.equip_item("dark_blue_flared_jeans")
        clothing.set_hood_up(true)
        var outfit = clothing.export_selection()
        data = Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
        actor.bind_character(data)
        check(clothing.export_selection() == outfit, "Outfit/hood save failed")
        check(not clothing.equip_item("unknown"), "Invalid ID accepted")
        check(female.get_available_item_ids().is_empty(), "Female items available on male")
        data.gender = "Female"
        actor.bind_character(data)
        check(not clothing.equip_item("black_crew_tshirt") and clothing.get_available_item_ids().is_empty(), "Male items available on female")
        for slot in clothing.layers:
            for sprite in clothing.layers[slot].values():
                check(not sprite.visible, "Male clothing visible on female")
        check(female.get_available_item_ids().size() == 325, "Female catalog changed")
        # Existing female dress construction and pixel fidelity remain intact.
        for size in ["Flat", "A", "B", "C", "D", "DD", "F+"]:
            body.set_body_size(size)
            for id in female.Catalog.ids("dress"):
                for slot in female.Catalog.SLOTS:
                    female.unequip_slot(slot)
                check(female.equip_item(id), "Female equip failed")
                var item = female.Catalog.get_item(id)
                for hood in ([false, true] if item.hooded else [false]):
                    if item.hooded:
                        female.set_hood_up(hood)
                    for back in [false, true]:
                        hair.set_back_view(back)
                        var art = FemaleArt.build(id, stage, size, back, hood)
                        var merged = Image.create(art.canvas.x, art.canvas.y, false, Image.FORMAT_RGBA8)
                        merged.fill(Color.TRANSPARENT)
                        for part in FemaleArt.PARTS:
                            var sprite = female.layers.dress[part]
                            check(sprite.global_position == actor.global_position + art.origin, "Female alignment changed")
                            var im: Image = sprite.texture.get_image()
                            merged.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
                        check(visible_equal(merged, art.source), "Female visible pixels changed: " + id + " " + stage + " " + size + " " + art.view)
                        female_cases += 1
        data.gender = "Male"
        actor.bind_character(data)
        for young in ["child", "toddler", "baby", "infant", "newborn"]:
            data.life_stage = young
            check(not clothing.is_eligible(), "Young data age accepted")
        data.life_stage = stage
        for young in ["child", "toddler", "baby"]:
            actor.life_stage = young
            check(not clothing.is_eligible(), "Young body accepted")
        actor.life_stage = stage
        if stage == "teen":
            hair.set_hair_gender("Boy")
            var legacy = actor.get_node("TeenClothing")
            clothing.unequip_slot("outerwear")
            check(legacy.equip_item(legacy.BoyArt.IDS[0]), "Legacy shirt blocked")
            check(not clothing.equipped.has("shirt"), "Legacy/new shirt overlap")
            clothing.equip_item("black_crew_tshirt")
            check(not legacy.layers.Torso.visible, "Legacy shirt still visible")
            clothing.unequip_slot("shirt")
            check(legacy.layers.Torso.visible, "Legacy shirt failed to restore")
        actor.free()
        print("EXACT MALE / FEMALE COMPATIBILITY: ", stage)
    check(cases == 2344 and female_cases == 3024, "Incomplete fit coverage")
    for stage in Catalog.STAGES:
        var room = load("res://scenes/test_rooms/character_bases/" + stage + "_test_room.tscn").instantiate()
        root.add_child(room)
        await process_frame
        var actor = room.actors[0]
        var clothing = actor.get_node("MaleClothing")
        var ui = room.get_node("TesterUI/Root")
        var panel = ui.get_node("MaleClothingLibrary")
        var library = panel.get_meta("controller")
        room.buttons["FEMALE CLOTHING"].pressed.emit()
        key_m(true)
        await process_frame
        check(panel.visible and not ui.get_node("FemaleClothingLibrary").visible, "M did not switch library: " + stage)
        check(actor.get_node("AgeHair").hair_gender == "Boy", "M did not select Boy")
        check(library.item_ids().size() == 269, "Missing menu designs")
        for pair in [["MALE TOPS", 100], ["MALE HOODIES", 24], ["MALE PANTS", 47], ["MALE SHORTS", 34], ["MALE OUTERWEAR", 19], ["MALE SHOES", 45]]:
            room.buttons[pair[0]].pressed.emit()
            check(library.list.get_child_count() == pair[1], "Wrong menu count")
            for i in range(pair[1]):
                var button = library.list.get_child(i)
                var label = button.text.trim_prefix("[WORN] ")
                button.pressed.emit()
                check(library.list.get_child(i).text == "[WORN] " + label, "Click failed: " + label)
        room.buttons["MALE HOODIES"].pressed.emit()
        library.list.get_child(0).pressed.emit()
        room.buttons["MALE HOOD UP / DOWN"].pressed.emit()
        check(clothing.hood_up, "Menu hood toggle failed")
        room.buttons["MALE BACK"].pressed.emit()
        check(actor.get_node("AgeHair").back_view, "Menu back failed")
        room.buttons["MALE FRONT"].pressed.emit()
        check(not actor.get_node("AgeHair").back_view, "Menu front failed")
        key_m(false)
        await process_frame
        key_m(true)
        await process_frame
        check(not panel.visible, "M did not close library")
        key_m(false)
        await process_frame
        room.buttons["FEMALE CLOTHING"].pressed.emit()
        check(actor.get_node("FemaleClothing").get_available_item_ids().size() == 325, "Female library lost")
        check(clothing.get_available_item_ids().is_empty(), "Male items leaked into female menu")
        for slot in clothing.layers:
            for sprite in clothing.layers[slot].values():
                check(not sprite.visible, "Male garment visible after Girl switch")
        room.free()
        print("M KEY / 269 MENU ITEMS / HOODS: ", stage)
    print("RESULT: ", cases, " male variants; ", female_cases, " female variants; ", failures.size(), " failures")
    quit(0 if failures.is_empty() else 1)
