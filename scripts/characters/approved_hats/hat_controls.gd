extends CanvasLayer
const Catalog = preload("res://scripts/characters/approved_hats/hat_catalog.gd")
var users: Array[Node] = []
var target: OptionButton
var hats: OptionButton
var panel: PanelContainer
func _ready() -> void:
	layer = 25
	var button := Button.new()
	button.name = "HatsButton"
	button.text = "HATS"
	button.position = Vector2(1120, 18)
	button.size = Vector2(140, 36)
	add_child(button)
	panel = PanelContainer.new()
	panel.position = Vector2(900, 64)
	panel.custom_minimum_size = Vector2(360, 170)
	add_child(panel)
	var margin := MarginContainer.new()
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(k, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var label := Label.new()
	label.text = "Hats"
	box.add_child(label)
	target = OptionButton.new()
	box.add_child(target)
	hats = OptionButton.new()
	box.add_child(hats)
	var close := Button.new()
	close.text = "Close"
	box.add_child(close)
	close.pressed.connect(panel.hide)
	button.pressed.connect(func():
		panel.visible = not panel.visible
		if panel.visible:
			_rebuild())
	target.item_selected.connect(func(_index): _refresh())
	hats.item_selected.connect(_select)
	panel.hide()
func _rebuild() -> void:
	users.clear()
	target.clear()
	var scene := get_tree().current_scene
	for user in get_tree().get_nodes_in_group("approved_hat_users"):
		if scene != null and (scene == user.actor or scene.is_ancestor_of(user.actor)):
			users.append(user)
			var age: String = str(user.actor.life_stage).replace("_", " ") if user.hair != null else "toddler"
			target.add_item(age.capitalize() + " · " + str(user.actor.name))
	target.visible = users.size() > 1
	hats.clear()
	hats.add_item("No hat")
	hats.set_item_metadata(0, "")
	for id in Catalog.data().hats:
		hats.add_item(str(Catalog.data().hats[id].name))
		hats.set_item_metadata(hats.item_count - 1, id)
	_refresh()
func _refresh() -> void:
	if users.is_empty() or target.selected < 0:
		return
	for i in hats.item_count:
		if hats.get_item_metadata(i) == users[target.selected].hat_id:
			hats.select(i)
func _select(index: int) -> void:
	if not users.is_empty() and target.selected >= 0:
		users[target.selected].equip(str(hats.get_item_metadata(index)))
	_refresh()
