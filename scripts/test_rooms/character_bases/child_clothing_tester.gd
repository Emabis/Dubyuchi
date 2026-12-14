extends "res://scripts/test_rooms/character_bases/child_appearance_tester.gd"
## Child clothing controls with independent garment selection.
var _outerwear: Node
var _outerwear_choices: OptionButton
var _outerwear_ids: Array[String] = []
var _hood_button: Button
var _hoodie_button: Button
var _clothing: Node
var _shirt_choices: OptionButton
var _shirt_ids: Array[String] = []
var _wardrobe_panel: NinePatchRect
var _slot_choices: Dictionary = {}
var _slot_ids: Dictionary = {}


func _ready() -> void:
	super._ready()
	for actor in actors:
		if actor.get("life_stage") == "child":
			_clothing = actor.get_node_or_null("ChildClothing")
			break
	if _clothing == null:
		return
	var box := VBoxContainer.new()
	box.name = "ChildShirtControls"
	box.position = Vector2(760, 550)
	box.add_theme_constant_override("separation", 6)
	get_node("TesterUI/Root").add_child(box)
	var label := Label.new()
	label.text = "CHILD TOPS · T-SHIRTS / LONG SLEEVES / HOODIES"
	label.add_theme_color_override("font_color", Color("293e43"))
	box.add_child(label)
	_shirt_choices = OptionButton.new()
	_shirt_choices.name = "ShirtChoices"
	_shirt_choices.custom_minimum_size = Vector2(430, 32)
	_shirt_choices.focus_mode = Control.FOCUS_NONE
	_shirt_choices.get_popup().max_size = Vector2i(600, 480)
	_shirt_choices.add_theme_color_override("font_color", Color("49382c"))
	_shirt_choices.add_theme_color_override("font_hover_color", Color("49382c"))
	for pair in [["normal", NORMAL], ["hover", HOVER], ["pressed", PRESSED]]:
		var style := StyleBoxTexture.new()
		style.texture = pair[1]
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_texture_margin(side, 6)
		_shirt_choices.add_theme_stylebox_override(pair[0], style)
	box.add_child(_shirt_choices)
	_shirt_choices.item_selected.connect(_select_shirt)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	button(row, "PREV SHIRT", func(): _cycle_shirt(-1), 100)
	button(row, "NEXT SHIRT", func(): _cycle_shirt(1), 100)
	button(row, "REMOVE", func(): _clothing.unequip_slot("shirt"), 80)
	button(row, "HOOD DOWN", func(): _clothing.set_hood_up(not _clothing.is_hood_up()), 140)
	_hoodie_button = row.get_child(3)
	for control in row.get_children():
		control.focus_mode = Control.FOCUS_NONE
	_clothing.connect("changed", _refresh_shirt_controls)
	_refresh_shirt_controls()
	_build_outerwear_controls()
	_build_separate_controls()
	_clothing.changed.connect(_refresh_separate_controls)
	_refresh_separate_controls()


func _refresh_shirt_controls() -> void:
	_shirt_ids = _clothing.get_available_item_ids()
	_shirt_choices.clear()
	_shirt_choices.add_item("No shirt")
	for id: String in _shirt_ids:
		var item: Dictionary = _clothing.catalog.get_item_data(id)
		var category := (
			"Shared" if item.allowed_genders.size() == 2 else str(item.allowed_genders[0])
		)
		var kind := (
            "Hoodie"
			if item.category == "hoodies"
			else ("Long sleeve" if item.category == "long_sleeves" else "T-shirt")
		)
		if item.category == "seasonal_shirt":
			kind = str(item.season).capitalize() + " top"
		_shirt_choices.add_item("%s  %s · %s" % [kind, item.label, category])
		_shirt_choices.set_item_tooltip(_shirt_choices.item_count - 1, str(item.get("code", id)))
	_shirt_choices.select(_shirt_ids.find(_clothing.get_equipped_items().shirt) + 1)
	_refresh_hoodie_button()


