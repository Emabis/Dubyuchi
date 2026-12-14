extends Node2D
## Independent Child garments. Native modular layers follow existing body joints.
signal changed
const Catalog = preload("res://scripts/characters/child/child_shirt_catalog.gd")
const PART_NAMES = ["Neck", "Torso", "UpperArmL", "UpperArmR", "LowerArmL", "LowerArmR"]
const SLOTS = ["shirt", "tights", "bottoms", "dress", "cardigan", "shoes"]
const ALL_PARTS = [
	"Neck",
	"Torso",
	"UpperArmL",
	"UpperArmR",
	"LowerArmL",
	"LowerArmR",
	"ThighL",
	"ThighR",
	"CalfL",
	"CalfR",
	"FootL",
	"FootR",
    "Panel"
]
var _slot_layers: Dictionary = {}
var _extra: Dictionary = {"tights": "", "bottoms": "", "dress": "", "cardigan": "", "shoes": ""}
var catalog = Catalog.new()
var layers: Dictionary = {}
var _textures: Dictionary = {}
var _actor: Node2D
var _hair: Node
var _bound_data: Resource
var _shirt: String = "child_tee_01"
var _hood_up: bool = false


func _ready() -> void:
	_actor = get_parent()
	if _actor.get("life_stage") != "child":
		return
	if _actor.is_node_ready():
		_bind()
	else:
		_actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _bind() -> void:
	if not layers.is_empty():
		return
	for slot: String in SLOTS:
		var group: Dictionary = {}
		for part: String in ALL_PARTS:
			var body: Sprite2D = _actor.parts.Torso if part == "Panel" else _actor.parts[part]
			var sprite := Sprite2D.new()
			sprite.name = "ChildClothing_" + slot + "_" + part
			sprite.centered = false
			sprite.position = body.position
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			body.get_parent().add_child(sprite)
			group[part] = sprite
		_slot_layers[slot] = group
	layers = _slot_layers.shirt
	_hair = _actor.get_node_or_null("ChildHair")
	if _hair != null:
		_hair.connect("changed", _on_view_changed)
	_actor.connect("appearance_changed", _on_appearance_changed)
	_on_appearance_changed()
	if _actor.get_node_or_null("ChildOuterwear") == null:
		var outerwear = preload("res://scripts/characters/child/child_outerwear.gd").new()
		outerwear.name = "ChildOuterwear"
		_actor.add_child(outerwear)


func get_gender() -> String:
	return str(_hair.get("hair_gender")) if _hair != null else "Girl"


func get_available_item_ids(category: String = "") -> Array[String]:
	return catalog.get_available_item_ids("shirt", get_gender(), category)


func get_available_for_slot(slot: String) -> Array[String]:
	return catalog.get_available_item_ids(slot, get_gender())


func get_equipped_items() -> Dictionary:
	var result := _extra.duplicate()
	result["shirt"] = _shirt
	return result


func equip_item(item_id: String) -> bool:
	var id := item_id.strip_edges().to_lower()
	if not catalog.has_item(id) or not catalog.can_equip(id, get_gender()):
		return false
	# Resolve the whole item first; a missing asset cannot erase the current shirt.
	var item: Dictionary = catalog.get_item_data(id)
	var slot: String = item.get("slot", "")
	if slot not in SLOTS:
		return false
	for view: String in ["front", "back"]:
		var parts: Dictionary = item.get("parts", {}).get(view, {})
		if parts.is_empty():
			return false
		for part: String in parts:
			if part not in ALL_PARTS or _load_texture(parts[part]) == null:
				return false
	if slot == "shirt":
		_shirt = id
		if item.category != "hoodies":
			_hood_up = false
		if catalog.get_item_data(_extra.dress).get("garment_type", "") == "dress":
			_extra.dress = ""
	else:
		_extra[slot] = id
		if slot == "dress":
			_extra.bottoms = ""
			if item.get("garment_type", "") == "dress":
				_shirt = ""
				_hood_up = false
		elif slot == "bottoms":
			_extra.dress = ""

	_save_selection()
	_refresh()
	return true


func unequip_slot(slot: String) -> bool:
	if slot not in SLOTS:
		return false
	if slot == "shirt":
		_shirt = ""
		_hood_up = false
	else:
		_extra[slot] = ""
	_save_selection()
	_refresh()
	return true


func get_hoodie_data() -> Dictionary:
	var item: Dictionary = catalog.get_item_data(_shirt)
	return item if item.get("category", "") == "hoodies" else {}


func is_hood_up() -> bool:
	return _hood_up and not get_hoodie_data().is_empty()


func set_hood_up(value: bool) -> bool:
	if get_hoodie_data().is_empty():
		return false
	_hood_up = value
	_save_selection()
	_refresh()
	return true


func _save_selection() -> void:
	var data: Resource = _actor.get("character_data")
	if data == null:
		return
	var metadata: Variant = data.get("metadata")
	if metadata is Dictionary:
		metadata["child_clothing"] = get_equipped_items()
		metadata["child_clothing"]["hood_up"] = _hood_up
		_bound_data = data
		data.emit_changed()


func _on_appearance_changed() -> void:
	var data: Resource = _actor.get("character_data")
	if data != _bound_data:
		_bound_data = data
		_shirt = "child_tee_01"
		_hood_up = false
		for slot: String in _extra:
			_extra[slot] = ""
		if data != null:
			var metadata: Variant = data.get("metadata")
			if metadata is Dictionary:
				var saved: Variant = metadata.get("child_clothing", {})
				if saved is Dictionary:
					_shirt = str(saved.get("shirt", "child_tee_01"))
					_hood_up = bool(saved.get("hood_up", false))
					for slot: String in _extra:
						_extra[slot] = str(saved.get(slot, ""))
	_on_view_changed()


func _on_view_changed() -> void:
	var invalid := false
	for slot: String in _extra:
		var id: String = _extra[slot]
		if (
			not id.is_empty()
			and (
				not catalog.can_equip(id, get_gender())
				or catalog.get_item_data(id).get("slot", "") != slot
			)
		):
			_extra[slot] = ""
			invalid = true
	if invalid:
		_save_selection()
	if not _shirt.is_empty() and not catalog.can_equip(_shirt, get_gender()):
		_shirt = "child_tee_01"
		_hood_up = false
		_save_selection()
	_refresh()


func _refresh() -> void:
	if layers.is_empty():
		return
	var view := "back" if _hair != null and bool(_hair.get("back_view")) else "front"
	var selected := get_equipped_items()
	for slot: String in SLOTS:
		var item: Dictionary = catalog.get_item_data(selected[slot])
		var parts: Dictionary = item.get("parts", {}).get(view, {})
		for part: String in ALL_PARTS:
			var sprite: Sprite2D = _slot_layers[slot][part]
			var path: String = str(parts.get(part, ""))
			sprite.texture = null if path.is_empty() else _load_texture(path)
			sprite.visible = sprite.texture != null
	changed.emit()


func _load_texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	var texture: Texture2D
	if ResourceLoader.exists(path, "Texture2D"):
		texture = load(path) as Texture2D
	else:
		var image := Image.new()
		if image.load(path) == OK:
			texture = ImageTexture.create_from_image(image)
	if texture != null:
		_textures[path] = texture
	else:
		push_error("Missing Child shirt layer: " + path)
	return texture


func _exit_tree() -> void:
	for group: Dictionary in _slot_layers.values():
		for sprite: Sprite2D in group.values():
			if is_instance_valid(sprite):
				sprite.queue_free()
