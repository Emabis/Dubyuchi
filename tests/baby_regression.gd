extends SceneTree
func _initialize():
    go.call_deferred()
func go():
    change_scene_to_file("res://scenes/title_screen.tscn")
    await scene_changed
    current_scene._start_game()
    await scene_changed
    for method in ["_open_child_movement_test", "_open_character_base_test", "_open_hospital_preview", "_open_toddler_test", "_open_interaction_test", "_open_baby_movement_test"]:
        print("Opening ",method)
        current_scene.call(method)
        await scene_changed
        for i in 12: await physics_frame
        print("Loaded ",current_scene.scene_file_path)
        if method == "_open_character_base_test":
            assert(current_scene.actors.size() == 5)
            for person in current_scene.actors: print("Stage ",person.life_stage)
            assert(current_scene.sitting_baby != null and current_scene.toddler != null)
        if method == "_open_child_movement_test":
            print("Fixtures ", current_scene.furniture_layout.fixtures.size())
            current_scene.switch_age("toddler")
            for i in 5: await physics_frame
            current_scene.switch_age("child")
        change_scene_to_file("res://scenes/new_life.tscn")
        await scene_changed
    print("DONE")
    quit()
