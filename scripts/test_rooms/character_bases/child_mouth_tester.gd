extends "res://scripts/test_rooms/character_bases/base_tester.gd"
## Mouth controls for the existing Child room; shared room behavior is inherited.
const MouthController = preload("res://scripts/characters/child/child_mouth.gd")

var _mouth: Node
var _mouth_label: Label
var _mouth_choices: OptionButton


func _ready() -> void:
	super._ready()
	if stage != "child" and not lineup:
		return
	_ensure_child_mouth_controls()


func _ensure_child_mouth_controls() -> Control:
	# The appearance extension uses this exact panel. Build and bind it before
	# returning it, including when an earlier/partial room skipped mouth setup.
	var root: Control = get_node_or_null("TesterUI/Root")
	if root == null:
		push_error("Child mouth controls: the base room UI has not initialized.")
		return null
	if not is_instance_valid(_mouth):
		for actor in actors:
			if actor.get("life_stage") != "child":
				continue
			_mouth = actor.get_node_or_null("ChildMouth")
			if _mouth == null:
				_mouth = MouthController.new()
				_mouth.name = "ChildMouth"
				actor.add_child(_mouth)
			break
	if not is_instance_valid(_mouth) or not _mouth.has_method("get_mouth_index"):
		push_error("Child mouth controls: the ChildMouth controller could not initialize.")
		return null
	var panel: Control = root.get_node_or_null("ChildMouthControls")
	if panel != null:
		_mouth_choices = panel.get_node_or_null("MouthChoices") as OptionButton
		for child in panel.get_children():
			if child is Label:
				_mouth_label = child
				break
		if _mouth_choices == null or not is_instance_valid(_mouth_label):
			panel.free()
			panel = null
	if panel == null:
		_build_mouth_controls()
		panel = root.get_node_or_null("ChildMouthControls")
	if not _mouth.changed.is_connected(_refresh_mouth_controls):
		_mouth.changed.connect(_refresh_mouth_controls)
	_refresh_mouth_controls()
	return panel


func _build_mouth_controls() -> void:
	var root: Control = get_node("TesterUI/Root")
	var box := VBoxContainer.new()
	box.name = "ChildMouthControls"
	box.position = Vector2(760, 242)
	box.custom_minimum_size = Vector2(430, 0)
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	_mouth_label = Label.new()
	_mouth_label.add_theme_color_override("font_color", Color("293e43"))
	box.add_child(_mouth_label)
	_mouth_choices = OptionButton.new()
	_mouth_choices.name = "MouthChoices"
	_mouth_choices.custom_minimum_size = Vector2(430, 32)
	_mouth_choices.focus_mode = Control.FOCUS_NONE
	_mouth_choices.add_theme_color_override("font_color", Color("49382c"))
	_mouth_choices.add_theme_color_override("font_hover_color", Color("49382c"))
	for pair in [["normal", NORMAL], ["hover", HOVER], ["pressed", PRESSED]]:
		var style := StyleBoxTexture.new()
		style.texture = pair[1]
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_texture_margin(side, 6)
		_mouth_choices.add_theme_stylebox_override(pair[0], style)
	for index in MouthController.MOUTH_IDS.size():
		_mouth_choices.add_item("%02d  %s" % [index + 1, MouthController.MOUTH_NAMES[index]])
	_mouth_choices.item_selected.connect(_select_mouth)
	box.add_child(_mouth_choices)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	button(row, "PREV MOUTH", _previous_mouth, 140)
	button(row, "NEXT MOUTH", _next_mouth, 140)
	for control in row.get_children():
		control.focus_mode = Control.FOCUS_NONE


func _select_mouth(index: int) -> void:
	_mouth.call("set_mouth_id", MouthController.MOUTH_IDS[index])


func _previous_mouth() -> void:
	_mouth.call("cycle_mouth", -1)


func _next_mouth() -> void:
	_mouth.call("cycle_mouth", 1)


func _refresh_mouth_controls() -> void:
	if not is_instance_valid(_mouth_choices) or not is_instance_valid(_mouth_label):
		return
	_mouth_choices.select(int(_mouth.call("get_mouth_index")))
	_mouth_label.text = "CHILD MOUTH"
	if bool(_mouth.call("is_back_view")):
		_mouth_label.text += " — hidden in back view"
