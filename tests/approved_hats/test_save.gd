extends SceneTree
var registry: Node
func _initialize():
	call_deferred("run")
func run():
	registry=root.get_node("CharacterRegistry")
	registry.persistence_path="user://hats_registry_test.json"
	var args=OS.get_cmdline_user_args()
	var writer=args.is_empty() or args[0]=="writer"
	if writer:
		registry.characters.clear()
		registry.households.clear()
		registry.current_player_id=""
		registry.manual_slot={}
		registry.persistence_read_failed=false
		assert(root.get_node("GlobalData").start_new_life(9131703)!=null)
	else:
		assert(registry.load_from_disk())
	var scene:=Node2D.new()
	root.add_child(scene)
	current_scene=scene
	var actor=load("res://scenes/player_character.tscn").instantiate()
	actor.name="Player"
	actor.sync_age_with_time_manager=false
	actor.movement_enabled=false
	actor.age=2
	scene.add_child(actor)
	actor.set_physics_process(false)
	await process_frame
	await process_frame
	var hats: Node=actor.get_node("ApprovedHats")
	if writer:
		assert(hats.equip("hat05"))
		assert(registry.save_to_disk())
		print("HAT REGISTRY DISK WRITER PASS")
	else:
		assert(hats.hat_id=="hat05" and hats.hat_sprite.visible)
		var state=load("res://scripts/persistence/gameplay_state.gd").new()
		assert(state.appearance(actor).hat_id=="hat05")
		var bytes_before=FileAccess.get_file_as_bytes(registry.persistence_path)
		assert(not hats.equip("hat09"))
		assert(FileAccess.get_file_as_bytes(registry.persistence_path)==bytes_before)
		var parsed=JSON.parse_string(bytes_before.get_string_from_utf8())
		for row in parsed.characters:row.metadata.erase("approved_hat_id")
		var f:=FileAccess.open(registry.persistence_path,FileAccess.WRITE)
		f.store_string(JSON.stringify(parsed))
		f.close()
		assert(registry.load_from_disk())
		await process_frame
		await process_frame
		assert(hats.hat_id=="" and not hats.hat_sprite.visible)
		assert(actor.human_hair_front.visible)
		print("HAT REGISTRY DISK REOPEN + OLDER REGISTRY COMPATIBILITY PASS")
	quit()
