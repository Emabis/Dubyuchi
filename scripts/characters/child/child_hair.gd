extends Node2D
## Child-only modular hair. Shared Short styles; separate Medium/Long; 40 Girl and 12 Boy Updos.
signal changed
const TEXTURES: Array[String] = ["straight", "wavy", "afro", "curly"]
# Keep original asset IDs stable; AFRO_05 is retired from selection.
const SELECTABLE_STYLES: Array[int] = [
	0,
	1,
	2,
	3,
	4,
	5,
	6,
	7,
	8,
	9,
	10,
	11,
	12,
	13,
	14,
	15,
	16,
	17,
	18,
	19,
	20,
	21,
	22,
	23,
	25,
	26,
	27,
	28,
	29,
	30,
	31,
	32,
	33,
	34,
	35,
	36,
	37,
	38,
	39,
	40,
	41,
	42,
	43,
	44,
	45,
	46,
	47,
	48,
	49,
	50,
	51,
	52,
	53,
	54,
	55,
	56,
	57,
	58,
	59,
	60,
	61,
	62,
	63,
	64,
	65,
	66,
	67,
	68,
	69,
	70,
	71,
	72,
	73,
	74,
	75,
	76,
	77,
	78,
	79,
	80,
	81,
	82,
	83,
	84,
	85,
	86,
	87,
	88,
	89,
	90,
	91,
	92,
	93,
	94,
	95,
	96,
	97,
	98,
	99,
	100,
	101,
	102,
	103,
	104,
	105,
	106,
	107,
	108,
	109,
	110,
	111,
	112,
	113,
	114,
	115,
	116,
	117,
	118,
	119,
	120,
	121,
	122,
	123,
	124,
	125,
	126,
	127,
	128,
	129,
	130,
	131,
	132,
	133,
	134,
	135,
	136,
	137,
	138,
	139,
	140,
	141,
	142,
	143,
	144,
	145,
	146,
	147,
	148,
	149,
	150,
	151,
	152,
	153,
	154,
	155,
	156,
	157,
	158,
	159,
	160,
	161,
	162,
	163,
	164,
	165,
	166,
	167,
	168,
	169,
	170,
	171,
	172,
	173,
	174,
	175,
	176,
	177,
	178,
	179,
	180,
	181,
	182,
	183,
	184,
	185,
	186,
	187,
	188,
	189,
	190,
	191,
	192,
	193,
	194,
	195,
	196,
	197,
	198,
	199,
	200,
	201,
	202,
	203,
	204,
	205,
	206,
	207,
	208,
	209,
	210,
	211,
	212,
	213,
	214,
	215,
	216,
	217,
	218,
	219,
	220,
	221,
	222,
	223,
	224,
	225,
	226,
	227,
	228,
	229,
	230,
	231,
	232,
	233,
	234,
	235,
	236,
	237,
	238,
	239,
	240,
	241,
	242,
	243,
	244,
	245,
	246,
	247,
	248,
	249,
	250,
	251
]
const MEDIUM_TEXTURES: Array[String] = ["straight", "wavy", "curly", "afro"]
const LONG_TEXTURES: Array[String] = ["straight", "wavy", "curly", "afro"]
const UPDO_TEXTURES: Array[String] = ["straight", "wavy", "curly", "afro"]
const UpdoFit = preload("res://scripts/characters/child/updo_fit.gd")
const UpdoEarLayers = preload("res://scripts/characters/child/updo_ear_layers.gd")
const LongLayers = preload("res://scripts/characters/child/long_hair_layers.gd")
const ORIGIN := Vector2(-48, -104)
const BackFit = preload("res://scripts/characters/child/child_back_hair_fit.gd")
const Alignment = preload("res://scripts/characters/child/child_hair_alignment.gd")
# Native canvas pivot measured against the actual approved head crown.
const CANVAS_HEAD_PIVOT := Vector2(48, 23)
const MEDIUM_HEAD_PIVOT := Vector2(64, 48)
var alignment: Dictionary = {}
const ApprovedShort = preload("res://scripts/characters/shared_hair/approved_short_hair.gd")
const ApprovedLong = preload("res://scripts/characters/shared_hair/approved_long_hair.gd")
const ApprovedMedium = preload("res://scripts/characters/shared_hair/approved_medium_hair.gd")
const ApprovedUpdo = preload("res://scripts/characters/shared_hair/approved_updo_hair.gd")
const ROOT := "res://assets/characters/child/hair/short/"
var actor: CharacterBody2D
var hair_gender := "Girl"
var style_index := 0
var back_view := false
var front: Sprite2D
var back: Sprite2D
var long_underlay: Sprite2D
var short_underlay: Sprite2D
var medium_underlay: Sprite2D
var _ready_for_hair := false
var _cache: Dictionary = {}
var last_load_error := ""


