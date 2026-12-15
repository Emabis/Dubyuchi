extends Node2D
## Existing Child gameplay room: Phase 4 furniture scale/layout preview.
const CHILD = preload("res://scenes/characters/foundation/child_base.tscn")
const MOTOR = preload("res://scripts/test_rooms/child_gameplay/child_motor.gd")
const DATA = preload("res://scripts/data/character_data.gd")
const PANEL = preload("res://assets/ui/dubyuchi_needs/panel.png")
const FURNITURE = preload("res://scripts/furniture/furniture_test_layout.gd")
const ROOM_SIZE = Vector2(5680, 4900)
const INTERACTION = preload("res://scripts/furniture/interactions/interaction_controller.gd")
var interaction: Node
var toddler: CharacterBody2D
var toddler_interaction: Node
var active_age := "child"
var furniture_layout: Node2D
@export var selected_child_data: Resource
@export_enum("Boy", "Girl") var preview_gender: String = "Boy"
var actor: CharacterBody2D
var motor: Node
var camera: Camera2D
var debug_label: Label
var demo_label: Label
var shadow: Polygon2D
var zones: Node2D
var _fixtures: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_room()
	actor = CHILD.instantiate()
	actor.name = "ApprovedChild"
	add_child(actor)
	# Instantiate the approved rig at its native origin before positioning it.
	var data: Resource = (
		selected_child_data.duplicate(true) if selected_child_data != null else null
	)
	if data == null:
		var registry = get_node_or_null("/root/CharacterRegistry")
		if registry != null and registry.has_current_player():
			var current = registry.get_current_player()
			if current.life_stage == "child":
				data = current.duplicate(true)
	var fixture: bool = data == null
	if fixture:
		data = DATA.new()
		data.life_stage = "child"
		data.gender = preview_gender
		data.name = "Child gameplay preview"
		data.metadata = {
			"ear_type": "HUMAN",
			"appearance": {"skin_tone": actor.SKIN_TONES[2].to_html()},
			"eye_color": "Blue",
			"hair_color": "Brown",
			"eyebrow_id": "BROW_02"
		}
	assert(data.life_stage == "child", "Assign existing Child CharacterData only")
	actor.bind_character(data)
	var hair = actor.get_node("ChildHair")
	var gender: String = str(data.gender) if str(data.gender) in ["Boy", "Girl"] else preview_gender
	hair.set_hair_gender(gender)
	hair.set_style(int(data.metadata.get("child_hair_style", 242 if gender == "Girl" else 239)))
	actor.set_crow_horn(bool(data.metadata.get("crow_horn_default", false)))
	if fixture:
		var c = actor.get_node("ChildClothing")
		var g = "g" if gender == "Girl" else "b"
		c.equip_item("child_tee_02")
		c.equip_item("ch_" + g + "_shorts_02")
		c.equip_item("ch_" + g + "_sock_02")
		c.equip_item("ch_" + g + "_shoe_sneaker_01")
		actor.get_node("ChildMouth").set_mouth_id("MOUTH_03")
	actor.scale = Vector2(4, 4)
	actor.z_index = 5
	actor.position = Vector2(1200, 990)
	motor = MOTOR.new()
	motor.name = "ChildGameplayMotor"
	actor.add_child(motor)
	camera = Camera2D.new()
	camera.name = "GameplayCamera"
	camera.zoom = Vector2(0.5, 0.5)
	camera.position = Vector2(0, -32)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(ROOM_SIZE.x)
	camera.limit_bottom = int(ROOM_SIZE.y)
	actor.add_child(camera)
	camera.reset_smoothing()
	shadow = Polygon2D.new()
	shadow.color = Color(0.22, 0.20, 0.17, 0.22)
	shadow.z_index = 0
	shadow.polygon = PackedVector2Array(
		[
			Vector2(-19, 0),
			Vector2(-13, -4),
			Vector2(13, -4),
			Vector2(19, 0),
			Vector2(13, 4),
			Vector2(-13, 4)
		]
	)
	actor.add_child(shadow)
	actor.move_child(shadow, 0)
	interaction = INTERACTION.new()
	interaction.name = "ChildFurnitureInteraction"
	add_child(interaction)
	interaction.setup(actor, "child", motor)
	_build_ui()


func _build_room() -> void:
	furniture_layout = FURNITURE.new()
	furniture_layout.name = "FurnitureTestLayout"
	# Keep the empty layout for movement sorting and age switching.
	furniture_layout.include_fixtures = false
	add_child(furniture_layout)
	for rect in [
		Rect2(-24, -24, ROOM_SIZE.x + 48, 24),
		Rect2(-24, ROOM_SIZE.y, ROOM_SIZE.x + 48, 24),
		Rect2(-24, 0, 24, ROOM_SIZE.y),
		Rect2(ROOM_SIZE.x, 0, 24, ROOM_SIZE.y)
	]:
		_wall(rect)
	queue_redraw()


func _wall(rect: Rect2) -> void:
	var body = StaticBody2D.new()
	body.name = "RoomBoundary"
	var shape = RectangleShape2D.new()
	shape.size = rect.size
	var collision = CollisionShape2D.new()
	collision.shape = shape
	body.position = rect.get_center()
	body.add_child(collision)
	add_child(body)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("c6bea6"))
	for x in range(0, int(ROOM_SIZE.x) + 1, 100):
		draw_line(Vector2(x, 0), Vector2(x, ROOM_SIZE.y), Color("b6ad95"), 1)
	for y in range(0, int(ROOM_SIZE.y) + 1, 100):
		draw_line(Vector2(0, y), Vector2(ROOM_SIZE.x, y), Color("b6ad95"), 1)
	draw_rect(Rect2(Vector2(2, 2), ROOM_SIZE - Vector2(4, 4)), Color("526f68"), false, 8)


