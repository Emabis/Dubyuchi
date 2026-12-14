extends RefCounted
## Optional catalog browser; the reusable character owns selection and save data.
var controller: Node
var room: Node
var panel: Control
var list: VBoxContainer
var status: Label
var slot: String = "shirt"
var footwear_category: String = ""
var footwear_filter: OptionButton
var hood_button: Button


func setup(host: Node, root: Control, clothing: Node) -> void:
	controller = clothing
	room = host
	var launch = HBoxContainer.new()
	launch.position = Vector2(20, 584)
	root.add_child(launch)
	room.button(
		launch,
		"FEMALE CLOTHING",
		func():
			var male_panel = root.get_node_or_null("MaleClothingLibrary")
			if male_panel != null:
				male_panel.hide()
			controller.hair.set_hair_gender("Girl")
			panel.visible = not panel.visible
			refresh(),
		230
	)
	panel = NinePatchRect.new()
	panel.name = "FemaleClothingLibrary"
	panel.texture = room.PANEL
	panel.position = Vector2(520, 142)
	panel.size = Vector2(740, 490)
	panel.z_index = 10
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_patch_margin(side, 26)
	root.add_child(panel)
	var layout = VBoxContainer.new()
	layout.position = Vector2(24, 18)
	layout.size = Vector2(692, 454)
	panel.add_child(layout)
	var header = HBoxContainer.new()
	layout.add_child(header)
	room.button(header, "FEMALE LIBRARY · " + str(controller.Catalog.ids().size()), func(): refresh(), 260)
	room.button(header, "FRONT", func(): controller.hair.set_back_view(false), 100)
	room.button(header, "BACK", func(): controller.hair.set_back_view(true), 100)
	room.button(header, "CLOSE", func(): panel.hide(), 100)
	var tabs = HBoxContainer.new()
	layout.add_child(tabs)
	for category in ["shirt", "bottoms", "dress", "outerwear", "footwear"]:
		var target: String = category
		room.button(
			tabs,
			target.to_upper(),
			func():
				slot = target
				refresh(),
			125
		)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(680, 230)
	layout.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var actions = HBoxContainer.new()
	layout.add_child(actions)
	room.button(actions, "REMOVE SELECTED SLOT", func(): controller.unequip_slot(slot), 260)
	room.button(
		actions, "HOOD UP / DOWN", func(): controller.set_hood_up(not controller.hood_up), 240
	)
	hood_button = actions.get_child(1) as Button
	footwear_filter = OptionButton.new()
	footwear_filter.name = "FootwearCategory"
	footwear_filter.custom_minimum_size = Vector2(240, 32)
	footwear_filter.add_item("ALL SHOES")
	for category_name in ["Sneakers", "Flats and Mary Janes", "Boots", "Heels and Platforms", "Sandals", "Winter Shoes"]:
		footwear_filter.add_item(category_name)
	footwear_filter.item_selected.connect(
		func(index: int):
			footwear_category = "" if index == 0 else footwear_filter.get_item_text(index)
			refresh()
	)
	actions.add_child(footwear_filter)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(676, 75)
	status.add_theme_color_override("font_color", Color("49382c"))
	layout.add_child(status)
	controller.changed.connect(refresh)
	panel.hide()
	refresh()


func refresh() -> void:
	if list == null:
		return
	hood_button.visible = slot != "footwear"
	footwear_filter.visible = slot == "footwear"
	for child in list.get_children():
		# A garment button may still be emitting pressed during this refresh.
		# Detach it now, then delete it safely after its callback finishes.
		list.remove_child(child)
		child.queue_free()
	for id in controller.get_available_item_ids(slot):
		var garment: String = id
		var item = controller.Catalog.get_item(id)
		if slot == "footwear" and not footwear_category.is_empty() and item.get("shoe_category", "") != footwear_category:
			continue
		var mark = "[WORN] " if controller.equipped.get(slot, "") == id else ""
		room.button(list, mark + item.label, func(): controller.equip_item(garment), 648)
	status.text = (
        "Female: Teen · Adult · Middle-aged · Elder\n"
		+ (
			" | ".join(controller.equipped.values())
			if not controller.equipped.is_empty()
			else "No library garment selected"
		)
	)
	if not controller.is_eligible():
		status.text = "Female clothing only. Use the Girl mannequin filter or bind a female character."