func _select_shirt(index: int) -> void:
	if index == 0:
		_clothing.unequip_slot("shirt")
	else:
		_clothing.equip_item(_shirt_ids[index - 1])


func _cycle_shirt(direction: int) -> void:
	var index := _shirt_ids.find(_clothing.get_equipped_items().shirt)
	_clothing.equip_item(_shirt_ids[posmod(index + direction, _shirt_ids.size())])


func _build_outerwear_controls() -> void:
	_outerwear = _clothing.get_parent().get_node_or_null("ChildOuterwear")
	if _outerwear == null:
		return
	var box := VBoxContainer.new()
	box.name = "ChildOuterwearControls"
	box.position = Vector2(24, 150)
	box.add_theme_constant_override("separation", 6)
	get_node("TesterUI/Root").add_child(box)
	var label := Label.new()
	label.text = "CHILD OUTERWEAR · WINTER JACKETS"
	label.add_theme_color_override("font_color", Color("293e43"))
	box.add_child(label)
	_outerwear_choices = OptionButton.new()
	_outerwear_choices.name = "OuterwearChoices"
	_outerwear_choices.custom_minimum_size = Vector2(430, 32)
	_outerwear_choices.focus_mode = Control.FOCUS_NONE
	_outerwear_choices.add_theme_color_override("font_color", Color("49382c"))
	_outerwear_choices.add_theme_color_override("font_hover_color", Color("49382c"))
	for pair in [["normal", NORMAL], ["hover", HOVER], ["pressed", PRESSED]]:
		var style := StyleBoxTexture.new()
		style.texture = pair[1]
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_texture_margin(side, 6)
		_outerwear_choices.add_theme_stylebox_override(pair[0], style)
	box.add_child(_outerwear_choices)
	_outerwear_choices.item_selected.connect(_select_outerwear)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	button(row, "HOOD DOWN", func(): _outerwear.set_hood_up(not _outerwear.is_hood_up()), 150)
	_hood_button = row.get_child(0)
	button(row, "REMOVE JACKET", func(): _outerwear.unequip_slot(), 180)
	for control in row.get_children():
		control.focus_mode = Control.FOCUS_NONE
	_outerwear.connect("changed", _refresh_outerwear_controls)
	_refresh_outerwear_controls()


func _refresh_outerwear_controls() -> void:
	_outerwear_ids = _outerwear.get_available_item_ids()
	_outerwear_choices.clear()
	_outerwear_choices.add_item("No outerwear")
	for id: String in _outerwear_ids:
		var item: Dictionary = _outerwear.catalog.get_item_data(id)
		_outerwear_choices.add_item("%s  %s" % [item.code, item.label])
	_outerwear_choices.select(_outerwear_ids.find(_outerwear.get_item_id()) + 1)
	_hood_button.text = "HOOD UP" if _outerwear.is_hood_up() else "HOOD DOWN"
	_hood_button.disabled = _outerwear.get_item_id().is_empty()
	_refresh_hoodie_button()


func _select_outerwear(index: int) -> void:
	if index == 0:
		_outerwear.unequip_slot()
	else:
		_outerwear.equip_item(_outerwear_ids[index - 1])


func _refresh_hoodie_button() -> void:
	if _hoodie_button == null:
		return
	var is_hoodie: bool = not _clothing.get_hoodie_data().is_empty()
	var jacket_equipped: bool = _outerwear != null and not _outerwear.get_item_id().is_empty()
	_hoodie_button.visible = is_hoodie
	_hoodie_button.text = "HOOD UP" if _clothing.is_hood_up() else "HOOD DOWN"
	_hoodie_button.disabled = jacket_equipped
	_hoodie_button.tooltip_text = (
        "The winter jacket controls the visible hood while equipped."
		if jacket_equipped
		else "Raise or lower the casual hoodie hood."
	)


