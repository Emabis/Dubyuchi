extends SceneTree
const Catalog = preload("res://scripts/characters/shared_hair/updo_fastening_catalog.gd")
const Base = preload("res://scripts/characters/foundation/modular_age_base.gd")
const Child = preload("res://scripts/characters/child/child_hair.gd")
const Older = preload("res://scripts/characters/shared_hair/age_hair.gd")
const Appearance = preload("res://scripts/characters/child/child_appearance_restored.gd")
const Data = preload("res://scripts/data/character_data.gd")
var checks := 0
var cases := 0
var scene: Node2D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		quit(1)
		assert(ok, message)
	checks += 1

func raw_texture(path: String) -> Image:
	var im := Image.new()
	check(im.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, "source PNG")
	return im

func same_visible(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size(): return false
	for y in a.get_height():
		for x in a.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if ca.a != cb.a or (ca.a > 0 and ca != cb): return false
	return true

func run() -> void:
	scene = Node2D.new()
	root.add_child(scene)
	current_scene = scene
	check(Catalog.data().records.size() == 260, "260 supported age/style records")
	for age in ["child", "teen", "adult", "middle_aged", "elder"]:
		var parent := Node2D.new()
		parent.position = Vector2(117,83)
		parent.scale = Vector2(3,3)
		scene.add_child(parent)
		var actor = Base.new()
		actor.life_stage = age
		var hair = Child.new() if age == "child" else Older.new()
		hair.name = "ChildHair" if age == "child" else "AgeHair"
		actor.add_child(hair)
		var appearance: Node
		if age == "child":
			appearance = Appearance.new()
			appearance.name = "ChildAppearanceRestored"
			actor.add_child(appearance)
		parent.add_child(actor)
		await process_frame
		var unit: Node = actor.get_node("UpdoFastenings")
		var hats: Node = actor.get_node("ApprovedHats")
		var body: Dictionary = {}
		for key in actor.parts: body[key] = actor.parts[key].texture.get_image().get_data()
		var count := 0
		for record in Catalog.data().records.values():
			if record.age != age: continue
			count += 1
			check(unit.select_style(record.id) and hair.style_id() == record.id, "select " + record.id)
			for id in record.variants:
				check(unit.equip(id), "equip assigned option")
				var original_front: PackedByteArray = hair.front.texture.get_image().get_data()
				var original_back: PackedByteArray = hair.back.texture.get_image().get_data()
				for rear in [false, true]:
					hair.set_back_view(rear)
					unit.sync_visibility()
					for key in unit.layers:
						var sprite: Sprite2D = unit.layers[key]
						check(sprite.visible == (rear == str(key).begins_with("back")), "paired view visibility")
						check(same_visible(sprite.texture.get_image(), raw_texture(record.variants[id][key])), "exact reviewed native layer")
						check(actor.to_local(sprite.to_global(Vector2.ZERO)).is_equal_approx(Vector2(-60,-154)), "native placement under translated/scaled parents")
						check(sprite.scale == Vector2.ONE, "no resizing")
						var base: Sprite2D = hair.front if str(key).begins_with("front") else hair.back
						if key == "front_rear":
							check(sprite.get_parent() == actor and sprite.get_index() < actor.rig.get_index() and sprite.z_index == 0, "rear fastening behind entire head and body")
						else:
							check(sprite.z_index == base.z_index, "hair depth preserved")
							check((sprite.get_index() < base.get_index()) == str(key).ends_with("rear"), "correct rear / foreground layering")
				check(original_front == hair.front.texture.get_image().get_data() and original_back == hair.back.texture.get_image().get_data(), "fastening never paints hair")
				cases += 1
			check(not unit.equip("invented") and not unit.equip("acc99"), "no invented assignments")
			if record.id != "CH_UPDO_CURLY_GIRL_01" and "acc10" in unit.available():
				check(unit.available() == ["acc10"], "existing fork-only assignment retained")
		check(count == 52, "52 real styles per age; no toddler substitutions")
		check(unit.select_style("CH_UPDO_CURLY_GIRL_01"), "Girl 01")
		check(unit.available() == ["acc07", "acc10"], "Girl 01 tie AND fork choices")
		check(unit.equip("acc07") and unit.layers.front.texture.get_image().get_used_rect().has_area() and unit.layers.back.texture.get_image().get_used_rect().has_area(), "Girl 01 tie visible in FRONT AND BACK")
		var tie_bytes = unit.layers.back.texture.get_image().get_data()
		for color in Appearance.HAIR_COLORS:
			check(appearance.set_hair_color(color) if appearance != null else hair.set_hair_color(color), "existing hair color")
			check(tie_bytes == unit.layers.back.texture.get_image().get_data(), "accessory is never tinted with hair")
		check(unit.equip("acc10") and not unit.layers.front.texture.get_image().get_used_rect().has_area(), "fork alternative retains original FRONT; no second tie")
		check(tie_bytes != unit.layers.back.texture.get_image().get_data(), "fork BACK remains separate from tie BACK")
		var saved: Dictionary = unit.export_traits()
		check(unit.equip("acc07") and unit.import_traits(saved) and unit.fastening_id == "acc10", "trait round trip")
		var data := Data.new()
		data.metadata = {"hair_style_id":"CH_UPDO_CURLY_GIRL_01", "child_hair_style":229}
		actor.bind_character(data)
		await process_frame
		unit.select_style("CH_UPDO_CURLY_GIRL_01")
		check(unit.fastening_id == "acc07", "old saves without new metadata receive reviewed default")
		check(unit.equip("acc10"), "persist fork")
		var file := FileAccess.open("user://updo_fastenings_test.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(data.to_dict()))
		file.close()
		var loaded := Data.from_dict(JSON.parse_string(FileAccess.get_file_as_string("user://updo_fastenings_test.json")))
		actor.bind_character(loaded)
		await process_frame
		check(unit.fastening_id == "acc10", "disk save and rebind retain fork option")
		var inherited := Older.capture_from_actor(actor)
		check(inherited.updo_fastening_choices.get("CH_UPDO_CURLY_GIRL_01") == "acc10", "aging captures choices")
		var ui: Node = scene.get_node("UpdoFasteningControls")
		ui._rebuild()
		check(ui.styles.item_count == 53 and ui.ties.item_count == 2, "all 52 styles and both Girl 01 choices in game menu")
		for i in ui.ties.item_count:
			if ui.ties.get_item_metadata(i) == "acc07": ui.ties.item_selected.emit(i)
		check(unit.fastening_id == "acc07", "menu selects tie")
		for i in ui.ties.item_count:
			if ui.ties.get_item_metadata(i) == "acc10": ui.ties.item_selected.emit(i)
		check(unit.fastening_id == "acc10", "menu selects fork")
		for button in ui.panel.find_children("*", "Button", true, false):
			if button.text in ["Front", "Back"]:
				button.pressed.emit()
				check(hair.back_view == (button.text == "Back"), "menu changes view")
		var joint: Node2D = actor.joints.HeadJoint
		joint.position += Vector2(3,-2)
		unit.sync_visibility()
		for key in unit.layers:
			var base: Sprite2D = hair.front if str(key).begins_with("front") else hair.back
			check(unit.layers[key].global_transform.is_equal_approx(base.global_transform), "fastening follows head movement")
		joint.position -= Vector2(3,-2)
		unit.sync_visibility()
		for key in body: check(body[key] == actor.parts[key].texture.get_image().get_data(), "body art unchanged")
		check(hats.equip("hat05"), "hat compatible")
		unit.sync_visibility()
		for sprite in unit.layers.values(): check(not sprite.visible, "hat hides fastening with hair")
		hats.equip("")
		hair.set_back_view(false)
		unit.sync_visibility()
		hair.front.hide()
		for key in ["front", "front_rear"]: check(not unit.layers[key].visible, "hood hides fastening")
		hair.front.show()
		check(unit.layers.front.visible, "hood down restores fastening")
		parent.queue_free()
		await process_frame
		print("PASS UPDOS AGE ", age)
	check(cases == 585, "all approved cases plus five Girl 01 fork alternatives")
	print("PASS UPDO FASTENINGS: ", cases, " cases; ", checks, " checks")
	quit()
