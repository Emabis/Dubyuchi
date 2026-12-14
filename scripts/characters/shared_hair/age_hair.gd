extends Node2D
## One unchanged Child master library, fitted to approved older head silhouettes.
## Existing numeric indices and CH_* identities are inherited, never renamed.
signal changed
const Master = preload("res://scripts/characters/child/child_hair.gd")
const ColorSystem = preload("res://scripts/characters/child/child_appearance_restored.gd")
const Art = preload("res://scripts/characters/foundation/base_art.gd")
const ApprovedShort = preload("res://scripts/characters/shared_hair/approved_short_hair.gd")
const ApprovedMedium = preload("res://scripts/characters/shared_hair/approved_medium_hair.gd")
const ApprovedLong = preload("res://scripts/characters/shared_hair/approved_long_hair.gd")
const ApprovedUpdo = preload("res://scripts/characters/shared_hair/approved_updo_hair.gd")
const FIT_PATH = "res://resources/characters/shared_hair/fit_profiles.json"
static var master_textures: Dictionary = {}
static var shared_profiles: Dictionary = {}
var _bound_data: Resource
var hair_gender := "Girl"
var source_catalog = Master.new()
var color_system = ColorSystem.new()
var actor: CharacterBody2D
var style_index := 0
var hairstyle_id := "CH_SHORT_STRAIGHT_01"
var hair_color := "Brown"
var back_view := false
var front: Sprite2D
var back: Sprite2D
var long_underlay: Sprite2D
var short_underlay: Sprite2D
var medium_underlay: Sprite2D
var fit_profiles: Dictionary


func _ready():
	actor = get_parent() as CharacterBody2D
	assert(actor != null and actor.life_stage in ["teen", "adult", "middle_aged", "elder"])
	_load_profiles()
	if actor.is_node_ready():
		_bind()
	else:
		actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _bind():
	var head: Sprite2D = actor.parts.Head
	var bounds: Rect2i = head.texture.get_image().get_used_rect()
	var crown = head.position + Vector2(bounds.position) + Vector2(bounds.size.x * 0.5, 0)
	for view in ["front", "back"]:
		var anchor = actor.joints.HeadJoint.get_node(
			"HairFrontAnchor" if view == "front" else "HairBackAnchor"
		)
		anchor.position = crown
		anchor.z_index = 1
		var sprite = Sprite2D.new()
		sprite.name = "SharedHair" + view.capitalize()
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anchor.add_child(sprite)
		if view == "front":
			front = sprite
			front.visibility_changed.connect(_sync_medium_visibility)
		else:
			back = sprite
	actor.appearance_changed.connect(_on_actor_changed)
	_on_actor_changed()
	preload("res://scripts/characters/shared_hair/updo_fastening_controller.gd").attach(actor, self)
	preload("res://scripts/characters/approved_hats/hat_controller.gd").attach(actor, self)


func style_id() -> String:
	return hairstyle_id


func set_style_id(id: String) -> bool:
	_load_profiles()
	if not fit_profiles.has(id):
		return false
	hairstyle_id = id
	style_index = int(fit_profiles[id].index)
	_store_traits()
	_refresh()
	return true


func set_back_view(value: bool):
	back_view = value
	_refresh()


func set_hair_color(value: String) -> bool:
	if value not in ColorSystem.HAIR_COLORS:
		return false
	hair_color = value
	_store_traits()
	_refresh()
	return true


func export_hair_traits() -> Dictionary:
	var values := {"hair_style_id": hairstyle_id, "hair_color": hair_color}
	var fastening := actor.get_node_or_null("UpdoFastenings") if actor != null else null
	if fastening != null:
		values.merge(fastening.export_traits())
	return values


func import_hair_traits(values: Dictionary) -> bool:
	_load_profiles()
	var id = str(values.get("hair_style_id", hairstyle_id))
	var color = str(values.get("hair_color", hair_color))
	if not fit_profiles.has(id) or color not in ColorSystem.HAIR_COLORS:
		return false
	hairstyle_id = id
	style_index = int(fit_profiles[id].index)
	hair_color = color
	_store_traits()
	_refresh()
	var fastening := actor.get_node_or_null("UpdoFastenings") if actor != null else null
	if fastening != null and values.has("updo_fastening_choices"):
		fastening.import_traits(values)
	return true