func _ready() -> void:
	actor = get_parent() as CharacterBody2D
	if actor == null or actor.life_stage != "child":
		push_error("ChildHair must belong to the approved Child base")
		return
	if actor.is_node_ready():
		_bind()
	else:
		actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _bind() -> void:
	alignment = Alignment.OFFSETS
	var head: Sprite2D = actor.parts.Head
	var head_bounds: Rect2i = head.texture.get_image().get_used_rect()
	# Both anchors are in HeadJoint space, at the same real skull crown.
	# Never subtract world positions: that fails under scaled/rotated parents.
	var crown := (
		head.position + Vector2(head_bounds.position) + Vector2(head_bounds.size.x * 0.5, 0)
	)
	for view in ["front", "back"]:
		var anchor: Node2D = actor.joints.HeadJoint.get_node(
			"HairFrontAnchor" if view == "front" else "HairBackAnchor"
		)
		# Same z as Head, later sibling order: hair over Head, below ears/horns.
		anchor.z_index = 1
		anchor.position = crown
		var sprite := Sprite2D.new()
		sprite.name = "ChildHairFront" if view == "front" else "ChildHairBack"
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anchor.add_child(sprite)
		sprite.position = -CANVAS_HEAD_PIVOT
		if view == "front":
			front = sprite
			front.visibility_changed.connect(_sync_medium_visibility)
		else:
			back = sprite
	for ear in actor.ears:
		ear.z_index = 2
	_ready_for_hair = true
	_refresh()
	preload("res://scripts/characters/shared_hair/updo_fastening_controller.gd").attach(actor, self)
	preload("res://scripts/characters/approved_hats/hat_controller.gd").attach(actor, self)


func selectable_styles() -> Array[int]:
	var result: Array[int] = []
	for index in SELECTABLE_STYLES:
		if index >= 200:
			if _updo_info(index).gender == hair_gender.to_lower():
				result.append(index)
			continue
		if (
			index < 40
			or (hair_gender == "Boy" and (index / 10) % 2 == 0)
			or (hair_gender == "Girl" and (index / 10) % 2 == 1)
		):
			result.append(index)
	return result


func _updo_info(index: int) -> Dictionary:
	var offset: int = index - 200
	var within: int = offset % 13
	return {
		"texture": UPDO_TEXTURES[offset / 13],
		"gender": "boy" if within < 3 else "girl",
		"number": within + 1 if within < 3 else within - 2
	}


func style_id() -> String:
	if style_index >= 200:
		var info := _updo_info(style_index)
		return "CH_UPDO_%s_%s_%02d" % [info.texture.to_upper(), info.gender.to_upper(), info.number]
	if style_index >= 120:
		return (
            "CH_LONG_%s_%s_%02d"
			% [
				LONG_TEXTURES[(style_index - 120) / 20].to_upper(),
				"BOY" if (style_index / 10) % 2 == 0 else "GIRL",
				style_index % 10 + 1
			]
		)
	if style_index >= 40:
		return (
            "CH_MEDIUM_%s_%s_%02d"
			% [
				MEDIUM_TEXTURES[(style_index - 40) / 20].to_upper(),
				"BOY" if (style_index / 10) % 2 == 0 else "GIRL",
				style_index % 10 + 1
			]
		)
	return "CH_SHORT_%s_%02d" % [TEXTURES[style_index / 10].to_upper(), style_index % 10 + 1]


func asset_path(view: String) -> String:
	if style_index >= 200:
		var info := _updo_info(style_index)
		return (
            "res://assets/characters/child/hair/updo/%s/%s/child_hair_updo_%s_%s_%02d_%s.png"
			% [info.gender, info.texture, info.texture, info.gender, info.number, view]
		)
	if style_index >= 120:
		var gender := "boy" if (style_index / 10) % 2 == 0 else "girl"
		var texture: String = LONG_TEXTURES[(style_index - 120) / 20]
		return (
            "res://assets/characters/child/hair/long/%s/%s/child_hair_long_%s_%s_%02d_%s.png"
			% [gender, texture, texture, gender, style_index % 10 + 1, view]
		)
	if style_index >= 40:
		var gender := "boy" if (style_index / 10) % 2 == 0 else "girl"
		var texture: String = MEDIUM_TEXTURES[(style_index - 40) / 20]
		return (
            "res://assets/characters/child/hair/medium/%s/%s/child_hair_medium_%s_%s_%02d_%s.png"
			% [gender, texture, texture, gender, style_index % 10 + 1, view]
		)
	var group: String = TEXTURES[style_index / 10]
	return ROOT + "%s/child_hair_short_%s_%02d_%s.png" % [group, group, style_index % 10 + 1, view]


