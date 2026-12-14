extends Node2D
## One controller for five actual age rooms and the six-stage lineup.
const Profiles = preload("res://scripts/characters/foundation/base_profiles.gd")
const SKIN_TONES = preload("res://scripts/characters/foundation/modular_age_base.gd").SKIN_TONES
const PLAYER = preload("res://scenes/player_character.tscn")
const PANEL = preload("res://assets/ui/dubyuchi_needs/panel.png")
const NORMAL = preload("res://assets/ui/dubyuchi_inventory/button_normal.png")
const HOVER = preload("res://assets/ui/dubyuchi_inventory/button_hover.png")
const PRESSED = preload("res://assets/ui/dubyuchi_inventory/button_pressed.png")
@export_enum("child", "teen", "adult", "middle_aged", "elder") var stage: String = "child"
@export var lineup: bool = false
var actors: Array[Node2D] = []
var toddler: Node2D
var status: Label
var ear_mode := "HUMAN"
var horn_mode := false
var skin: Color = SKIN_TONES[0]
var buttons: Dictionary = {}
var selected_child: Node2D
var hair_panel: NinePatchRect
var hair_status: Label
var child_hint: Label
var load_problem: String = ""


func _ready() -> void:
	# Review sheets must never leave the normal rooms on an oversized canvas.
	get_window().content_scale_size = Vector2i(1280, 720)
	var camera := Camera2D.new()
	camera.zoom = Vector2(2, 2) if lineup else Vector2(3, 3)
	camera.position = Vector2(0, -100) if lineup else Vector2(100, -75)
	add_child(camera)
	if lineup:
		toddler = PLAYER.instantiate()
		toddler.name = "ApprovedToddler"
		toddler.sync_age_with_time_manager = false
		toddler.movement_enabled = false
		toddler.position = Vector2(-250, 0)
		add_child(toddler)
		toddler.position.y -= visual_floor(toddler)
		for i in Profiles.STAGES.size():
			spawn(Profiles.STAGES[i], Vector2(-150 + i * 100, 0))
	else:
		spawn(stage, Vector2.ZERO)
	build_ui()
	set_skin(skin)
	_register_child_shortcuts()
	refresh()
	queue_redraw()


func spawn(age: String, at: Vector2) -> void:
	var path = "res://scenes/characters/foundation/" + age + "_base.tscn"
	var required = [path]
	if age != "child":
		required.append_array(
			[
				"res://scripts/characters/shared_hair/age_hair.gd",
				"res://scripts/characters/shared_hair/hair_test_controls.gd",
				"res://resources/characters/shared_hair/fit_profiles.json",
				"res://scripts/characters/body_variants/body_variants.gd",
				"res://scripts/characters/body_variants/body_variant_art.gd",
				"res://scripts/characters/body_variants/body_test_controls.gd",
                "res://resources/characters/body_variants/profiles.json"
			]
		)
	if age == "teen":
		required.append_array(
			[
				"res://scripts/characters/teen/teen_clothing.gd",
				"res://scripts/characters/teen/teen_shirt_art.gd",
                "res://scripts/characters/teen/teen_clothing_controls.gd"
			]
		)
	for dependency in required:
		if not FileAccess.file_exists(dependency):
			load_problem = "Missing required file: " + dependency
			push_error(load_problem)
			return
	var scene = load(path) as PackedScene
	if scene == null:
		load_problem = "Could not load " + path + ". See Godot's debugger for the script error."
		return
	var actor = scene.instantiate()
	if not actor is Node2D or not actor.has_method("apply_skin_tone"):
		actor.free()
		load_problem = "The " + age + " character script could not load. See Godot's debugger."
		return
	actor.position = at
	add_child(actor)
	actors.append(actor)


func visual_floor(actor: Node2D) -> float:
	var bottom := -10000.0
	for node in actor.find_children("*", "Node2D", true, false):
		if not node.is_visible_in_tree():
			continue
		var texture: Texture2D
		var centered := true
		var offset := Vector2.ZERO
		if node is Sprite2D:
			texture = node.texture
			centered = node.centered
			offset = node.offset
		elif node is AnimatedSprite2D:
			if node.sprite_frames == null:
				continue
			texture = node.sprite_frames.get_frame_texture(node.animation, node.frame)
			centered = node.centered
			offset = node.offset
		else:
			continue
		if texture == null:
			continue
		var used := texture.get_image().get_used_rect()
		if not used.has_area():
			continue
		var center := texture.get_size() * 0.5 if centered else Vector2.ZERO
		for x in [used.position.x, used.end.x]:
			bottom = maxf(
				bottom, actor.to_local(node.to_global(Vector2(x, used.end.y) - center + offset)).y
			)
	return bottom


func set_ears(value: String) -> void:
	ear_mode = value
	for actor in actors:
		actor.set_ear_type(value)
	if toddler != null:
		if toddler.has_method("set_ear_type"):
			toddler.set_ear_type(value)
		else:
			toddler.set_species("Elf" if value == "ELF" else "Human")
	refresh()


func set_horns(value: bool) -> void:
	horn_mode = value
	for actor in actors:
		actor.set_crow_horn(value)
	refresh()


