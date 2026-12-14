extends SceneTree
var actors: Array = []
func _initialize() -> void:
    call_deferred("run")

func label_at(parent: Node, title: String, pos: Vector2, size := 18) -> void:
    var label := Label.new()
    label.text = title
    label.position = pos
    label.add_theme_font_size_override("font_size", size)
    parent.add_child(label)

func run() -> void:
    var scene := Node2D.new()
    root.add_child(scene)
    current_scene = scene
    var view := SubViewport.new()
    view.size = Vector2i(1280, 1180)
    view.world_2d = World2D.new()
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    scene.add_child(view)
    var background := ColorRect.new()
    background.z_index = -100
    background.color = Color("a2b6bb")
    background.size = Vector2(view.size)
    view.add_child(background)
    label_at(view, "DUBYUCHI · Approved toddler WAVY updos · in-game layers", Vector2(24,12), 26)
    for race in ["Human", "Elf"]:
        for n in range(1,11):
            var actor: Node = load("res://scenes/player_character.tscn").instantiate()
            actor.sync_age_with_time_manager = false
            actor.movement_enabled = false
            scene.add_child(actor)
            actor.set_physics_process(false)
            actor.set_hair_gender("Girl")
            actor.set_species(race)
            actor.set_hair_color("Light Brown")
            actor.apply_skin_tone(Color("dca15d"))
            if race == "Human": actor.set_human_hair_style(actor.HUMAN_UPDO_HAIR_START_INDEX + 9 + n)
            else: actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 9 + n)
            actor.get_node("ToddlerHairTies").hide()
            var index: int = (0 if race == "Human" else 10) + n - 1
            var cell := Vector2((index % 5) * 256, 60 + (index / 5) * 270)
            label_at(view, "%s · WAVY %02d" % [race,n], cell + Vector2(24,8))
            actor.head_joint.reparent(view)
            actor.head_joint.position = cell + Vector2(128, 220)
            actor.head_joint.scale = Vector2(4,4)
            actors.append(actor)
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    var target := OS.get_environment("WAVY_CAPTURE_PATH")
    assert(not target.is_empty())
    assert(view.get_texture().get_image().save_png(target) == OK)
    print("PASS actual Godot render: 20 approved wavy updos: ",target)
    quit(0)
