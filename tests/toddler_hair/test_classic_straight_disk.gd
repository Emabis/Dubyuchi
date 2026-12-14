extends SceneTree
const Hair = preload("res://scripts/characters/toddler_classic_straight.gd")
const State = preload("res://scripts/persistence/gameplay_state.gd")
var loader := preload("res://tests/toddler_hair/native_png_loader.gd").new()
func _initialize() -> void:
    ResourceLoader.add_resource_format_loader(loader,true)
    call_deferred("run")
func run() -> void:
    var scene := Node2D.new()
    root.add_child(scene)
    current_scene = scene
    var actor: Node = load("res://scenes/player_character.tscn").instantiate()
    actor.sync_age_with_time_manager = false
    actor.movement_enabled = false
    scene.add_child(actor)
    actor.set_physics_process(false)
    var writer := OS.get_cmdline_user_args().is_empty() or OS.get_cmdline_user_args()[0]=="writer"
    var file := "user://dubyuchi_classic_straight_appearance_test.json"
    if writer:
        var rows: Array = []
        var styles: Array = Hair.manifest().styles
        for i in styles.size():
            var style: Dictionary = styles[i]
            actor.set_hair_gender(style.gender)
            actor.set_species(style.race)
            actor.set_hair_color(Hair.manifest().colors[i%6])
            if style.race == "Human": actor.set_human_hair_style(int(style.index))
            else: actor.set_elf_hair_style(int(style.index))
            rows.append({"id":style.id,"appearance":State.new().appearance(actor)})
        var out := FileAccess.open(file,FileAccess.WRITE)
        out.store_string(JSON.stringify(rows))
        out.close()
        print("PASS Classic and Straight appearance disk writer: 67 styles")
    else:
        var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(file))
        assert(rows.size()==67)
        for row: Dictionary in rows:
            var look: Dictionary = row.appearance
            actor.set_hair_gender(look.hair_gender)
            actor.apply_skin_tone(Color(look.skin_rgba[0],look.skin_rgba[1],look.skin_rgba[2],look.skin_rgba[3]))
            actor.set_hair_color(look.hair_color_name)
            actor.set_human_hair_style(int(look.human_hair_style_index))
            actor.set_elf_hair_style(int(look.elf_hair_style_index))
            actor.set_species(look.species)
            assert(Hair.record(actor,look.species).id==row.id)
            var source: Sprite2D = actor.elf_hair_front if look.species=="Elf" else actor.human_hair_front
            assert(source.texture.resource_path=="%s/%s/%s/front.png" % [Hair.ROOT,row.id,str(look.hair_color_name).replace(" ","-")])
            var restored: Dictionary = State.new().appearance(actor)
            for key in ["hair_gender","species","hair_color_name","human_hair_style_index","elf_hair_style_index"]:
                assert(restored[key]==look[key])
        print("PASS Classic and Straight appearance disk reopen: 67 existing style/color references")
    scene.queue_free()
    await process_frame
    quit(0)
