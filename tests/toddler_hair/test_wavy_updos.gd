extends SceneTree
const Updos = preload("res://scripts/characters/toddler_straight_updos.gd")
const Wavy = preload("res://scripts/characters/toddler_wavy_updos.gd")
const State = preload("res://scripts/persistence/gameplay_state.gd")
var checks := 0
var actor: Node

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, message: String) -> void:
    if not ok:
        push_error(message)
        quit(1)
        assert(ok, message)
    checks += 1

func exact(sprite: Sprite2D, path: String) -> void:
    var source := Image.new()
    check(source.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, "source loads: " + path)
    var actual := sprite.texture.get_image()
    source.convert(Image.FORMAT_RGBA8)
    actual.convert(Image.FORMAT_RGBA8)
    var same := actual.get_size() == source.get_size()
    if same:
        for y in source.get_height():
            for x in source.get_width():
                var a := actual.get_pixel(x, y)
                var b := source.get_pixel(x, y)
                if a.a != b.a or (b.a > 0 and a != b):
                    same = false
    check(same, "exact approved visible pixels: " + path)
    check(sprite.scale == Vector2.ONE and sprite.centered, "native scale and centering")
    check(sprite.position == Vector2(0, -11.5), "original registration")

func run() -> void:
    var scene := Node2D.new()
    root.add_child(scene)
    current_scene = scene
    actor = load("res://scenes/player_character.tscn").instantiate()
    actor.sync_age_with_time_manager = false
    actor.movement_enabled = false
    scene.add_child(actor)
    await process_frame
    var face: Texture2D = actor.human_head.texture
    var face_scale: Vector2 = actor.human_head.scale
    for race in ["Human", "Elf"]:
        actor.set_species(race)
        var start: int = actor.HUMAN_UPDO_HAIR_START_INDEX if race == "Human" else actor.ELF_UPDO_HAIR_START_INDEX
        for n in range(1, 11):
            if race == "Human": actor.set_human_hair_style(start + 10 + n - 1)
            else: actor.set_elf_hair_style(start + 10 + n - 1)
            for color in ["Black", "Blond", "Strawberry Blond", "Dark Brown", "Light Brown", "Ginger"]:
                actor.set_hair_color(color)
                var layers := Updos.sprites(actor, race)
                var front: Sprite2D = actor.human_hair_tie_front if race == "Human" else actor.elf_hair_tie_front
                var back: Sprite2D = actor.human_hair_tie_back_view if race == "Human" else actor.elf_hair_tie_back_view
                for choice in Updos.OPTIONS:
                    check(Updos.equip(actor, choice), "select wavy fastening")
                    var folder := "%s/%s/%02d/%s/%s" % [Wavy.ROOT, race, n, color.replace(" ", "-"), choice]
                    for i in 3:
                        exact(layers[i], "%s/%s.png" % [folder, ["front", "rear", "back"][i]])
                        check(layers[i].get_instance_shader_parameter("hair_precolored") == true, "approved palette bypasses legacy tint")
                    exact(front, folder + "/tie_front.png")
                    exact(back, folder + "/tie_back.png")
                    check(front.texture.get_image().get_used_rect().has_area() == (n not in [4,5,6,10]), "reviewed FRONT fastening visibility")
                    actor.set_human_hair_back_view_enabled(false)
                    actor.set_elf_hair_back_view_enabled(false)
                    check(front.visible and not back.visible, "front fastening follows front view")
                    check(layers[1].visible and not layers[2].visible, "rear hair follows front view")
                    if race == "Elf" and n == 6:
                        check(layers[1].texture.get_image().get_pixel(21,50).a > 0, "Elf06 central bun restored below FRONT head")
                        check(layers[1].z_index < actor.elf_head.z_index, "rear hair stays behind original pointed ears and face")
                    actor.set_human_hair_back_view_enabled(true)
                    actor.set_elf_hair_back_view_enabled(true)
                    check(back.visible and not front.visible, "back fastening follows back view")
                check(actor.human_head.texture == face and actor.human_head.scale == face_scale, "face unchanged")
        # Existing hats still resolve these replaced style slots.
        var hats: Node = actor.get_node("ApprovedHats")
        check(not hats._record_key().is_empty(), "existing hat source mapping")
        check(hats.equip("hat05"), "existing hat remains available")
        hats.refresh()
        check(not Updos.sprites(actor, race)[0].visible, "hat hides approved hair")
        hats.equip("")
        if race == "Human": actor.set_human_hair_style(start + 30)
        else: actor.set_elf_hair_style(start + 30)
        check(Updos.active_key(actor, race) == "%s_coily_01" % race, "Coily selection has its own key")
        check(Updos.active_choice(actor, race) == "acc02", "Coily starts with the approved navy ribbon")
        check(Updos.sprites(actor, race)[0].get_instance_shader_parameter("hair_texture_padding") == 0.0, "Coily uses unpadded native art")
        if race == "Human": actor.set_human_hair_style(20)
        else: actor.set_elf_hair_style(20)
        check(Updos.active_number(actor, race) == 0, "legacy hair is outside the updos")
        check(Updos.sprites(actor, race)[0].get_instance_shader_parameter("hair_precolored") == false, "legacy shader restored")
    actor.set_hair_gender("Boy")
    check(not Updos.equip(actor, "acc06"), "boys unchanged")
    actor.set_hair_gender("Girl")
    actor.set_species("Elf")
    actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 18)
    check(Updos.equip(actor, "acc07"), "latest Elf09 tie option")
    check(actor.elf_hair_tie_front.texture.get_image().get_used_rect().has_area(), "Elf09 FRONT wrap exists")
    var saved: Dictionary = State.new().appearance(actor)
    check(Updos.valid_choices(saved.toddler_updo_fastenings), "save stores all per-style choices")
    var file := FileAccess.open("user://toddler_updo_test.json", FileAccess.WRITE)
    file.store_string(JSON.stringify(saved))
    file.close()
    var restored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://toddler_updo_test.json"))
    actor.toddler_updo_fastenings = restored.toddler_updo_fastenings
    actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 18)
    exact(actor.elf_hair_tie_front, Wavy.ROOT + "/Elf/09/Ginger/acc07/tie_front.png")
    check(not Updos.valid_choices({"Elf_wavy_09": "invented"}), "reject invalid save option")
    var ui: Node = actor.get_node("ToddlerHairTies")
    await process_frame
    check(ui.selector.visible and ui.selector.item_count == 3, "game selector offers all three options")
    ui.selector.item_selected.emit(2)
    check(actor.toddler_updo_fastenings.Elf_wavy_09 == "acc02", "game menu equips ribbon")
    print("PASS toddler wavy updos: ", checks, " checks; 20 styles, 6 colors, 3 fastening options")
    scene.queue_free()
    await process_frame
    quit(0)
