extends SceneTree
## Exact approved footwear on the original male joints, separate from the outfit.
const Catalog = preload("res://scripts/characters/male_clothing/male_catalog.gd")
const Art = preload("res://scripts/characters/male_clothing/male_fit_art.gd")
const Data = preload("res://scripts/data/character_data.gd")
var failures: Array = []
var fits: int = 0
var skin_cases: int = 0
var outfit_cases: int = 0

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)
        push_error(message)

func snapshot(actor: Node) -> Dictionary:
    var result = {}
    for part in actor.parts:
        var sprite: Sprite2D = actor.parts[part]
        result[part] = [sprite.texture.get_image().get_data(), sprite.position, sprite.scale, sprite.rotation, sprite.self_modulate]
    return result

func run() -> void:
    check(Catalog.ids().size() == 269, "Expected 224 existing garments and 45 approved shoes")
    check(Catalog.ids("footwear").size() == 45, "Male shoe count differs from approved collection")
    for stage in Catalog.STAGES:
        var actor = load("res://scenes/characters/foundation/" + stage + "_base.tscn").instantiate()
        root.add_child(actor)
        var data = Data.new()
        data.life_stage = stage
        data.gender = "Male"
        data.metadata = {"unrelated": 7}
        actor.bind_character(data)
        var clothing = actor.get_node("MaleClothing")
        var hair = actor.get_node("AgeHair")
        var body = actor.get_node("BodyVariants")
        clothing.equip_item("white_long_sleeve_tee")
        clothing.equip_item("charcoal_shorts")
        clothing.equip_item("M49")
        for id in Catalog.ids("footwear"):
            var before = snapshot(actor)
            var traits = body.export_body_traits()
            var outfit = clothing.get_equipped_items()
            check(clothing.equip_item(id), "Cannot equip " + id + " " + stage)
            check(clothing.equipped.get("shirt", "") == outfit.get("shirt", "") and clothing.equipped.get("bottoms", "") == outfit.get("bottoms", "") and clothing.equipped.get("outerwear", "") == outfit.get("outerwear", ""), "Footwear replaced an outfit slot")
            check(snapshot(actor) == before and body.export_body_traits() == traits, "Shoe equip changed original body")
            for back in [false, true]:
                hair.set_back_view(back)
                before = snapshot(actor)
                var art = Art.build(id, stage, back, false)
                check(not art.is_empty(), "Missing shoe fit: " + id + stage)
                if art.is_empty():
                    continue
                var merged = Image.create(art.canvas.x, art.canvas.y, false, Image.FORMAT_RGBA8)
                merged.fill(Color(0, 0, 0, 0))
                for part in Art.PARTS:
                    var sprite: Sprite2D = clothing.layers.footwear[part]
                    var original: Sprite2D = actor.parts["Head" if part == "Hood" else part]
                    check(sprite.get_parent() == original.get_parent(), "Shoe attached to wrong original joint")
                    check(sprite.global_position == actor.global_position + art.origin, "Shoe origin shifted")
                    check(sprite.scale == Vector2.ONE and sprite.self_modulate == Color.WHITE, "Shoe pixels resized or skin-tinted")
                    if part != "Hood":
                        check(sprite.z_index < clothing.layers.bottoms[part].z_index, "Shoe shaft draws over trouser hem")
                    merged.blend_rect(sprite.texture.get_image(), Rect2i(Vector2i.ZERO, art.canvas), Vector2i.ZERO)
                check(merged.get_data() == art.source.get_data(), "Joint partition changed approved shoe pixels")
                check(art.source.get_data().hex_encode().sha256_text() == Catalog.get_item(id).fits[stage][art.view].pixel_sha256, "Importer changed approved PNG pixel data")
                check(snapshot(actor) == before, "Shoe refresh changed original body")
                for part in ["Neck", "Torso", "UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR", "Hood"]:
                    check(art.images[part].is_invisible(), "Footwear assigned outside leg/foot joints")
                for color in actor.SKIN_TONES:
                    actor.apply_skin_tone(color)
                    for part in Art.PARTS:
                        check(clothing.layers.footwear[part].self_modulate == Color.WHITE, "Skin setting tinted shoe layer")
                    check(Art.build(id, stage, back, false).source.get_data() == art.source.get_data(), "Skin setting altered exact shoe pixels")
                    skin_cases += 1
                fits += 1
            var saved = clothing.export_selection()
            data = Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
            actor.bind_character(data)
            check(clothing.export_selection() == saved and data.metadata.unrelated == 7, "Footwear save/load dropped outfit data")
        clothing.unequip_slot("outerwear")
        for bottom_id in ["charcoal_shorts", "dark_blue_baggy_jeans", "cream_wide_trousers", "gray_baggy_sweatpants"]:
            clothing.equip_item(bottom_id)
            for id in Catalog.ids("footwear"):
                clothing.equip_item(id)
                check(clothing.equipped.bottoms == bottom_id and clothing.equipped.shirt == "white_long_sleeve_tee", "Outfit combination changed selected garments")
                outfit_cases += 1
        clothing.equip_item("white_hoodie")
        clothing.set_hood_up(true)
        check(clothing.equip_item("M-SHOE-003") and clothing.hood_up, "Shoe selection changed approved hood state")
        clothing.unequip_slot("footwear")
        check(not clothing.equipped.has("footwear") and clothing.equipped.has("shirt") and clothing.equipped.has("bottoms"), "Removing footwear removed the outfit")
        data.gender = "Female"
        actor.bind_character(data)
        check(not clothing.equip_item("M-SHOE-001") and clothing.get_available_item_ids("footwear").is_empty(), "Male shoes available on female character")
        for sprite in clothing.layers.footwear.values():
            check(not sprite.visible, "Male shoes still visible on female character")
        actor.free()
    check(fits == 360 and skin_cases == 2160 and outfit_cases == 720, "Incomplete age/view/skin/outfit coverage")
    for stage in Catalog.STAGES:
        var room = load("res://scenes/test_rooms/character_bases/" + stage + "_test_room.tscn").instantiate()
        root.add_child(room)
        await process_frame
        room.buttons["MALE CLOTHING"].pressed.emit()
        room.buttons["MALE SHOES"].pressed.emit()
        var panel = room.get_node("TesterUI/Root/MaleClothingLibrary")
        var browser = panel.get_meta("controller")
        check(panel.visible and browser.title.text == "MALE LIBRARY · 269", "Male wardrobe count or access wrong")
        check(browser.selected_slot() == "footwear" and browser.list.get_child_count() == 45, "Male shoes menu incomplete")
        check(browser.footwear_filter.visible and browser.footwear_filter.item_count == 7 and not browser.hood_button.visible, "Shoe category controls missing")
        for index in range(1, 7):
            browser.footwear_filter.select(index)
            browser.footwear_filter.item_selected.emit(index)
            check(browser.list.get_child_count() == [14, 7, 9, 6, 5, 4][index - 1], "Shoe category quantity incorrect")
            browser.list.get_child(0).pressed.emit()
            check(browser.clothing.equipped.has("footwear"), "Shoe button did not equip footwear")
        browser.remove_button.pressed.emit()
        check(not browser.clothing.equipped.has("footwear"), "Remove shoe button failed")
        room.free()
    print("MALE FOOTWEAR: ", fits, " exact fits; ", skin_cases, " skin/view combinations; ", outfit_cases, " outfits; ", failures.size(), " failures")
    quit(0 if failures.is_empty() else 1)
