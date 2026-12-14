extends SceneTree
const Catalog = preload("res://scripts/characters/male_clothing/male_catalog.gd")
const Art = preload("res://scripts/characters/male_clothing/male_fit_art.gd")
const Data = preload("res://scripts/data/character_data.gd")
var failures: Array = []
var cases := 0

func _initialize() -> void:
    call_deferred("run")

func check(condition: bool, description: String) -> void:
    if not condition:
        failures.append(description)
        push_error(description)

func run() -> void:
    check(Catalog.ids("outerwear").size() == 19, "Outerwear catalog does not contain nineteen garments")
    for stage in Catalog.STAGES:
        var actor = load("res://scenes/characters/foundation/" + stage + "_base.tscn").instantiate()
        root.add_child(actor)
        var data = Data.new()
        data.life_stage = stage
        data.gender = "Male"
        actor.bind_character(data)
        var clothing = actor.get_node("MaleClothing")
        var hair = actor.get_node("AgeHair")
        for outer_id in ["M21", "M31", "M36", "M44", "M45", "M46", "M48", "M49"]:
            var item = Catalog.get_item(outer_id)
            for shirt_id in ["", "white_long_sleeve_tee", "M03"]:
                clothing.unequip_slot("shirt")
                if not shirt_id.is_empty():
                    check(clothing.equip_item(shirt_id), "Could not equip shirt: " + shirt_id)
                check(clothing.equip_item(outer_id), "Could not equip outerwear: " + outer_id)
                check(clothing.equipped.get("shirt", "") == shirt_id, "Outerwear replaced the selected shirt")
                for back in [false, true]:
                    hair.set_back_view(back)
                    var art = Art.build(outer_id, stage, back, false)
                    check(not art.is_empty(), "Missing outerwear art: " + outer_id + stage)
                    if art.is_empty():
                        continue
                    var merged = Image.create(art.canvas.x, art.canvas.y, false, Image.FORMAT_RGBA8)
                    merged.fill(Color.TRANSPARENT)
                    for part in Art.PARTS:
                        var sprite: Sprite2D = clothing.layers.outerwear[part]
                        check(sprite.z_index > clothing.layers.shirt[part].z_index or part == "Hood", "Outerwear draws beneath shirt")
                        check(sprite.texture != null, "Outerwear part texture missing")
                        if sprite.texture != null:
                            var image: Image = sprite.texture.get_image()
                            merged.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
                    check(merged.get_data() == art.source.get_data(), "Outerwear pixels differ from approved sprite")
                    if not shirt_id.is_empty() and not back:
                        var under = Art.build(shirt_id, stage, false, false)
                        var shared_open_pixels := 0
                        for y in range(art.canvas.y):
                            for x in range(art.canvas.x):
                                if art.source.get_pixel(x, y).a == 0 and under.source.get_pixel(x, y).a > 0:
                                    shared_open_pixels += 1
                        check(shared_open_pixels > 0, "No transparent opening for shirt: " + outer_id + stage)
                    cases += 1
                var saved = clothing.export_selection()
                var restored = Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
                actor.bind_character(restored)
                data = restored
                check(clothing.export_selection() == saved, "Layered outfit did not survive save/load")
                clothing.unequip_slot("outerwear")
                check(clothing.equipped.get("shirt", "") == shirt_id, "Removing outerwear removed the shirt")
        actor.free()
    check(cases == 192, "Incomplete outerwear combination coverage")
    print("RESULT: ", cases, " layer combinations; ", failures.size(), " failures")
    quit(0 if failures.is_empty() else 1)