func _master(view: String) -> Dictionary:
	source_catalog.style_index = style_index
	var path = source_catalog.asset_path(view)
	if not master_textures.has(path):
		var tex = source_catalog._load_hair_texture(path)
		assert(tex != null)
		if view == "back" and style_index < 30:
			var fit: Dictionary = Master.Alignment.OFFSETS[hairstyle_id]
			tex = ImageTexture.create_from_image(
				Master.BackFit.build(
					tex.get_image(), Art.build("child").images.Head, fit.back_size, fit.back_top
				)
			)
		master_textures[path] = tex
	var position = -Master.MEDIUM_HEAD_PIVOT if style_index >= 40 else -Master.CANVAS_HEAD_PIVOT
	var scale_value = 1.0
	if style_index < 30:
		position += Master.Alignment.OFFSETS[hairstyle_id][view + "_offset"]
	if style_index >= 200:
		position = Master.UpdoFit.FIT[hairstyle_id][view][0]
		scale_value = Master.UpdoFit.FIT[hairstyle_id][view][1]
	return {
		"texture": master_textures[path], "position": position, "scale": scale_value, "path": path
	}


func _refresh():
	if front == null:
		return
	front.z_index = 0
	back.z_index = 0
	var profile: Dictionary = fit_profiles[hairstyle_id].ages[actor.life_stage]
	color_system.hair_color = hair_color
	var approved_updo: Dictionary = ApprovedUpdo.get_fit(hairstyle_id, actor.life_stage)
	var approved_long: Dictionary = ApprovedLong.get_fit(hairstyle_id, actor.life_stage)
	var approved_medium: Dictionary = ApprovedMedium.get_fit(hairstyle_id, actor.life_stage, "front")
	for view in ["front", "back"]:
		var sprite = front if view == "front" else back
		var medium_fit: Dictionary = ApprovedMedium.get_fit(hairstyle_id, actor.life_stage, view)
		if not medium_fit.is_empty():
			ApprovedMedium.mount(sprite, actor, medium_fit)
			sprite.texture = color_system._hair_texture(medium_fit.texture)
			continue
		if not approved_updo.is_empty():
			ApprovedShort.mount(sprite, actor, {"position": Vector2(-60, -154)})
			sprite.texture = color_system._hair_texture(approved_updo[view + "_hair.png"])
			continue
		if not approved_long.is_empty():
			ApprovedShort.mount(sprite, actor, {"position": Vector2(-60, -154)})
			sprite.texture = color_system._hair_texture(approved_long["front_over_face.png" if view == "front" else "back_hair.png"])
			continue
		var approved = ApprovedShort.get_fit(hairstyle_id, actor.life_stage, view)
		if not approved.is_empty():
			ApprovedShort.mount(sprite, actor, approved)
			sprite.texture = color_system._hair_texture(approved.texture)
			continue
		var master = _master(view)
		var fit: Dictionary = profile[view]
		sprite.region_enabled = false
		sprite.texture = color_system._hair_texture(master.texture)
		# Uniform per-view fit keeps curls, plaits and bangs intact; no shear or warps.
		sprite.scale = Vector2.ONE * float(master.scale) * float(fit.scale)
		sprite.position = (
			(master.position * float(fit.scale) + Vector2(fit.offset[0], fit.offset[1])).round()
		)
	for ear in actor.ears:
		ear.z_index = 0 if ApprovedLong.is_layer_review(hairstyle_id) or not approved_medium.is_empty() or profile.ear_layer == "behind_hair" else 2
	for horn in actor.horns:
		horn.z_index = 3
	front.visible = not back_view
	back.visible = back_view
	if is_instance_valid(long_underlay):
		long_underlay.visible = false
	if not approved_long.is_empty():
		long_underlay = ApprovedLong.mount_underlay(actor, long_underlay, color_system._hair_texture(approved_long["front_hair.png"]))
		long_underlay.visible = not back_view
	elif style_index >= 120 and style_index < 200 and not back_view:
		long_underlay = Master.LongLayers.mount(actor, front)
	if is_instance_valid(short_underlay):
		short_underlay.visible = false
	var approved_rear: Dictionary = ApprovedShort.get_fit(hairstyle_id, actor.life_stage, "rear")
	if not approved_rear.is_empty() and not back_view:
		short_underlay = ApprovedShort.mount_rear(actor, short_underlay, color_system._hair_texture(approved_rear.texture))
		short_underlay.visible = true
	if is_instance_valid(medium_underlay):
		medium_underlay.visible = false
	var medium_rear: Dictionary = ApprovedMedium.get_fit(hairstyle_id, actor.life_stage, "rear")
	if not medium_rear.is_empty() and not back_view:
		medium_underlay = ApprovedMedium.mount_rear(actor, medium_underlay, color_system._hair_texture(medium_rear.texture))
		_sync_medium_visibility()
	changed.emit()
	apply_approved_long_depth()


