extends SceneTree
## Run after importing: godot --headless --path . --script res://tests/female_clothing/test_female_footwear.gd
const Catalog = preload("res://scripts/characters/female_clothing/female_catalog.gd")
const Art = preload("res://scripts/characters/female_clothing/female_fit_art.gd")
const Bodies = preload("res://scripts/characters/body_variants/body_variant_art.gd")
const Data = preload("res://scripts/data/character_data.gd")
var failures: Array = []
var cases: int = 0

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
    check(Catalog.ids().size() == 325, "Expected 270 existing garments plus 55 shoes")
    check(Catalog.ids("footwear").size() == 55, "Footwear catalog incomplete")
    for stage in Catalog.STAGES:
        var actor = load("res://scenes/characters/foundation/" + stage + "_base.tscn").instantiate()
        root.add_child(actor)
        var clothing = actor.get_node("FemaleClothing")
        var body = actor.get_node("BodyVariants")
        var hair = actor.get_node("AgeHair")
        var data = Data.new()
        data.life_stage = stage
        data.gender = "Female"
        data.metadata = {"unrelated": 7}
        actor.bind_character(data)
        check(clothing.equip_item("cleanwear_part_one_02"), "Could not select existing shirt")
        check(clothing.equip_item("black_drawstring_shorts"), "Could not select existing bottoms")
        for size in Bodies.SIZES:
            body.set_body_size(size)
            for id in Catalog.ids("footwear"):
                var outfit = clothing.get_equipped_items()
                check(clothing.equip_item(id), "Shoe equip failed: " + id + stage)
                check(clothing.equipped.get("shirt", "") == outfit.get("shirt", "") and clothing.equipped.get("bottoms", "") == outfit.get("bottoms", ""), "Shoes replaced the outfit")
                for back in [false, true]:
                    hair.set_back_view(back)
                    var before = snapshot(actor)
                    var art = Art.build(id, stage, size, back, false)
                    check(not art.is_empty(), "Missing footwear fit: " + id + stage)
                    if art.is_empty():
                        continue
                    var merged = Image.create(art.canvas.x, art.canvas.y, false, Image.FORMAT_RGBA8)
                    merged.fill(Color.TRANSPARENT)
                    for part in Art.PARTS:
                        var sprite: Sprite2D = clothing.layers.footwear[part]
                        var original: Sprite2D = actor.parts["Head" if part == "Hood" else part]
                        check(sprite.get_parent() == original.get_parent(), "Shoe part on wrong joint: " + part)
                        check(sprite.global_position == actor.global_position + art.origin, "Shoe origin changed")
                        check(sprite.scale == Vector2.ONE and sprite.self_modulate == Color.WHITE, "Shoe art resized or tinted")
                        if part != "Hood":
                            check(sprite.z_index < clothing.layers.bottoms[part].z_index and sprite.z_index < clothing.layers.dress[part].z_index, "Shoes draw over hems")
                        merged.blend_rect(sprite.texture.get_image(), Rect2i(Vector2i.ZERO, art.canvas), Vector2i.ZERO)
                    check(merged.get_data() == art.source.get_data(), "Shoe pixels changed during joint partition")
                    check(art.source.get_data().hex_encode().sha256_text() == Catalog.get_item(id).fits[stage][size][art.view].pixel_sha256, "Import changed approved shoe pixels")
                    check(snapshot(actor) == before, "Shoe selection changed original body parts")
                    cases += 1
                var saved = clothing.export_selection()
                data = Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
                actor.bind_character(data)
                check(clothing.export_selection() == saved and data.metadata.unrelated == 7, "Footwear save/load lost outfit data")
        for id in ["F-SHOE-017", "F-SHOE-041", "F-SHOE-042", "F-SHOE-051"]:
            clothing.equip_item(id)
            for color in actor.SKIN_TONES:
                actor.apply_skin_tone(color)
                var art = Art.build(id, stage, "B", hair.back_view, false)
                check(art.source.get_data().hex_encode().sha256_text() == Catalog.get_item(id).fits[stage].B[art.view].pixel_sha256, "Skin color altered shoe art")
        var selected_shoe = clothing.equipped.get("footwear", "")
        for dress_id in ["white_puff_sleeve_dress", "black_wrap_belt_jumpsuit"]:
            check(clothing.equip_item(dress_id), "Dress equip failed")
            check(clothing.equipped.get("footwear", "") == selected_shoe, "Dress replaced footwear")
            clothing.unequip_slot("dress")
        clothing.unequip_slot("footwear")
        check(not clothing.equipped.has("footwear"), "Remove footwear failed")
        data.gender = "Male"
        actor.bind_character(data)
        check(not clothing.equip_item("F-SHOE-001"), "Female shoes offered on male character")
        actor.free()
    check(cases == 3080, "Incomplete four-age / seven-size / two-view footwear coverage")
    for stage in Catalog.STAGES:
        var room = load("res://scenes/test_rooms/character_bases/" + stage + "_test_room.tscn").instantiate()
        root.add_child(room)
        room.buttons["FEMALE CLOTHING"].pressed.emit()
        check(room.buttons.has("FOOTWEAR"), "Footwear tab missing")
        room.buttons["FOOTWEAR"].pressed.emit()
        var filter = room.get_node("TesterUI/Root/FemaleClothingLibrary").find_child("FootwearCategory", true, false)
        check(filter != null and filter.visible and filter.item_count == 7, "Six-category shoe filter missing")
        room.free()
    print("FEMALE FOOTWEAR: ", cases, " fits; ", failures.size(), " failures")
    quit(0 if failures.is_empty() else 1)
