extends SceneTree
var loader: ResourceFormatLoader
var cases: Array
var checks := 0
var scene: Node2D
var catalog
func _initialize():
	if root.has_node("HatTestBootstrap"):
		loader = root.get_node("HatTestBootstrap").loader
	call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		push_error(message)
		quit(1)
		assert(ok, message)
	checks += 1
func digest(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()
func sprite_hash(sprite: Sprite2D) -> String:
	var frame := Image.create(120, 160, false, Image.FORMAT_RGBA8)
	frame.fill(Color(0, 0, 0, 0))
	if sprite.texture != null:
		var ref = sprite.get_meta("ref")
		var im := sprite.texture.get_image()
		frame.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(ref.xy[0],ref.xy[1]))
	return digest(frame.get_data())
func verify(hats: Node, row: Dictionary):
	hats.refresh()
	for field in (["back"] if row.view == "back" else ["rear", "foreground"]):
		var sprite: Sprite2D = hats.back_sprite if field == "back" else (hats.rear_sprite if field == "rear" else hats.foreground_sprite)
		check(sprite_hash(sprite) == row.hashes[field], str(row.record)+" "+row.color+" "+row.view+" "+field+" pixel match")
	check(hats.hat_sprite.visible, "hat visible")
	for s in [hats.rear_sprite,hats.foreground_sprite,hats.back_sprite,hats.hat_sprite]:
		if s.texture != null:
			var ref = s.get_meta("ref")
			check(hats.actor.to_local(s.to_global(Vector2.ZERO)).is_equal_approx(hats._origin+Vector2(ref.xy[0],ref.xy[1])),"native placement")
func run():
	catalog = load("res://scripts/characters/approved_hats/hat_catalog.gd")
	var base = load("res://scripts/characters/foundation/modular_age_base.gd")
	var child = load("res://scripts/characters/child/child_hair.gd")
	var older = load("res://scripts/characters/shared_hair/age_hair.gd")
	var face = load("res://scripts/characters/child/child_appearance_restored.gd")
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://resources/characters/shared_hair/fit_profiles.json"))
	cases = JSON.parse_string(FileAccess.get_file_as_string("res://tests/approved_hats/expected.json"))
	scene = Node2D.new()
	root.add_child(scene)
	current_scene = scene
	check(catalog.data().hats.size()==8 and not catalog.valid_hat("hat09"),"approved lineup only")
	for age in ["child","teen","adult","middle_aged","elder"]:
		var parent := Node2D.new()
		parent.position=Vector2(117,83)
		parent.scale=Vector2(3,3)
		scene.add_child(parent)
		var actor=base.new()
		actor.life_stage=age
		var hair=child.new() if age=="child" else older.new()
		hair.name="ChildHair" if age=="child" else "AgeHair"
		actor.add_child(hair)
		var appearance: Node
		if age=="child":
			appearance=face.new()
			appearance.name="ChildAppearanceRestored"
			actor.add_child(appearance)
		parent.add_child(actor)
		await process_frame
		var hats: Node=actor.get_node("ApprovedHats")
		var body: Dictionary={}
		for key in actor.parts:
			body[key]=digest(actor.parts[key].texture.get_image().get_data())
		for row: Dictionary in cases:
			if row.age!=age:continue
			check(hair.set_style(int(profiles.styles[row.id].index)) if age=="child" else hair.set_style_id(row.id),"existing style")
			check(appearance.set_hair_color(row.color) if appearance!=null else hair.set_hair_color(row.color),"existing color")
			hair.set_back_view(row.view=="back")
			check(hats.equip(row.hat),"equip")
			verify(hats,row)
			check(not hair.front.visible and not hair.back.visible,"full crown hidden while worn")
		for id in catalog.data().hats:
			for rear in [false,true]:
				hair.set_back_view(rear)
				check(hats.equip(id) and hats.hat_sprite.visible,"all hats both views")
				check(hats.equip("") and hair.front.visible==not rear and hair.back.visible==rear,"original hair restored")
		for key in body:
			check(body[key]==digest(actor.parts[key].texture.get_image().get_data()),"body unchanged")
		var data=load("res://scripts/data/character_data.gd").new()
		actor.bind_character(data)
		await process_frame
		check(hats.equip("hat05") and data.metadata.get("approved_hat_id")=="hat05","saved character hat")
		var saved=hats.export_traits()
		check(hats.equip("") and hats.import_traits(saved) and hats.hat_id=="hat05","trait round trip")
		check(not hats.equip("hat09"),"fedora rejected")
		hats.equip("")
		parent.queue_free()
		await process_frame
		print("PASS AGE ",age)
	await toddler()
	var ui=scene.get_node("ApprovedHatControls")
	ui.get_node("HatsButton").pressed.emit()
	check(ui.panel.visible and ui.hats.item_count==9,"HATS control shows eight hats and None")
	print("PASS ",checks," checks; ",cases.size()," exact pixel cases; six ages")
	var f:=FileAccess.open("user://hats_results.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"passed":true,"checks":checks,"exact_pixel_cases":cases.size(),"ages":6,"hats":8}))
	quit()
func toddler():
	var actor=load("res://scenes/player_character.tscn").instantiate()
	actor.name="HatTestToddler"
	actor.sync_age_with_time_manager=false
	actor.movement_enabled=false
	actor.age=2
	scene.add_child(actor)
	actor.set_physics_process(false)
	await process_frame
	var hats: Node=actor.get_node("ApprovedHats")
	var seen: Dictionary={}
	for race in ["Human","Elf"]:
		actor.set_species(race)
		for gender in ["Girl","Boy"]:
			actor.set_hair_gender(gender)
			var count: int=actor.get_human_hair_style_count() if race=="Human" else actor.get_elf_hair_style_count()
			for index in count:
				if race=="Human":actor.set_human_hair_style(index)
				else:actor.set_elf_hair_style(index)
				var key: String=hats._record_key()
				check(not key.is_empty() and catalog.data().records.has(key),"toddler source mapping")
				seen[key]=[race,gender,index]
				check(hats.equip("hat01") and hats.equip(""),"toddler equip and restore")
	check(seen.size()==316,"all toddler styles mapped")
	for row: Dictionary in cases:
		if row.age!="toddler":continue
		var location: Array=seen[row.record]
		actor.set_species(location[0])
		actor.set_hair_gender(location[1])
		if location[0]=="Human":actor.set_human_hair_style(location[2])
		else:actor.set_elf_hair_style(location[2])
		actor.set_hair_color(str(row.color).replace("Blonde","Blond"))
		actor.set_human_hair_back_view_enabled(row.view=="back")
		actor.set_elf_hair_back_view_enabled(row.view=="back")
		check(hats.equip(row.hat),"toddler color equip")
		verify(hats,row)
	for id in catalog.data().hats:
		for rear in [false,true]:
			actor.set_elf_hair_back_view_enabled(rear)
			check(hats.equip(id) and hats.hat_sprite.visible and hats.equip(""),"all toddler hats")
	check(hats.equip("hat03"),"hat for gameplay state")
	var state=load("res://scripts/persistence/gameplay_state.gd").new()
	check(state.appearance(actor).hat_id=="hat03","gameplay appearance saves hat")
	actor.queue_free()
	await process_frame