func _label(parent: Node, text: String, pos: Vector2, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _panel(parent: Node, pos: Vector2, size: Vector2) -> NinePatchRect:
	var p = NinePatchRect.new()
	p.texture = PANEL
	p.position = pos
	p.size = size
	p.patch_margin_left = 26
	p.patch_margin_right = 26
	p.patch_margin_top = 26
	p.patch_margin_bottom = 26
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _build_ui() -> void:
	var layer = CanvasLayer.new()
	layer.name = "DevelopmentHUD"
	add_child(layer)
	var p = _panel(layer, Vector2(18, 16), Vector2(540, 140))
	_label(p, "CHILD MOVEMENT TEST ROOM", Vector2(20, 14), 16, Color("49382c"))
	debug_label = _label(p, "", Vector2(20, 42), 14, Color("49382c"))
	_label(
		p,
		"WASD / arrows: move · F4: Child / Toddler",
		Vector2(20, 105),
		14,
		Color("49382c")
	)
	var note = _panel(layer, Vector2(18, 650), Vector2(1244, 54))
	demo_label = _label(
		note,
		"Movement preview · F4 to switch age · Esc to return to New Life",
		Vector2(18, 15),
		16,
		Color("49382c")
	)
	var back = Button.new()
	back.name = "BackToMenuButton"
	back.text = "BACK TO MENU"
	back.position = Vector2(1040, 20)
	back.size = Vector2(220, 34)
	back.focus_mode = Control.FOCUS_NONE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state in ["normal", "hover", "pressed"]:
		var style = StyleBoxTexture.new()
		style.texture = load("res://assets/ui/dubyuchi_inventory/button_" + state + ".png")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_texture_margin(side, 6)
		back.add_theme_stylebox_override(state, style)
	for color in ["font_color", "font_hover_color", "font_pressed_color"]:
		back.add_theme_color_override(color, Color("49382c"))
	back.add_theme_font_size_override("font_size", 14)
	back.pressed.connect(_return_to_menu)
	layer.add_child(back)


func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/new_life.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F4:
			switch_age("toddler" if active_age == "child" else "child")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E:
			var control = interaction if active_age == "child" else toddler_interaction
			if control.busy:
				control.requested_finish = true
			else:
				var nearest: Node2D
				var distance := 260.0
				var chosen_side := "left"
				for item in furniture_layout.fixtures:
					var entry: Vector2 = item.anchor_position("StandPoint")
					var side := "left"
					if active_age == "child" and str(item.name) == "BED_01":
						side = (
                            "left"
							if control.adapter.foot_position().x < item.global_position.x
							else "right"
						)
						if side == "left":
							entry.x = (
								item.global_position.x - absf(entry.x - item.global_position.x)
							)
					var d = control.adapter.foot_position().distance_to(entry)
					if d < distance and item.interaction_profile(active_age).available:
						nearest = item
						distance = d
						chosen_side = side
				if nearest:
					control.request(nearest, chosen_side)
			get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		furniture_layout.toggle_debug()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _process(_delta: float) -> void:
	if not is_instance_valid(motor):
		return
	furniture_layout.sort_with_actor(actor if active_age == "child" else toddler)
	debug_label.text = (
        "CHILD   |   %s   |   SPEED %.0f   |   ON FLOOR %s\nWalk 40   Run 133   Jump −340   |   Height %.1f"
		% [motor.state, motor.ground_speed, str(motor.grounded), motor.height]
	)
	shadow.scale = Vector2.ONE * (1.0 - clampf(motor.height / 240.0, 0.0, 0.35))


func switch_age(age: String):
	if interaction.busy or (toddler_interaction != null and toddler_interaction.busy):
		return
	var old_foot = (
		actor.global_position
		if active_age == "child"
		else toddler_interaction.adapter.foot_position()
	)
	if age == "toddler" and toddler == null:
		toddler = load("res://scenes/player_character.tscn").instantiate()
		toddler.name = "ApprovedToddler"
		toddler.sync_age_with_time_manager = false
		toddler.age = 3
		toddler.hair_gender = "Boy"
		toddler.movement_enabled = true
		toddler.skin_tone = actor.SKIN_TONES[2]
		add_child(toddler)
		toddler.scale = Vector2.ONE * 4
		toddler.equip_modular_clothing_item("bsh01_tan_button_chino_shorts")
		toddler_interaction = INTERACTION.new()
		toddler_interaction.name = "ToddlerFurnitureInteraction"
		add_child(toddler_interaction)
		toddler_interaction.setup(toddler, "toddler")
	active_age = age
	actor.visible = age == "child"
	motor.set_physics_process(age == "child")
	motor.set_process_unhandled_key_input(age == "child")
	actor.get_node("FootCollision").set_deferred("disabled", age != "child")
	if toddler:
		toddler.visible = age == "toddler"
		toddler.set_physics_process(age == "toddler")
		toddler.body_collision.set_deferred("disabled", age != "toddler")
	if age == "toddler":
		toddler_interaction.adapter.set_foot_position(old_foot)
	else:
		actor.global_position = old_foot
	camera.reparent(actor if age == "child" else toddler, false)
	camera.position = Vector2(0, -32)
	camera.reset_smoothing()