func apply_approved_long_depth() -> void:
	# Existing clothing callbacks use this hook for approved long and updo layers.
	if front != null and (not ApprovedLong.get_fit(hairstyle_id, actor.life_stage).is_empty() or not ApprovedUpdo.get_fit(hairstyle_id, actor.life_stage).is_empty()):
		front.z_index = 0
		back.z_index = 7


func _exit_tree():
	source_catalog.free()
	color_system.free()


func _load_profiles() -> void:
	if shared_profiles.is_empty():
		var loaded = JSON.parse_string(FileAccess.get_file_as_string(FIT_PATH))
		assert(loaded is Dictionary and loaded.has("styles"), "Missing shared hair fit resource")
		shared_profiles = loaded.styles
	fit_profiles = shared_profiles


func set_style(index: int) -> bool:
	if index not in Master.SELECTABLE_STYLES:
		return false
	source_catalog.style_index = index
	return set_style_id(source_catalog.style_id())


func selectable_styles() -> Array[int]:
	source_catalog.hair_gender = hair_gender
	return source_catalog.selectable_styles()


func set_hair_gender(value: String) -> bool:
	# This is a browser filter only. Gender/age changes never replace the worn ID.
	if value not in ["Girl", "Boy"]:
		return false
	hair_gender = value
	changed.emit()
	return true


func _store_traits() -> void:
	if actor == null or actor.character_data == null:
		return
	var data: Resource = actor.character_data
	data.metadata["hair_style_id"] = hairstyle_id
	data.metadata["child_hair_style"] = style_index  # Existing project's legacy numeric key.
	data.metadata["hair_color"] = hair_color
	data.emit_changed()


func _on_actor_changed() -> void:
	var data: Resource = actor.character_data
	if data != _bound_data:
		_bound_data = data
		if data != null:
			var values: Dictionary = data.metadata
			var id = str(values.get("hair_style_id", ""))
			if id.is_empty():
				var legacy = int(values.get("child_hair_style", 0))
				if legacy in Master.SELECTABLE_STYLES:
					source_catalog.style_index = legacy
					id = source_catalog.style_id()
			if fit_profiles.has(id):
				hairstyle_id = id
				style_index = int(fit_profiles[id].index)
			var color = str(values.get("hair_color", "Brown"))
			if color in ColorSystem.HAIR_COLORS:
				hair_color = color
	_refresh()


static func capture_from_actor(source: Node) -> Dictionary:
	# Aging callers capture BEFORE replacing the base, then import on the new AgeHair.
	var shared = source.get_node_or_null("AgeHair")
	if shared != null:
		return shared.export_hair_traits()
	var child = source.get_node_or_null("ChildHair")
	var appearance = source.get_node_or_null("ChildAppearanceRestored")
	if child == null:
		return {}
	var values := {
		"hair_style_id": child.style_id(),
		"hair_color": appearance.hair_color if appearance != null else "Brown"
	}
	var fastening := source.get_node_or_null("UpdoFastenings")
	if fastening != null:
		values.merge(fastening.export_traits())
	return values


func _sync_medium_visibility() -> void:
	# Hood and other existing clothing code controls the foreground visibility.
	if is_instance_valid(medium_underlay):
		medium_underlay.visible = front.visible and not back_view and not ApprovedMedium.get_fit(hairstyle_id, actor.life_stage, "front").is_empty()