func set_style(index: int) -> bool:
	if index not in selectable_styles():
		return false
	var previous := style_index
	style_index = index
	if not _refresh():
		style_index = previous
		changed.emit()
		return false
	return true


func cycle_style(direction: int = 1) -> void:
	var available := selectable_styles()
	var current := available.find(style_index)
	set_style(available[posmod(current + direction, available.size())])


func set_hair_gender(value: String) -> bool:
	if value.to_lower() not in ["girl", "boy"]:
		return false
	var previous_gender := hair_gender
	var previous_style := style_index
	hair_gender = "Boy" if value.to_lower() == "boy" else "Girl"
	# Same presentation vocabulary as the existing toddler hair tester.
	# No character clones, body swaps, or global life-data edits are involved.
	if style_index >= 200:
		var info := _updo_info(style_index)
		var texture_start: int = 200 + ((style_index - 200) / 13) * 13
		var ordinal: int = mini(int(info.number), 3 if hair_gender == "Boy" else 10) - 1
		style_index = texture_start + (0 if hair_gender == "Boy" else 3) + ordinal
	elif style_index >= 40:
		var group_start: int = 40 + ((style_index - 40) / 20) * 20
		style_index = group_start + (0 if hair_gender == "Boy" else 10) + style_index % 10
	if not _refresh():
		hair_gender = previous_gender
		style_index = previous_style
		changed.emit()
		return false
	return true


func toggle_gender() -> void:
	set_hair_gender("Boy" if hair_gender == "Girl" else "Girl")


func set_back_view(value: bool) -> void:
	back_view = value
	_refresh()


func _load_hair_texture(path: String) -> Texture2D:
	if _cache.get(path) is Texture2D:
		return _cache[path]
	var source: Texture2D
	# Imported resources also work in exported games. Freshly copied source PNGs
	# can be decoded directly while the editor has not imported them yet.
	if ResourceLoader.exists(path, "Texture2D"):
		source = ResourceLoader.load(path, "Texture2D") as Texture2D
	if source == null and FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		var image := Image.new()
		if image.load_png_from_buffer(bytes) == OK and not image.is_empty():
			source = ImageTexture.create_from_image(image)
	if source == null:
		last_load_error = "Missing/unreadable hair file: " + path
		push_warning(last_load_error)
	return source


func _refresh() -> bool:
	if not _ready_for_hair:
		return true
	last_load_error = ""
	var textures: Dictionary = {}
	# Load the complete pair first; a missing file must not erase visible hair.
	for view in ["front", "back"]:
		var path := asset_path(view)
		var approved = ApprovedMedium.get_fit(style_id(), "child", view)
		if approved.is_empty():
			approved = ApprovedShort.get_fit(style_id(), "child", view)
		if approved.is_empty():
			var updo_fit: Dictionary = ApprovedUpdo.get_fit(style_id(), "child")
			if not updo_fit.is_empty():
				approved = {"texture": updo_fit[view + "_hair.png"], "position": Vector2(-60, -154)}
		if approved.is_empty():
			var long_fit: Dictionary = ApprovedLong.get_fit(style_id(), "child")
			if not long_fit.is_empty():
				approved = {"texture": long_fit["front_over_face.png" if view == "front" else "back_hair.png"], "position": Vector2(-60, -154)}
		if not approved.is_empty():
			# Existing appearance recoloring reads this cache too; keep the same base.
			_cache[path] = approved.texture
			textures[view] = approved.texture
			continue
		var source := _load_hair_texture(path)
		if source == null:
			return false
		if not (_cache.get(path) is Texture2D):
			if view == "back" and style_index < 30:
				var back_fit: Dictionary = alignment[style_id()]
				var fitted := BackFit.build(
					source.get_image(),
					actor.parts.Head.texture.get_image(),
					back_fit.back_size,
					back_fit.back_top
				)
				_cache[path] = ImageTexture.create_from_image(fitted)
			else:
				_cache[path] = source
		textures[view] = _cache[path]
	for view in ["front", "back"]:
		var sprite: Sprite2D = front if view == "front" else back
		sprite.region_enabled = false
		sprite.scale = Vector2.ONE
		sprite.texture = textures[view]
		# Curly, Medium and Long PNGs include their approved fitted shape.
		# Keep the legacy fit only for the original Straight/Wavy/Afro files.
		var offset := Vector2.ZERO
		if style_index < 30:
			var fit: Dictionary = alignment[style_id()]
			offset = fit[view + "_offset"]
		var pivot := MEDIUM_HEAD_PIVOT if style_index >= 40 else CANVAS_HEAD_PIVOT
		sprite.position = -pivot + offset
		if style_index >= 200:
			UpdoFit.apply(sprite, style_id(), view)
		var approved = ApprovedMedium.get_fit(style_id(), "child", view)
		if approved.is_empty():
			approved = ApprovedShort.get_fit(style_id(), "child", view)
		if approved.is_empty():
			var updo_fit: Dictionary = ApprovedUpdo.get_fit(style_id(), "child")
			if not updo_fit.is_empty():
				approved = {"texture": updo_fit[view + "_hair.png"], "position": Vector2(-60, -154)}
		if approved.is_empty():
			var long_fit: Dictionary = ApprovedLong.get_fit(style_id(), "child")
			if not long_fit.is_empty():
				approved = {"texture": long_fit["front_over_face.png" if view == "front" else "back_hair.png"], "position": Vector2(-60, -154)}
		if not approved.is_empty():
			ApprovedShort.mount(sprite, actor, approved)
	UpdoEarLayers.apply(actor, style_index >= 120)
	if style_index < 120:
		var medium_active = not ApprovedMedium.get_fit(style_id(), "child", "front").is_empty()
		for ear in actor.ears:
			ear.z_index = 0 if medium_active else 2
	front.visible = not back_view
	back.visible = back_view
	if is_instance_valid(long_underlay):
		long_underlay.visible = false
	if style_index >= 120 and style_index < 200 and not back_view and ApprovedLong.get_fit(style_id(), "child").is_empty():
		long_underlay = LongLayers.mount(actor, front)
	refresh_long_rear()
	if not ApprovedLong.get_fit(style_id(), "child").is_empty():
		for ear in actor.ears:
			ear.z_index = 0
	refresh_short_rear()
	refresh_medium_rear()
	actor.set_meta("hair_gender", hair_gender)
	changed.emit()
	return true


