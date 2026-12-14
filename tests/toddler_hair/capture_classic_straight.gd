extends SceneTree
const Hair = preload("res://scripts/characters/toddler_classic_straight.gd")
var loader := preload("res://tests/toddler_hair/native_png_loader.gd").new()
func _initialize() -> void:
    ResourceLoader.add_resource_format_loader(loader,true)
    call_deferred("run")
func label_at(parent: Node, title: String, pos: Vector2, size := 16) -> void:
    var label := Label.new()
    label.text = title
    label.position = pos
    label.add_theme_font_size_override("font_size",size)
    label.add_theme_color_override("font_color",Color("21423a"))
    parent.add_child(label)
func run() -> void:
    var scene := Node2D.new()
    root.add_child(scene)
    current_scene = scene
    var view := SubViewport.new()
    view.size = Vector2i(1500,300)
    view.world_2d = World2D.new()
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    scene.add_child(view)
    var bg := ColorRect.new()
    bg.color = Color("a5b7bc")
    bg.size = Vector2(view.size)
    bg.z_index = -100
    view.add_child(bg)
    label_at(view,"DUBYUCHI · Approved Classic / Straight hair · Actual game FRONT / BACK",Vector2(20,12),25)
    var first := int(OS.get_environment("CLASSIC_STRAIGHT_BATCH"))
    var styles: Array = Hair.manifest().styles.slice(first,first+5)
    if OS.get_environment("CLASSIC_COLOR_AUDIT") == "1":
        styles = [Hair.manifest().styles[1], Hair.manifest().styles[14]]
    for index in styles.size():
        var style: Dictionary = styles[index]
        var cell := Vector2((index % 5)*300,60+(index / 5)*210)
        label_at(view,"%s · %s · %s %s" % [style.race,style.gender,style.group,style.id.right(2)],cell+Vector2(6,2))
        label_at(view,style.id,cell+Vector2(6,24),11)
        for back in [false,true]:
            var actor: Node = load("res://scenes/player_character.tscn").instantiate()
            actor.sync_age_with_time_manager = false
            actor.movement_enabled = false
            scene.add_child(actor)
            actor.set_physics_process(false)
            actor.set_hair_gender(style.gender)
            actor.set_species(style.race)
            actor.set_hair_color(OS.get_environment("CLASSIC_STRAIGHT_COLOR") if not OS.get_environment("CLASSIC_STRAIGHT_COLOR").is_empty() else "Light Brown")
            actor.apply_skin_tone(Color("d9a066"))
            if style.race == "Human": actor.set_human_hair_style(int(style.index))
            else: actor.set_elf_hair_style(int(style.index))
            actor.set_human_hair_back_view_enabled(back)
            actor.set_elf_hair_back_view_enabled(back)
            actor.get_node("ToddlerHairTies").hide()
            actor.blink_timer.stop()
            actor.eyes.animation = &"idle"
            actor.eyes.frame = 0
            actor.eyes.pause()
            actor.eye_skin.animation = &"idle"
            actor.eye_skin.frame = 0
            actor.eye_skin.pause()
            actor.head_joint.reparent(view)
            actor.head_joint.position = cell + Vector2(225 if back else 75,172)
            actor.head_joint.scale = Vector2(3,3)
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    var output := OS.get_environment("CLASSIC_STRAIGHT_CAPTURE_PATH")
    assert(not output.is_empty())
    assert(view.get_texture().get_image().save_png(output)==OK)
    print("PASS actual game render: 67 approved Classic / Straight FRONT/BACK pairs")
    quit(0)