func _build_separate_controls() -> void:
	var ui: Control = get_node("TesterUI/Root")
	var launcher := HBoxContainer.new()
	launcher.position = Vector2(24, 260)
	ui.add_child(launcher)
	button(
		launcher,
		"SEPARATE CLOTHING",
		func(): _wardrobe_panel.visible = not _wardrobe_panel.visible,
		260
	)
	_wardrobe_panel = NinePatchRect.new()
	_wardrobe_panel.name = "SeparateClothingPanel"
	_wardrobe_panel.texture = PANEL
	_wardrobe_panel.position = Vector2(550, 140)
	_wardrobe_panel.size = Vector2(700, 490)
	_wardrobe_panel.patch_margin_left = 26
	_wardrobe_panel.patch_margin_right = 26
	_wardrobe_panel.patch_margin_top = 26
	_wardrobe_panel.patch_margin_bottom = 26
	_wardrobe_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(_wardrobe_panel)
	var box := VBoxContainer.new()
	box.position = Vector2(22, 16)
	box.size = Vector2(656, 450)
	box.add_theme_constant_override("separation", 12)
	_wardrobe_panel.add_child(box)
	var title := Label.new()
	title.text = "CHILD CLOTHING · CHOOSE EACH PIECE"
	title.add_theme_color_override("font_color", Color("49382c"))
	box.add_child(title)
	var row := HBoxContainer.new()
	box.add_child(row)
	button(
		row, "FRONT", func(): _clothing.get_parent().get_node("ChildHair").set_back_view(false), 110
	)
	button(
		row, "BACK", func(): _clothing.get_parent().get_node("ChildHair").set_back_view(true), 110
	)
	button(row, "CLOSE", func(): _wardrobe_panel.hide(), 110)
	for pair in [
		["shirt", "TOP"],
		["bottoms", "PANTS / SKIRTS"],
		["dress", "DRESS / OVERALLS"],
		["cardigan", "CARDIGAN / VEST"],
		["tights", "TIGHTS"],
		["shoes", "SHOES"]
	]:
		var slot: String = pair[0]
		var line := HBoxContainer.new()
		box.add_child(line)
		var label := Label.new()
		label.text = pair[1]
		label.custom_minimum_size.x = 165
		label.add_theme_color_override("font_color", Color("49382c"))
		line.add_child(label)
		var choices := OptionButton.new()
		choices.custom_minimum_size = Vector2(460, 36)
		choices.focus_mode = Control.FOCUS_NONE
		choices.get_popup().max_size = Vector2i(630, 480)
		choices.add_theme_color_override("font_color", Color("49382c"))
		choices.add_theme_color_override("font_hover_color", Color("49382c"))
		for state in [["normal", NORMAL], ["hover", HOVER], ["pressed", PRESSED]]:
			var style := StyleBoxTexture.new()
			style.texture = state[1]
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				style.set_texture_margin(side, 6)
			choices.add_theme_stylebox_override(state[0], style)
		line.add_child(choices)
		_slot_choices[slot] = choices
		choices.item_selected.connect(
			func(index: int):
				if index == 0:
					_clothing.unequip_slot(slot)
				else:
					_clothing.equip_item(_slot_ids[slot][index - 1])
		)
	var hint := Label.new()
	hint.text = "Mix seasons freely. Shoes are always selected separately."
	hint.add_theme_color_override("font_color", Color("49382c"))
	box.add_child(hint)
	_wardrobe_panel.hide()


func _refresh_separate_controls() -> void:
	var equipped: Dictionary = _clothing.get_equipped_items()
	for slot: String in _slot_choices:
		var choices: OptionButton = _slot_choices[slot]
		var ids: Array[String] = _clothing.get_available_for_slot(slot)
		_slot_ids[slot] = ids
		choices.clear()
		choices.add_item("None")
		for id: String in ids:
			var item: Dictionary = _clothing.catalog.get_item_data(id)
			choices.add_item(str(item.get("season", "")).capitalize() + "  " + item.label)
			choices.set_item_tooltip(choices.item_count - 1, str(item.get("code", id)))
		choices.select(ids.find(equipped[slot]) + 1)
