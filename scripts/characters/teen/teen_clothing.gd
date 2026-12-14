extends Node2D
## Teen shirt slot uses the established per-part clothing/joint convention.
signal changed
const Art = preload("res://scripts/characters/teen/teen_shirt_art.gd")
const BoyArt = preload("res://scripts/characters/teen/teen_boy_shirt_art.gd")
var _hair_z: Array = []
var actor: Node2D
var body: Node
var hair: Node
var layers: Dictionary = {}
var shirt_id: String = ""
var _bound_data: Resource
var _refreshing := false
var _external_upper: bool = false
var _external_lower: bool = false


func _ready() -> void:
	actor = get_parent()
	if actor.life_stage != "teen":
		return
	if actor.is_node_ready():
		_bind()
	else:
		actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _bind() -> void:
	body = actor.get_node("BodyVariants")
	hair = actor.get_node("AgeHair")
	_hair_z = [hair.front.z_index, hair.back.z_index]
	for part in Art.PARTS:
		var original: Sprite2D = actor.parts[part]
		var sprite = Sprite2D.new()
		sprite.name = "TeenShirt_" + part
		sprite.centered = false
		sprite.position = original.position
		sprite.texture_filter = TEXTURE_FILTER_NEAREST
		sprite.z_index = 1
		original.get_parent().add_child(sprite)
		layers[part] = sprite
	actor.appearance_changed.connect(_on_appearance_changed)
	body.changed.connect(_refresh)
	hair.changed.connect(_refresh)
	_on_appearance_changed()


func get_available_item_ids(category: String = "") -> Array:
	if category not in ["", "tshirts"]:
		return []
	return (Art.IDS if hair.hair_gender == "Girl" else BoyArt.IDS).duplicate()


func get_equipped_items() -> Dictionary:
	return {"shirt": shirt_id}


func equip_item(id: String) -> bool:
	if id not in get_available_item_ids():
		return false
	var female = actor.get_node_or_null("FemaleClothing")
	if female != null:
		female.clear_upper_for_legacy()
	var male = actor.get_node_or_null("MaleClothing")
	if male != null and hair.hair_gender == "Boy":
		male.clear_upper_for_legacy()
	shirt_id = id
	_save_selection()
	_refresh()
	return true


func unequip_slot(slot: String) -> bool:
	if slot != "shirt":
		return false
	shirt_id = ""
	_save_selection()
	_refresh()
	return true


func set_fit_preset(label: String) -> bool:
	if not Art.FITS.has(label):
		return false
	return body.set_body_size(Art.FITS[label])


func get_fit_label() -> String:
	var size = body.body_size if body.enabled else "Flat"
	for label in Art.FITS:
		if Art.FITS[label] == size:
			return label
	return size  # Preserve existing legacy sizes; never silently remap an existing body.


func _save_selection() -> void:
	if actor.character_data == null:
		return
	actor.character_data.metadata["teen_clothing"] = get_equipped_items()
	actor.character_data.emit_changed()


func _on_appearance_changed() -> void:
	var data: Resource = actor.character_data
	if data != _bound_data:
		_bound_data = data
		shirt_id = ""
		if data != null:
			var saved = data.metadata.get("teen_clothing", {})
			if saved is Dictionary and saved.get("shirt", "") in Art.IDS + BoyArt.IDS:
				shirt_id = saved.shirt
	_refresh()


func set_external_coverage(upper: bool, lower: bool) -> void:
	if _external_upper == upper and _external_lower == lower:
		return
	_external_upper = upper
	_external_lower = lower
	_refresh()


func _refresh() -> void:
	if _refreshing or layers.is_empty():
		return
	_refreshing = true
	var boy = shirt_id in BoyArt.IDS and hair.hair_gender == "Boy"
	var active = (
		(boy or (shirt_id in Art.IDS and hair.hair_gender == "Girl")) and not _external_upper and not body._male_upper_clothing_covers
	)
	# Boy template includes the native Neck shoulder row; girl layers stay unchanged.
	if boy and not layers.has("Neck"):
		var original: Sprite2D = actor.parts.Neck
		var sprite = Sprite2D.new()
		sprite.name = "TeenShirt_Neck"
		sprite.centered = false
		sprite.position = original.position
		sprite.texture_filter = TEXTURE_FILTER_NEAREST
		original.get_parent().add_child(sprite)
		layers.Neck = sprite
	elif not boy and layers.has("Neck"):
		layers.Neck.free()
		layers.erase("Neck")
	hair.front.z_index = 4 if boy else _hair_z[0]
	hair.back.z_index = 4 if boy else _hair_z[1]
	# Guard against BodyVariants.changed reentry while changing base coverage.
	var upper = active or _external_upper
	if body._upper_clothing_covers != upper or body._lower_clothing_covers != _external_lower:
		body.set_clothing_coverage(upper, _external_lower)
	var art = (
		BoyArt.build(shirt_id, hair.back_view)
		if boy
		else (
			Art.build(shirt_id, body.body_size if body.enabled else "Flat", body.back_view)
			if active
			else {}
		)
	)
	for part in layers:
		var sprite: Sprite2D = layers[part]
		sprite.texture = art.textures[part] if active else null
		sprite.visible = active
		sprite.self_modulate = Color.WHITE
		sprite.scale = art.get("texture_scale", Vector2.ONE)
		sprite.z_index = 2 if boy else 1
	hair.apply_approved_long_depth()
	_refreshing = false
	changed.emit()
