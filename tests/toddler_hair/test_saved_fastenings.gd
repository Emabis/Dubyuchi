extends SceneTree
const Updos = preload("res://scripts/characters/toddler_straight_updos.gd")
var actor: Node

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    var registry: Node = root.get_node("CharacterRegistry")
    registry.persistence_path = "user://toddler_updo_registry_test.json"
    var writer := OS.get_cmdline_user_args().is_empty() or OS.get_cmdline_user_args()[0] == "writer"
    if writer:
        registry.characters.clear()
        registry.households.clear()
        registry.current_player_id = ""
        registry.manual_slot = {}
        registry.persistence_read_failed = false
        assert(root.get_node("GlobalData").start_new_life(9131703) != null)
    else:
        assert(registry.load_from_disk())
    var scene := Node2D.new()
    root.add_child(scene)
    current_scene = scene
    actor = load("res://scenes/player_character.tscn").instantiate()
    actor.name = "Player"
    actor.sync_age_with_time_manager = false
    actor.movement_enabled = false
    scene.add_child(actor)
    actor.set_physics_process(false)
    await process_frame
    actor.set_hair_gender("Girl")
    actor.set_species("Human")
    actor.set_human_hair_style(actor.HUMAN_UPDO_HAIR_START_INDEX)
    if writer:
        assert(Updos.equip(actor, "acc02"))
        actor.set_species("Elf")
        actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 8)
        assert(Updos.equip(actor, "acc07"))
        actor.set_species("Human")
        actor.set_human_hair_style(actor.HUMAN_UPDO_HAIR_START_INDEX + 19)
        assert(Updos.equip(actor, "acc07"))
        actor.set_species("Elf")
        actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 15)
        assert(Updos.equip(actor, "acc02"))
        assert(registry.save_to_disk())
        print("PASS toddler fastening registry disk writer")
    else:
        assert(actor.toddler_updo_fastenings.Human_01 == "acc02")
        assert(actor.human_hair_tie_front.texture.resource_path.ends_with("/acc02/front.png"))
        actor.set_species("Elf")
        actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 8)
        assert(actor.toddler_updo_fastenings.Elf_09 == "acc07")
        assert(actor.elf_hair_tie_front.texture.resource_path.ends_with("/acc07/front.png"))
        assert(actor.elf_hair_tie_front.texture.get_image().get_used_rect().has_area())
        actor.set_species("Human")
        actor.set_human_hair_style(actor.HUMAN_UPDO_HAIR_START_INDEX + 19)
        assert(actor.toddler_updo_fastenings.Human_wavy_10 == "acc07")
        assert(actor.human_hair_tie_back_view.texture.resource_path.ends_with("/acc07/tie_back.png"))
        actor.set_species("Elf")
        actor.set_elf_hair_style(actor.ELF_UPDO_HAIR_START_INDEX + 15)
        assert(actor.toddler_updo_fastenings.Elf_wavy_06 == "acc02")
        assert(actor.elf_hair_tie_front.texture.resource_path.ends_with("/acc02/tie_front.png"))
        assert(not actor.elf_hair_tie_front.texture.get_image().get_used_rect().has_area())
        # Old records have no fastening field and retain their reviewed default.
        registry.get_current_player().metadata.erase(Updos.SAVE_KEY)
        actor.queue_free()
        await process_frame
        actor = load("res://scenes/player_character.tscn").instantiate()
        actor.name = "Player"
        actor.sync_age_with_time_manager = false
        actor.movement_enabled = false
        scene.add_child(actor)
        actor.set_hair_gender("Girl")
        actor.set_species("Human")
        actor.set_human_hair_style(actor.HUMAN_UPDO_HAIR_START_INDEX)
        assert(actor.human_hair_tie_front.texture.resource_path.ends_with("/acc06/front.png"))
        print("PASS toddler fastening disk reopen + old-save default")
    scene.queue_free()
    await process_frame
    quit(0)
