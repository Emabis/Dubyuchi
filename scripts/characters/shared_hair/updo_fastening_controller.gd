extends Node
signal changed
const Catalog = preload("res://scripts/characters/shared_hair/updo_fastening_catalog.gd")
const Controls = preload("res://scripts/characters/shared_hair/updo_fastening_controls.gd")
const SAVE_KEY := "updo_fastening_choices"
var actor: Node2D
var hair: Node
var fastening_id := "none"
var choices: Dictionary = {}
var layers: Dictionary = {}
var _bound: Resource

static func attach(a: Node2D, h: Node) -> Node:
	if a.has_node("UpdoFastenings"):
		return a.get_node("UpdoFastenings")
	var unit = load("res://scripts/characters/shared_hair/updo_fastening_controller.gd").new()
	unit.name = "UpdoFastenings"
	unit.actor = a
	unit.hair = h
	a.add_child(unit)
	return unit

func _ready() -> void:
	add_to_group("updo_fastening_users")
	for key in ["front_rear", "front", "back_rear", "back"]:
		var base: Sprite2D = hair.front if key.begins_with("front") else hair.back
		var sprite := Sprite2D.new()
		sprite.name = "UpdoFastening_" + key
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if key == "front_rear":
			# The review places this layer behind the complete head and body.
			actor.add_child(sprite)
			actor.move_child(sprite, 0)
		else:
			base.get_parent().add_child(sprite)
			base.get_parent().move_child(sprite, base.get_index() if key.ends_with("rear") else base.get_index() + 1)
		layers[key] = sprite
		sprite.hide()
	hair.changed.connect(refresh)
	hair.front.visibility_changed.connect(sync_visibility)
	hair.back.visibility_changed.connect(sync_visibility)
	actor.appearance_changed.connect(refresh)
	refresh()

func current_record() -> Dictionary:
	return Catalog.record(str(actor.life_stage), str(hair.style_id()))

func available() -> Array:
	return current_record().get("variants", {}).keys()

func _sync_data() -> void:
	var resource: Resource = actor.character_data
	if resource != _bound:
		_bound = resource
		choices = {}
		if resource != null and resource.metadata.get(SAVE_KEY, {}) is Dictionary:
			choices = resource.metadata.get(SAVE_KEY, {}).duplicate(true)

func _process(_delta: float) -> void:
	if actor.character_data != _bound:
		refresh()
	sync_visibility()
	var scene := get_tree().current_scene
	if scene != null and (scene == actor or scene.is_ancestor_of(actor)) and not scene.has_node("UpdoFasteningControls"):
		var ui := Controls.new()
		ui.name = "UpdoFasteningControls"
		scene.add_child(ui)

func refresh() -> void:
	if layers.is_empty():
		return
	_sync_data()
	var rec := current_record()
	fastening_id = str(choices.get(hair.style_id(), rec.get("default", "none")))
	if not rec.get("variants", {}).has(fastening_id):
		fastening_id = str(rec.get("default", "none"))
	var variant: Dictionary = rec.get("variants", {}).get(fastening_id, {})
	for key in layers:
		layers[key].texture = null if variant.is_empty() else Catalog.texture(str(variant[key]))
	sync_visibility()
	changed.emit()

func sync_visibility() -> void:
	for key in layers:
		var base: Sprite2D = hair.front if str(key).begins_with("front") else hair.back
		var sprite: Sprite2D = layers[key]
		# Identical head-anchor space and depth; includes clothing and hood visibility.
		if key == "front_rear":
			sprite.transform = actor.global_transform.affine_inverse() * base.global_transform
			sprite.z_index = 0
		else:
			sprite.transform = base.transform
			sprite.z_index = base.z_index
		sprite.visible = sprite.texture != null and base.visible

func equip(id: String) -> bool:
	_sync_data()
	if id not in available():
		return false
	choices[hair.style_id()] = id
	_store()
	refresh()
	return true

func _store() -> void:
	if _bound != null:
		_bound.metadata[SAVE_KEY] = choices.duplicate(true)
		_bound.emit_changed()

func export_traits() -> Dictionary:
	_sync_data()
	return {SAVE_KEY: choices.duplicate(true)}

func import_traits(values: Dictionary) -> bool:
	_sync_data()
	var saved = values.get(SAVE_KEY, {})
	if not saved is Dictionary:
		return false
	choices = {}
	for id in saved:
		var rec := Catalog.record(str(actor.life_stage), str(id))
		if rec.get("variants", {}).has(str(saved[id])):
			choices[id] = str(saved[id])
	_store()
	refresh()
	return true

func select_style(id: String) -> bool:
	var profiles = JSON.parse_string(FileAccess.get_file_as_string("res://resources/characters/shared_hair/fit_profiles.json"))
	if Catalog.record(str(actor.life_stage), id).is_empty() or not profiles.styles.has(id):
		return false
	if actor.life_stage == "child":
		hair.set_hair_gender("Boy" if "_BOY_" in id else "Girl")
		if not hair.set_style(int(profiles.styles[id].index)):
			return false
		if actor.character_data != null:
			actor.character_data.metadata["child_hair_style"] = hair.style_index
			actor.character_data.metadata["hair_style_id"] = id
			actor.character_data.emit_changed()
	else:
		if not hair.set_style_id(id):
			return false
	return true