func set_skin(value: Color) -> void:
	skin = value
	for actor in actors:
		actor.apply_skin_tone(value)
	if toddler != null:
		toddler.apply_skin_tone(value)


func refresh() -> void:
	if status != null:
		status.text = (
			("LIFE STAGE LINEUP" if lineup else stage.replace("_", " ").to_upper() + " BASE")
			+ " · "
			+ ear_mode
			+ (" · CROW HORN" if horn_mode else "")
		)


func build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "TesterUI"
	add_child(canvas)
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = TEXTURE_FILTER_NEAREST
	canvas.add_child(root)
	var panel := NinePatchRect.new()
	panel.texture = PANEL
	panel.position = Vector2(20, 16)
	panel.size = Vector2(1240, 116)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		panel.set_patch_margin(side, 26)
	root.add_child(panel)
	if not load_problem.is_empty():
		var error_label := Label.new()
		error_label.text = (
            "TEST ROOM COULD NOT LOAD THE CHARACTER\n"
			+ load_problem
			+ "\nApply the complete test-room repair patch. Navigation remains available."
		)
		error_label.position = Vector2(30, 180)
		error_label.size = Vector2(1200, 160)
		error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		error_label.add_theme_color_override("font_color", Color("49382c"))
		root.add_child(error_label)
	var layout := VBoxContainer.new()
	layout.position = Vector2(26, 16)
	layout.size = Vector2(1188, 84)
	panel.add_child(layout)
	status = Label.new()
	status.add_theme_color_override("font_color", Color("49382c"))
	layout.add_child(status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	layout.add_child(row)
	button(row, "HUMAN", func(): set_ears("HUMAN"))
	button(row, "ELF", func(): set_ears("ELF"))
	button(row, "HORNS OFF", func(): set_horns(false))
	button(row, "DEFAULT HORNS", func(): set_horns(true))
	for tone_index in SKIN_TONES.size():
		var tone: Color = SKIN_TONES[tone_index]
		button(row, "SKIN %d" % (tone_index + 1), func(): set_skin(tone), 72)
	var nav := HBoxContainer.new()
	nav.position = Vector2(20, 650)
	root.add_child(nav)
	for age in Profiles.STAGES:
		var target: String = age
		button(
			nav,
			age.replace("_", " ").to_upper(),
			func():
				get_tree().change_scene_to_file(
					"res://scenes/test_rooms/character_bases/" + target + "_test_room.tscn"
				)
		)
	button(
		nav,
		"LINEUP",
		func():
			get_tree().change_scene_to_file(
                "res://scenes/test_rooms/character_bases/life_stage_lineup.tscn"
			)
	)
	button(
		nav, "BACK TO MENU", func(): get_tree().change_scene_to_file("res://scenes/new_life.tscn")
	)
	if lineup or stage == "child":
		button(
			nav,
			"CHILD MOVEMENT",
			func():
				get_tree().change_scene_to_file(
                    "res://scenes/test_rooms/child_gameplay_test_room.tscn"
				),
			230
		)
	if lineup:
		var labels := ["TODDLER", "CHILD", "TEEN", "ADULT", "MIDDLE-AGED", "ELDER"]
		for i in labels.size():
			var label := Label.new()
			label.text = labels[i]
			label.position = Vector2(80 + i * 200, 584)
			label.size = Vector2(160, 28)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			root.add_child(label)
		var note := Label.new()
		note.text = "Toddler uses its existing approved character. Toddler Crow Horn is not integrated."
		note.position = Vector2(24, 615)
		root.add_child(note)
	else:
		var note := Label.new()
		note.text = "Master body · idle foundation\nSame instance for skin, ears and horns\nShared Child hair library · front / back\nClothing and older faces not installed"
		note.position = Vector2(760, 490) if stage != "child" else Vector2(760, 360)
		root.add_child(note)
		if stage == "teen":
			note.hide()
		if stage == "child":
			note.text = "Click the Child to change hair\nJ — Next hairstyle\nQ — Girl / Boy\n39 shared Short · 40 Medium + 40 Long per gender\nUpdos: 40 Girl / 12 Boy · Front + Back"
			child_hint = note
	if lineup or stage == "child":
		_build_child_hair_controls(root)
	elif not actors.is_empty():
		var shared_controls = (
			load("res://scripts/characters/shared_hair/hair_test_controls.gd").new()
		)
		shared_controls.setup(self, root, actors[0].get_node("AgeHair"))
		var body_controls = (
			load("res://scripts/characters/body_variants/body_test_controls.gd").new()
		)
		body_controls.setup(self, root, actors[0].get_node("BodyVariants"))
		if stage == "teen":
			var clothing_controls = (
				load("res://scripts/characters/teen/teen_clothing_controls.gd").new()
			)
			clothing_controls.setup(self, root, actors[0].get_node("TeenClothing"))


func button(parent: Node, caption: String, callback: Callable, width: float = 130) -> void:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(width, 32)
	b.texture_filter = TEXTURE_FILTER_NEAREST
	for pair in [["normal", NORMAL], ["hover", HOVER], ["pressed", PRESSED]]:
		var style := StyleBoxTexture.new()
		style.texture = pair[1]
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_texture_margin(side, 6)
		b.add_theme_stylebox_override(pair[0], style)
	for name in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(name, Color("49382c"))
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(callback)
	parent.add_child(b)
	buttons[caption] = b


func _draw() -> void:
	draw_rect(Rect2(-2000, -2000, 4000, 4000), Color("a4b7bd"))
	draw_line(Vector2(-1000, 0), Vector2(1000, 0), Color("667d84"), 1)


func _register_child_shortcuts() -> void:
	if not lineup and stage != "child":
		return
	for pair in [["child_change_hair", KEY_J], ["child_change_gender", KEY_Q]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var event := InputEventKey.new()
			event.keycode = pair[1]
			InputMap.action_add_event(pair[0], event)


func _build_child_hair_controls(root: Control) -> void:
	hair_panel = NinePatchRect.new()
	hair_panel.name = "ChildHairControls"
	hair_panel.texture = PANEL
	hair_panel.position = Vector2(20, 142)
	hair_panel.size = Vector2(700, 132)
	hair_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		hair_panel.set_patch_margin(side, 26)
	root.add_child(hair_panel)
	var content := VBoxContainer.new()
	content.position = Vector2(24, 14)
	content.size = Vector2(652, 104)
	hair_panel.add_child(content)
	hair_status = Label.new()
	hair_status.add_theme_color_override("font_color", Color("49382c"))
	hair_status.add_theme_font_size_override("font_size", 16)
	content.add_child(hair_status)
	var help := Label.new()
	help.text = "J — Next hair · Q — Girl / Boy · Updos: 40 Girl / 12 Boy"
	help.add_theme_color_override("font_color", Color("49382c"))
	help.add_theme_font_size_override("font_size", 14)
	content.add_child(help)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	button(row, "PREV HAIR", func(): _cycle_child_hair(-1), 96)
	button(row, "NEXT HAIR", func(): _cycle_child_hair(1), 96)
	button(row, "HAIR FRONT", func(): _set_child_hair_view(false), 104)
	button(row, "HAIR BACK", func(): _set_child_hair_view(true), 104)
	button(row, "GIRL / BOY", _toggle_child_gender, 100)
	button(row, "CLOSE HAIR", _close_child_hair, 100)
	hair_panel.hide()
	if lineup:
		child_hint = Label.new()
		child_hint.text = "Click CHILD to customize hair · J hair · Q Girl/Boy"
		child_hint.position = Vector2(24, 146)
		child_hint.add_theme_font_size_override("font_size", 16)
		root.add_child(child_hint)


func _child_hair():
	if not is_instance_valid(selected_child):
		return null
	return selected_child.get_node_or_null("ChildHair")


func _open_child_hair(actor: Node2D) -> void:
	if actor not in actors or actor.life_stage != "child" or not actor.has_node("ChildHair"):
		return
	selected_child = actor
	var hair = actor.get_node("ChildHair")
	if not hair.changed.is_connected(_refresh_child_hair):
		hair.changed.connect(_refresh_child_hair)
	hair_panel.show()
	if child_hint != null:
		child_hint.hide()
	get_viewport().gui_release_focus()
	_refresh_child_hair()


func _close_child_hair() -> void:
	selected_child = null
	if hair_panel != null:
		hair_panel.hide()
	if child_hint != null:
		child_hint.show()


func _refresh_child_hair() -> void:
	var hair = _child_hair()
	if hair == null:
		return
	hair_status.tooltip_text = hair.last_load_error
	if not hair.last_load_error.is_empty():
		hair_status.text = "Hair file missing — copy the patch assets folder into this project."
		return
	hair_status.text = (
        "CHILD · %s · %s · %d/%d · %s"
		% [
			hair.hair_gender.to_upper(),
			hair.style_id(),
			hair.selectable_styles().find(hair.style_index) + 1,
			hair.selectable_styles().size(),
			"BACK" if hair.back_view else "FRONT"
		]
	)


func _cycle_child_hair(direction: int) -> void:
	var hair = _child_hair()
	if hair != null:
		hair.cycle_style(direction)


func _toggle_child_gender() -> void:
	var hair = _child_hair()
	if hair != null:
		hair.toggle_gender()


func _set_child_hair_view(back: bool) -> void:
	var hair = _child_hair()
	if hair != null:
		hair.set_back_view(back)


func _unhandled_input(event: InputEvent) -> void:
	if hair_panel == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var world: Vector2 = get_canvas_transform().affine_inverse() * event.position
		for actor in actors:
			if actor.life_stage == "child" and actor.has_node("ChildHair"):
				var hair = actor.get_node("ChildHair")
				if hair.click_rect().has_point(actor.to_local(world)):
					_open_child_hair(actor)
					get_viewport().set_input_as_handled()
					return
		_close_child_hair()
	elif event is InputEventKey and event.pressed and not event.echo and selected_child != null:
		if event.is_action_pressed("child_change_hair", false, true):
			_cycle_child_hair(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("child_change_gender", false, true):
			_toggle_child_gender()
			get_viewport().set_input_as_handled()
