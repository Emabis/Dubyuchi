extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func label(scene: Node, text: String, at: Vector2, size: int) -> void:
	var node := Label.new()
	node.text = text
	node.position = at
	node.z_index = 100
	node.add_theme_color_override("font_color", Color("253b37"))
	node.add_theme_font_size_override("font_size", size)
	scene.add_child(node)
func run() -> void:
	root.size = Vector2i(1440, 660)
	root.content_scale_size = Vector2i(1440, 660)
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var bg := ColorRect.new()
	bg.size = Vector2(1440, 660)
	bg.color = Color("f3f0e7")
	scene.add_child(bg)
	label(scene, "CH_UPDO_CURLY_GIRL_01 · BOTH OPTIONS INSTALLED", Vector2(22,20), 27)
	label(scene, "Actual Godot rendering · Child · one selected fastening · original hair preserved", Vector2(22,64), 19)
	for i in 4:
		var rear := i % 2 == 1
		var fork := i >= 2
		var panel := ColorRect.new()
		panel.position = Vector2(8 + i*360, 120)
		panel.size = Vector2(344, 525)
		panel.color = Color("a5b7bc")
		scene.add_child(panel)
		label(scene, ("Wooden bun fork" if fork else "Lavender scrunchie") + (" · BACK" if rear else " · FRONT"), Vector2(18+i*360,133), 19)
		var actor = load("res://scripts/characters/foundation/modular_age_base.gd").new()
		actor.life_stage = "child"
		var hair = load("res://scripts/characters/child/child_hair.gd").new()
		hair.name = "ChildHair"
		actor.add_child(hair)
		var face = load("res://scripts/characters/child/child_appearance_restored.gd").new()
		face.name = "ChildAppearanceRestored"
		actor.add_child(face)
		scene.add_child(actor)
		actor.apply_skin_tone(Color("d9a066"))
		var unit: Node = actor.get_node("UpdoFastenings")
		assert(unit.select_style("CH_UPDO_CURLY_GIRL_01"))
		assert(unit.equip("acc10" if fork else "acc07"))
		hair.set_back_view(rear)
		actor.scale = Vector2(3,3)
		actor.position = Vector2(180+i*360,624)
	await process_frame
	await process_frame
	for node in scene.get_children():
		if node is CanvasLayer: node.hide()
	await RenderingServer.frame_post_draw
	var out := OS.get_cmdline_user_args()[0]
	assert(root.get_texture().get_image().save_png(out) == OK)
	print("GODOT CAPTURE SAVED")
	quit()