func click_rect() -> Rect2:
	var rect := Rect2(actor.art.origin, Vector2(actor.art.width, actor.art.height))
	if _ready_for_hair:
		var sprite: Sprite2D = back if back_view else front
		if sprite.texture == null:
			return rect.grow(3)
		var used: Rect2i = sprite.texture.get_image().get_used_rect()
		var top_left := actor.to_local(sprite.to_global(Vector2(used.position)))
		var bottom_right := actor.to_local(sprite.to_global(Vector2(used.end)))
		rect = rect.merge(Rect2(top_left, bottom_right - top_left))
	return rect.grow(3)


func refresh_short_rear(color_system: Node = null) -> void:
	if is_instance_valid(short_underlay):
		short_underlay.visible = false
	var fit: Dictionary = ApprovedShort.get_fit(style_id(), "child", "rear")
	if fit.is_empty() or back_view:
		return
	var texture: Texture2D = fit.texture
	if color_system != null:
		texture = color_system._hair_texture(texture)
	short_underlay = ApprovedShort.mount_rear(actor, short_underlay, texture)
	short_underlay.visible = true


func refresh_medium_rear(color_system: Node = null) -> void:
	if is_instance_valid(medium_underlay):
		medium_underlay.visible = false
	var fit: Dictionary = ApprovedMedium.get_fit(style_id(), "child", "rear")
	if fit.is_empty() or back_view:
		return
	var texture: Texture2D = fit.texture
	if color_system != null:
		texture = color_system._hair_texture(texture)
	medium_underlay = ApprovedMedium.mount_rear(actor, medium_underlay, texture)
	_sync_medium_visibility()


func _sync_medium_visibility() -> void:
	if is_instance_valid(long_underlay) and not ApprovedLong.get_fit(style_id(), "child").is_empty():
		long_underlay.visible = front.visible and not back_view
	# Hood and other existing clothing code controls the foreground visibility.
	if is_instance_valid(medium_underlay):
		medium_underlay.visible = front.visible and not back_view and not ApprovedMedium.get_fit(style_id(), "child", "front").is_empty()


func refresh_long_rear(color_system: Node = null) -> void:
	var fit: Dictionary = ApprovedLong.get_fit(style_id(), "child")
	if fit.is_empty():
		return
	if is_instance_valid(long_underlay):
		long_underlay.visible = false
	if back_view:
		return
	var texture: Texture2D = fit["front_hair.png"]
	if color_system != null:
		texture = color_system._hair_texture(texture)
	long_underlay = ApprovedLong.mount_underlay(actor, long_underlay, texture)
	_sync_medium_visibility()
