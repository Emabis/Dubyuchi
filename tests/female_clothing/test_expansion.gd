extends SceneTree

const Catalog = preload("res://scripts/characters/female_clothing/female_catalog.gd")
const Data = preload("res://scripts/data/character_data.gd")
var failures = 0

func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failures += 1

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    var count = 0
    for id in Catalog.ids():
        var item = Catalog.get_item(id)
        for stage in item.fits:
            for size in item.fits[stage]:
                for view in item.fits[stage][size]:
                    var fit = item.fits[stage][size][view]
                    if "/approved_expansion/" not in fit.path:
                        continue
                    var texture = load(fit.path)
                    check(texture != null, fit.path)
                    if texture:
                        var img: Image = texture.get_image()
                        img.convert(Image.FORMAT_RGBA8)
                        check(img.get_data().hex_encode().sha256_text() == fit.pixel_sha256, fit.path)
                    count += 1
    check(count == 12544, "Approved sprite count")
    for stage in Catalog.STAGES:
        var actor = load("res://scenes/characters/foundation/" + stage + "_base.tscn").instantiate()
        root.add_child(actor)
        var data = Data.new()
        data.life_stage = stage
        data.gender = "Female"
        actor.bind_character(data)
        var controller = actor.get_node("FemaleClothing")
        var hair = actor.get_node("AgeHair")
        var arms = {}
        for part in ["UpperArmL","LowerArmL","UpperArmR","LowerArmR"]:
            arms[part] = actor.parts[part].texture
        for item_id in ["gothwear_01","gothwear_05","cleanwear_part_three_10","cleanwear_part_two_17"]:
            check(controller.equip_item(item_id), "Equip " + item_id)
            for back in [false,true]:
                hair.set_back_view(back)
                if item_id == "cleanwear_part_three_10":
                    var name = "UpperArmR" if back else "UpperArmL"
                    check(actor.parts[name].offset == Vector2(-8,-8), "Approved arm registration")
                    check(actor.parts[name].texture != arms[name], "Approved arm selected")
                if Catalog.get_item(item_id).hooded:
                    for up in [false,true]:
                        check(controller.set_hood_up(up), "Hood switch")
                        check(controller.layers[Catalog.get_item(item_id).slot]["Torso"].texture != null, "Hood texture")
            var selection = controller.export_selection()
            var restored = Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
            actor.bind_character(restored)
            data = restored
            check(selection == controller.export_selection(), "Saved selection")
            controller.unequip_slot(Catalog.get_item(item_id).slot)
            for part in arms:
                check(actor.parts[part].texture == arms[part] and actor.parts[part].offset == Vector2.ZERO, "Restore " + part)
        data.gender = "Male"
        check(not controller.equip_item("cleanwear_part_two_17"), "Female wardrobe eligibility")
        actor.free()
    print("EXPANSION CHECK: ", count, " imports, four age scenes, ", failures, " failures")
    quit(0 if failures == 0 else 1)
