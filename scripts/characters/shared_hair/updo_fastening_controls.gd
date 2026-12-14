extends CanvasLayer
const Catalog = preload("res://scripts/characters/shared_hair/updo_fastening_catalog.gd")
var users: Array[Node] = []
var target: OptionButton
var styles: OptionButton
var ties: OptionButton
var panel: PanelContainer
var _stamp := ""

func _ready() -> void:
	layer = 25
	var button := Button.new()
	button.text = "HAIR TIES"
	button.position = Vector2(950, 18)
	button.size = Vector2(156, 36)
	add_child(button)
	panel = PanelContainer.new()
	panel.position = Vector2(740, 64)
	panel.custom_minimum_size = Vector2(520, 250)
	add_child(panel)
	var margin := MarginContainer.new()
	for key in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(key, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var label := Label.new()
	label.text = "Updo hairstyle and fastening"
	box.add_child(label)
	target = OptionButton.new()
	styles = OptionButton.new()
	ties = OptionButton.new()
	for item in [target, styles, ties]:
		box.add_child(item)
	var row := HBoxContainer.new()
	box.add_child(row)
	for view in ["Front", "Back"]:
		var action := Button.new()
		action.text = view
		row.add_child(action)
		action.pressed.connect(func():
			if _user() != null: _user().hair.set_back_view(view == "Back"))
	var close := Button.new()
	close.text = "Close"
	row.add_child(close)
	close.pressed.connect(panel.hide)
	button.pressed.connect(func():
		panel.visible = not panel.visible
		if panel.visible: _rebuild())
	target.item_selected.connect(func(_index): _refresh())
	styles.item_selected.connect(_select_style)
	ties.item_selected.connect(_select_tie)
	panel.hide()

func _user() -> Node:
	if target.selected < 0 or target.selected >= users.size() or not is_instance_valid(users[target.selected]):
		return null
	return users[target.selected]

func _process(_delta: float) -> void:
	if panel.visible and _user() != null:
		var stamp := str(_user().hair.style_id()) + "|" + str(_user().fastening_id)
		if stamp != _stamp: _refresh()

func _rebuild() -> void:
	users.clear()
	target.clear()
	var scene := get_tree().current_scene
	for user in get_tree().get_nodes_in_group("updo_fastening_users"):
		if scene != null and (scene == user.actor or scene.is_ancestor_of(user.actor)):
			users.append(user)
			target.add_item(str(user.actor.life_stage).replace("_", " ").capitalize() + " · " + str(user.actor.name))
	target.visible = users.size() > 1
	_refresh()

func _refresh() -> void:
	styles.clear()
	ties.clear()
	if _user() == null: return
	var user := _user()
	styles.add_item("Current hairstyle")
	styles.set_item_metadata(0, "")
	var ids: Array = []
	for rec in Catalog.data().records.values():
		if rec.age == user.actor.life_stage: ids.append(rec.id)
	ids.sort()
	for id in ids:
		styles.add_item(str(id).trim_prefix("CH_UPDO_"))
		styles.set_item_metadata(styles.item_count - 1, id)
		if id == user.hair.style_id(): styles.select(styles.item_count - 1)
	for id in user.available():
		ties.add_item(str(Catalog.data().names[id]))
		ties.set_item_metadata(ties.item_count - 1, id)
		if id == user.fastening_id: ties.select(ties.item_count - 1)
	ties.disabled = ties.item_count < 2
	if ties.item_count == 0: ties.add_item("No assigned updo fastening")
	_stamp = str(user.hair.style_id()) + "|" + str(user.fastening_id)

func _select_style(index: int) -> void:
	if _user() != null and index > 0:
		_user().select_style(str(styles.get_item_metadata(index)))
	_refresh()

func _select_tie(index: int) -> void:
	if _user() != null:
		_user().equip(str(ties.get_item_metadata(index)))
	_refresh()
