extends SceneTree
const Base = preload("res://scripts/characters/foundation/modular_age_base.gd")
const Child = preload("res://scripts/characters/child/child_hair.gd")
const Older = preload("res://scripts/characters/shared_hair/age_hair.gd")
const Appearance = preload("res://scripts/characters/child/child_appearance_restored.gd")
const Approved = preload("res://scripts/characters/shared_hair/approved_medium_hair.gd")
var checks := 0
var fits = JSON.parse_string(FileAccess.get_file_as_string("res://resources/characters/shared_hair/fit_profiles.json"))
func _initialize():
	call_deferred("run")
func run():
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(Approved.MANIFEST_PATH))
	assert(manifest.styles.size() == 80)
	for age in ["child", "teen", "adult", "middle_aged", "elder"]:
		var parent = Node2D.new()
		parent.position = Vector2(117, 83)
		parent.scale = Vector2(3, 3)
		root.add_child(parent)
		var actor = Base.new()
		actor.life_stage = age
		actor.skin_tone = Color("d9a066")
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
		for id in manifest.styles:
			assert(hair.set_hair_gender("Boy" if "_BOY_" in id else "Girl"))
			assert(hair.set_style(int(fits.styles[id].index)) if age == "child" else hair.set_style_id(id))
			assert(hair.style_id() == id)
			for color in Appearance.HAIR_COLORS:
				assert(appearance.set_hair_color(color) if age == "child" else hair.set_hair_color(color))
				for back_view in [false, true]:
					hair.set_back_view(back_view)
					assert(hair.front.visible == not back_view)
					assert(hair.back.visible == back_view)
					assert(hair.medium_underlay.visible == not back_view)
					assert(hair.medium_underlay.get_index() < actor.rig.get_index())
					for ear in actor.ears:assert(ear.z_index < actor.parts.Head.z_index)
					for view in ["front", "back", "rear"]:
						var fit = Approved.get_fit(id, age, view)
						assert(not fit.is_empty())
						assert(fit.texture.get_width() == 120 and fit.texture.get_height() == 160)
						var sprite = hair.medium_underlay if view == "rear" else (hair.front if view == "front" else hair.back)
						assert(actor.to_local(sprite.to_global(Vector2.ZERO)).is_equal_approx(Vector2(-60, -154)))
						assert(sprite.scale == Vector2.ONE)
						var coloring = appearance if age == "child" else hair.color_system
						assert(sprite.texture.get_image().get_data() == coloring._hair_texture(fit.texture).get_image().get_data())
					checks += 1
			# Skin and ears must never repaint or move the approved hair layers.
			for race in ["HUMAN", "ELF"]:
				actor.set_ear_type(race)
				for skin in Base.SKIN_TONES:
					actor.apply_skin_tone(skin)
					hair.set_back_view(false)
					assert(hair.medium_underlay.visible)
					for ear in actor.ears:assert(ear.z_index == 0)
					checks += 1
			# Existing hood/clothing code hides the foreground. The rear must follow it.
			hair.front.hide()
			assert(not hair.medium_underlay.visible)
			hair.front.show()
			assert(hair.medium_underlay.visible)
			checks += 1
		for index in [0,50,130,207,50,0]:
			assert(hair.set_hair_gender("Girl"))
			assert(hair.set_style(index))
			for back_view in [false,true,false]:
				hair.set_back_view(back_view)
				actor.set_crow_horn(true)
				assert(hair.medium_underlay.visible == (index == 50 and not back_view))
				if is_instance_valid(hair.short_underlay):assert(hair.short_underlay.visible == (index == 0 and not back_view))
				if index == 50 and is_instance_valid(hair.long_underlay):assert(not hair.long_underlay.visible)
				if age == "child" and index == 0:
					for ear in actor.ears:assert(ear.z_index == 2)
				checks += 1
		parent.queue_free()
		await process_frame
	print("PASS: ",checks," medium style/age/color/view/skin/ear/visibility and category regression cases. Exact native textures and depth preserved.")
	quit()
