extends Node
signal changed
const Catalog = preload("res://scripts/characters/approved_hats/hat_catalog.gd")
const Controls = preload("res://scripts/characters/approved_hats/hat_controls.gd")
const ToddlerUpdos = preload("res://scripts/characters/toddler_straight_updos.gd")
var actor: Node2D
var hair: Node
var hat_id := ""
var rear_sprite: Sprite2D
var foreground_sprite: Sprite2D
var back_sprite: Sprite2D
var hat_sprite: Sprite2D
var _joint: Node2D
var _origin := Vector2(-60, -154)
var _joint_origin := Vector2.ZERO
var _last := ""
var _pending := false
var _wearing := false
var _bound: Resource
static func attach(a: Node2D, h: Node = null) -> Node:
	if a.has_node("ApprovedHats"):
		return a.get_node("ApprovedHats")
	var unit = load("res://scripts/characters/approved_hats/hat_controller.gd").new()
	unit.name = "ApprovedHats"
	unit.actor = a
	unit.hair = h
	a.add_child(unit)
	return unit
func _ready() -> void:
	add_to_group("approved_hat_users")
	_joint = actor.joints.HeadJoint if hair != null else actor.get_node("Skeleton/HeadJoint")
	if hair == null:
		_origin = Vector2(-60, -124)
	_joint_origin = _joint.to_local(actor.to_global(_origin))
	rear_sprite = Sprite2D.new()
	rear_sprite.name = "ApprovedHatRearHair"
	actor.add_child(rear_sprite)
	for title in ["ApprovedHatForeground", "ApprovedHatBackHair", "ApprovedHat"]:
		var s := Sprite2D.new()
		s.name = title
		s.z_index = 2 if hair != null else (9 if title == "ApprovedHat" else 7)
		_joint.add_child(s)
		if title == "ApprovedHatForeground":
			foreground_sprite = s
		elif title == "ApprovedHatBackHair":
			back_sprite = s
		else:
			hat_sprite = s
	for s in [rear_sprite, foreground_sprite, back_sprite, hat_sprite]:
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.hide()
	if hair != null:
		hair.changed.connect(request_refresh)
		actor.appearance_changed.connect(request_refresh)
		var face := actor.get_node_or_null("ChildAppearanceRestored")
		if face != null:
			face.changed.connect(request_refresh)
	request_refresh()
func _toddler_front_source() -> String:
	var s: Sprite2D = actor.elf_hair_front if actor.species == "Elf" else actor.human_hair_front
	return "" if s.texture == null else s.texture.resource_path
func _record_key() -> String:
	if hair != null:
		return str(actor.life_stage) + "__" + str(hair.style_id())
	var source := _toddler_front_source()
	var regular: Dictionary = preload("res://scripts/characters/toddler_regular_wavy.gd").record(actor, actor.species)
	if regular.is_empty():
		regular = preload("res://scripts/characters/toddler_classic_straight.gd").record(actor, actor.species)
	if not regular.is_empty():
		source = regular.source_front
	elif ToddlerUpdos.active_number(actor, actor.species) > 0:
		var definition: Dictionary = actor._elf_updo_hair_definition(actor.elf_hair_style_index - actor.ELF_UPDO_HAIR_START_INDEX) if actor.species == "Elf" else actor._human_updo_hair_definition(actor.human_hair_style_index - actor.HUMAN_UPDO_HAIR_START_INDEX)
		source = definition.front_layer
	return str(Catalog.data().toddler_sources.get(source, ""))
func _color() -> String:
	if hair == null:
		return str(actor.hair_color_name).replace("Blond", "Blonde")
	var face := actor.get_node_or_null("ChildAppearanceRestored")
	if face != null:
		return str(face.hair_color)
	return "Brown" if actor.life_stage == "child" else str(hair.hair_color)
func _back_view() -> bool:
	return bool(hair.back_view) if hair != null else bool(actor._elf_hair_back_view_enabled if actor.species == "Elf" else actor._human_hair_back_view_enabled)
func _hood_up() -> bool:
	if hair == null:
		return actor.is_hood_up()
	var c := actor.get_node_or_null("FemaleClothing")
	var child := actor.get_node_or_null("ChildOuterwear")
	return (c != null and bool(c.hood_up)) or (child != null and bool(child._effective_hood_up))
func _data() -> Resource:
	if hair != null:
		return actor.character_data
	if actor.name == "Player" or actor.sync_age_with_time_manager:
		var global := get_tree().root.get_node_or_null("GlobalData")
		return global.call("get_current_character") if global != null else null
	return null
