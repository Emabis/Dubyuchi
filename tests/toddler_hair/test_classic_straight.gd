extends SceneTree
const Hair = preload("res://scripts/characters/toddler_classic_straight.gd")
const Updos = preload("res://scripts/characters/toddler_straight_updos.gd")
const State = preload("res://scripts/persistence/gameplay_state.gd")
var source_loader := preload("res://tests/toddler_hair/native_png_loader.gd").new()
var checks := 0
var actor: Node
func _initialize() -> void:
    ResourceLoader.add_resource_format_loader(source_loader, true)
    call_deferred("run")
func check(ok: bool, message: String) -> void:
    if not ok:
        push_error(message)
        quit(1)
        assert(ok, message)
    checks += 1
func exact(sprite: Sprite2D, path: String) -> void:
    check(sprite.texture is CompressedTexture2D, "native Godot texture import")
    var source := Image.new()
    check(source.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, "source PNG loads")
    var actual := sprite.texture.get_image()
    source.convert(Image.FORMAT_RGBA8)
    actual.convert(Image.FORMAT_RGBA8)
    var same := actual.get_size() == source.get_size()
    if same:
        for y in source.get_height():
            for x in source.get_width():
                var a := actual.get_pixel(x,y)
                var b := source.get_pixel(x,y)
                if a.a != b.a or (b.a > 0 and a != b): same = false
    check(same, "exact approved hair pixels: " + path)
    check(sprite.scale == Vector2.ONE and sprite.centered, "native pixel scale")
    check(sprite.position == Vector2(0,-11.5), "original registration")
    check(sprite.get_instance_shader_parameter("hair_precolored") == true, "approved palette retained")
func select(style: Dictionary) -> void:
    actor.set_hair_gender(style.gender)
    actor.set_species(style.race)
    if style.race == "Human": actor.set_human_hair_style(int(style.index))
    else: actor.set_elf_hair_style(int(style.index))
func run() -> void:
    var scene := Node2D.new()
    root.add_child(scene)
    current_scene = scene
    actor = load("res://scenes/player_character.tscn").instantiate()
    actor.sync_age_with_time_manager = false
    actor.movement_enabled = false
    scene.add_child(actor)
    actor.set_physics_process(false)
    await process_frame
    var face: Texture2D = actor.human_head.texture
    var elf_face: Texture2D = actor.elf_head.texture
    var rows: Array = Hair.manifest().styles
    check(rows.size() == 67, "67 approved Classic and Straight styles")
    for style: Dictionary in rows:
        select(style)
        check(Hair.record(actor, style.race).id == style.id, "correct existing style slot")
        for color: String in Hair.manifest().colors:
            actor.set_hair_color(color)
            var folder := "%s/%s/%s" % [Hair.ROOT, style.id, color.replace(" ", "-")]
            var layers := Updos.sprites(actor, style.race)
            for i in 3:
                exact(layers[i], "%s/%s.png" % [folder,["front","rear","back"][i]])
            actor.set_human_hair_back_view_enabled(false)
            actor.set_elf_hair_back_view_enabled(false)
            check(layers[0].visible and layers[1].visible and not layers[2].visible, "correct FRONT layering")
            var tie: Sprite2D = actor.elf_hair_tie_front if style.race == "Elf" else actor.human_hair_tie_front
            check(tie.texture == null, "no invented regular hair fastening")
            actor._apply_hood_hair_visibility(true)
            check(not layers[1].visible and layers[0].visible, "hood hides rear mass and retains selected bangs")
            actor._apply_hood_hair_visibility(false)
            actor.set_human_hair_back_view_enabled(true)
            actor.set_elf_hair_back_view_enabled(true)
            check(layers[2].visible and not layers[0].visible and not layers[1].visible, "correct BACK view")
            check(actor.human_head.texture == face and actor.elf_head.texture == elf_face, "original head and pointed ears unchanged")
        var hats: Node = actor.get_node("ApprovedHats")
        check(not hats._record_key().is_empty(), "existing hat style mapping: " + style.id)
        check(hats.equip("hat05"), "hat still available: " + style.id)
        hats.refresh()
        check(not Updos.sprites(actor, style.race)[0].visible, "hat hides approved hair")
        hats.equip("")
        # Existing persistence fields keep the same approved style indices.
        var saved: Dictionary = State.new().appearance(actor)
        check(saved.hair_gender == style.gender and saved.species == style.race, "save gender and race")
        check(int(saved.elf_hair_style_index if style.race == "Elf" else saved.human_hair_style_index) == int(style.index), "save approved style index")
    for gender in ["Girl","Boy"]:
        actor.set_hair_gender(gender)
        for race in ["Human","Elf"]:
            actor.set_species(race)
            if race == "Human": actor.set_human_hair_style(11 if gender == "Girl" else 20)
            else: actor.set_elf_hair_style(19 if gender == "Girl" else 20)
            check(Hair.record(actor,race).is_empty(), "unrelated style excluded")
            check(Updos.sprites(actor,race)[0].get_instance_shader_parameter("hair_precolored") == false, "legacy style palette restored")
    actor.set_hair_gender("Girl")
    actor.set_species("Elf")
    actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 15)
    check(actor.elf_hair_front.texture.resource_path.begins_with("res://assets/hair/approved_toddler_wavy_updos/"), "approved updo Elf06 retained")
    check(actor.elf_hair_rear.texture.get_image().get_pixel(21,50).a > 0, "approved Elf06 rear bun retained")
    print("PASS Classic and Straight integration: ",checks," checks; 67 styles × 6 colors; native imports, head/ears, FRONT/BACK, hood, hats and saved slots")
    scene.queue_free()
    await process_frame
    quit(0)
