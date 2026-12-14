extends "res://scripts/test_rooms/character_bases/child_mouth_tester.gd"
## One appearance extension keeps the restored eyes/colors/brows and approved mouths together.
const Appearance = preload("res://scripts/characters/child/child_appearance_restored.gd")
var appearance: Node
var _eyes_button: Button
var _color_button: Button
var _brow_label: Label


func _ready() -> void:
	super._ready()
	if stage != "child" and not lineup:
		return
	var child: Node2D
	for actor in actors:
		if actor.get("life_stage") == "child":
			child = actor
			break
	if child == null:
		return
	appearance = child.get_node_or_null("ChildAppearanceRestored")
	if appearance == null:
		appearance = Appearance.new()
		appearance.name = "ChildAppearanceRestored"
		child.add_child(appearance)
	_build_appearance_controls()
	appearance.connect("changed", _refresh_appearance)
	child.get_node("ChildHair").connect("changed", _update_child_framing)
	_open_child_hair(child)
	_refresh_appearance()
	_update_child_framing()


func _build_appearance_controls() -> void:
	var mouths: Control = _ensure_child_mouth_controls()
	if mouths == null:
		return
	# Same parchment controls and layout as the supplied eyes/Updo recording.
	hair_panel.position = Vector2(552, 142)
	hair_panel.size = Vector2(700, 180)
	var content: VBoxContainer = hair_panel.get_child(0)
	var colors := HBoxContainer.new()
	colors.name = "EyeHairColors"
	colors.add_theme_constant_override("separation", 10)
	content.add_child(colors)
	button(colors, "EYES: BLUE", _cycle_eye_color, 250)
	button(colors, "HAIR: BROWN", _cycle_hair_color, 360)
	_eyes_button = colors.get_child(0)
	_color_button = colors.get_child(1)
	_eyes_button.focus_mode = Control.FOCUS_NONE
	_color_button.focus_mode = Control.FOCUS_NONE
	var root: Control = get_node("TesterUI/Root")
	var brow_box := VBoxContainer.new()
	brow_box.name = "ChildBrowControls"
	brow_box.position = Vector2(760, 340)
	root.add_child(brow_box)
	_brow_label = Label.new()
	_brow_label.add_theme_color_override("font_color", Color("293e43"))
	brow_box.add_child(_brow_label)
	var brow_row := HBoxContainer.new()
	brow_row.add_theme_constant_override("separation", 8)
	brow_box.add_child(brow_row)
	button(
		brow_row,
		"PREV BROW",
		func(): appearance.set_eyebrow(posmod(appearance.eyebrow_id - 2, 10) + 1),
		112
	)
	button(
		brow_row,
		"NEXT BROW",
		func(): appearance.set_eyebrow(posmod(appearance.eyebrow_id, 10) + 1),
		112
	)
	for b in brow_row.get_children():
		b.focus_mode = Control.FOCUS_NONE
	mouths.position = Vector2(760, 430)
	if child_hint != null:
		child_hint.hide()


func _cycle_eye_color() -> void:
	var index: int = Appearance.EYE_COLORS.find(appearance.eye_color)
	appearance.set_eye_color(Appearance.EYE_COLORS[posmod(index + 1, 5)])


func _cycle_hair_color() -> void:
	var index: int = Appearance.HAIR_COLORS.find(appearance.hair_color)
	appearance.set_hair_color(Appearance.HAIR_COLORS[posmod(index + 1, 7)])


func _refresh_appearance() -> void:
	if _eyes_button == null:
		return
	_eyes_button.text = "EYES: " + str(appearance.eye_color).to_upper()
	_color_button.text = "HAIR: " + str(appearance.hair_color).to_upper()
	_brow_label.text = (
		"BROW %02d · %s" % [appearance.eyebrow_id, Appearance.BROW_NAMES[appearance.eyebrow_id - 1]]
	)


func _update_child_framing() -> void:
	if lineup:
		return
	var hair = _child_hair()
	if hair == null:
		return
	for node in get_children():
		if node is Camera2D:
			node.zoom = (
				Vector2(2, 2)
				if hair.style_index >= 120 and hair.style_index < 200
				else Vector2(3, 3)
			)
			node.position = Vector2(100, -75)


func _close_child_hair() -> void:
	# Closing the hair panel does not remove any facial component or selection.
	super._close_child_hair()
	if child_hint != null:
		child_hint.hide()