func _process(_dt: float) -> void:
	var scene := get_tree().current_scene
	if scene != null and (scene == actor or scene.is_ancestor_of(actor)) and not scene.has_node("ApprovedHatControls"):
		var ui := Controls.new()
		ui.name = "ApprovedHatControls"
		scene.add_child(ui)
	var d := _data()
	if d != _bound:
		_bound = d
		var saved := str(d.metadata.get("approved_hat_id", "")) if d != null else ""
		hat_id = saved if Catalog.valid_hat(saved) else ""
		_last = ""
	var stamp := "%s|%s|%s|%s|%s" % [hat_id, _record_key(), _color(), _back_view(), _hood_up()]
	if stamp != _last:
		_last = stamp
		refresh()
	if _wearing:
		_hide_legacy()
		var ref = rear_sprite.get_meta("ref") if rear_sprite.has_meta("ref") else null
		rear_sprite.position = actor.to_local(_joint.to_global(_joint_origin)) + _offset(ref)
func equip(id: String, persist: bool = true) -> bool:
	if not Catalog.valid_hat(id) or (not id.is_empty() and not Catalog.data().records.has(_record_key())):
		return false
	hat_id = id
	_bound = _data()
	if persist and _bound != null:
		_bound.metadata["approved_hat_id"] = id
		_bound.emit_changed()
	actor.set_meta("approved_hat_id", id)
	_last = ""
	refresh()
	changed.emit()
	return true
func export_traits() -> Dictionary:
	return {"approved_hat_id": hat_id}
func import_traits(values: Dictionary) -> bool:
	return equip(str(values.get("approved_hat_id", "")))
func request_refresh() -> void:
	if not _pending:
		_pending = true
		call_deferred("_queued")
func _queued() -> void:
	_pending = false
	_last = ""
	refresh()
func _offset(ref: Variant) -> Vector2:
	return Vector2.ZERO if ref == null else Vector2(ref.xy[0], ref.xy[1])
func _assign(s: Sprite2D, ref: Variant, color: String, gray: bool,
		afro_ramp := PackedColorArray(), gray_base := Color.TRANSPARENT) -> void:
	s.texture = Catalog.texture(ref, color, gray, afro_ramp, gray_base)
	s.set_meta("ref", ref)
	s.position = (_joint_origin if s != rear_sprite else actor.to_local(_joint.to_global(_joint_origin))) + _offset(ref)
	s.visible = s.texture != null
func refresh() -> void:
	if hat_sprite == null:
		return
	var key := _record_key()
	if hat_id.is_empty() or not Catalog.data().records.has(key) or _hood_up():
		for s in [rear_sprite, foreground_sprite, back_sprite, hat_sprite]:
			s.hide()
		if _wearing:
			_wearing = false
			actor.move_child(rear_sprite, -1)
			if hair == null:
				actor._update_hair_visibility()
			else:
				hair._refresh()
		return
	var rec: Dictionary = Catalog.data().records[key]
	var color := _color()
	var exact: bool = rec.has("colored") and rec.colored.has(color)
	var fit: Dictionary = rec.colored[color][hat_id] if exact else rec.fits[hat_id]
	var tint := "" if exact else color
	var back := _back_view()
	var afro_ramp := PackedColorArray()
	var legacy_tint := Color.TRANSPARENT
	if hair == null and bool(rec.gray) and ToddlerUpdos.regular_afro_source(_toddler_front_source()):
		afro_ramp = ToddlerUpdos.afro_ramp(actor.hair_color_name)
		legacy_tint = actor.HAIR_PALETTES[actor.hair_color_name]
	_assign(rear_sprite, fit.rear, tint, bool(rec.gray), afro_ramp, legacy_tint)
	_assign(foreground_sprite, fit.foreground, tint, bool(rec.gray), afro_ramp, legacy_tint)
	_assign(back_sprite, fit.back, tint, bool(rec.gray), afro_ramp, legacy_tint)
	_assign(hat_sprite, Catalog.data().hats[hat_id].ages[rec.age]["back" if back else "front"], "", false)
	rear_sprite.visible = rear_sprite.texture != null and not back
	foreground_sprite.visible = foreground_sprite.texture != null and not back
	back_sprite.visible = back_sprite.texture != null and back
	actor.move_child(rear_sprite, 0)
	_wearing = true
	_hide_legacy()
func _hide_legacy() -> void:
	if hair != null:
		for p in ["front", "back", "long_underlay", "short_underlay", "medium_underlay"]:
			var node = hair.get(p)
			if is_instance_valid(node):
				node.hide()
	else:
		for s in [actor.human_hair_back, actor.human_hair_front, actor.human_hair_back_view, actor.human_hair_tie_front, actor.human_hair_tie_back_view, actor.elf_hair_rear, actor.elf_hair_front, actor.elf_hair_back_view, actor.elf_hair_tie_front, actor.elf_hair_tie_back_view]:
			s.hide()
