extends CharacterBody2D
## Shared idle foundation for the five new bases. No age simulation or new motor.
const Art = preload("res://scripts/characters/foundation/base_art.gd")
const MermaidWardrobe = preload("res://scripts/characters/merfolk/mermaid_wardrobe.gd")
const Profiles = preload("res://scripts/characters/foundation/base_profiles.gd")
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const FaceMarkings = preload("res://scripts/appearance/face_markings.gd")
const JewelryEquipment = preload("res://scripts/characters/jewelry/jewelry_equipment.gd")
const FaceCatalog = preload("res://scripts/appearance/face_feature_catalog.gd")
const FaceArt = preload("res://scripts/appearance/face_feature_art.gd")
const SkinArt = preload("res://scripts/appearance/skin_art.gd")
const SKIN_TONES = SkinPalettes.TONES
signal appearance_changed
@export_enum("child", "teen", "adult", "middle_aged", "elder") var life_stage: String = "child"
@export_enum("HUMAN", "ELF") var ear_type: String = "HUMAN"
@export var skin_tone: Color = SKIN_TONES[0]
@export var crow_horn_enabled := false
var character_data: Resource
var _face_markings := {}
var _face_features := FaceCatalog.DEFAULTS.duplicate()
var _face_sprite: Sprite2D
var parts := {}
var joints := {}
var ears: Array[Sprite2D] = []
var horns: Array[Sprite2D] = []
var art: Dictionary
var rig: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art = Art.build(life_stage)
	assert(not art.is_empty(), "Unknown age base profile")
	rig = Node2D.new()
	rig.name = "Rig"
	add_child(rig)
	var d: Dictionary = art.profile
	var neck_pos := point(d.center, d.head_end)
	joint("NeckJoint", rig, neck_pos)
	joint("HeadJoint", joints.NeckJoint, neck_pos)
	part("Head", joints.HeadJoint)
	parts.Head.z_index = 1
	part("Neck", joints.NeckJoint)
	part("Torso", rig)
	for side in ["L", "R"]:
		var sign := -1 if side == "L" else 1
		var inner: float = float(d.center - d.arm_inner)
		var shoulder := joint(
			"Shoulder" + side, rig, point(d.center + sign * (inner + 3), d.head_end + 8)
		)
		var elbow := joint("Elbow" + side, shoulder, point(d.center + sign * (inner + 11), d.elbow))
		var wrist := joint("Wrist" + side, elbow, point(d.center + sign * (inner + 17), d.wrist))
		part("UpperArm" + side, shoulder)
		part("LowerArm" + side, elbow)
		part("Hand" + side, wrist)
		var leg_x: float = d.center + sign * (inner * 0.48)
		var hip := joint("Hip" + side, rig, point(leg_x, d.hip))
		var knee := joint("Knee" + side, hip, point(leg_x, d.knee))
		var ankle := joint("Ankle" + side, knee, point(leg_x, d.foot))
		part("Thigh" + side, hip)
		part("Calf" + side, knee)
		part("Foot" + side, ankle)
	for title in ["FaceAnchor", "HairBackAnchor", "HairFrontAnchor", "AccessoryAnchor"]:
		var node := Node2D.new()
		node.name = title
		joints.HeadJoint.add_child(node)
		node.z_index = -2 if title == "HairBackAnchor" else 5
	var clothing_anchor := Node2D.new()
	clothing_anchor.name = "ClothingAnchor"
	rig.add_child(clothing_anchor)
	for i in 2:
		var ear := Sprite2D.new()
		ear.name = "EarLeft" if i == 0 else "EarRight"
		ear.centered = false
		# Above the room background, behind the head and the unchanged horns.
		ear.flip_h = i == 0
		ear.z_index = 0
		joints.HeadJoint.add_child(ear)
		ears.append(ear)
		var horn := Sprite2D.new()
		horn.name = "CrowHornLeft" if i == 0 else "CrowHornRight"
		horn.centered = false
		horn.texture = art.horns[i].texture
		horn.position = (
			art.horns[i].position - joints.HeadJoint.position - joints.NeckJoint.position
		)
		horn.z_index = 3
		joints.HeadJoint.add_child(horn)
		horns.append(horn)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(maxf(10, art.width * 0.4), 4)
	var collision := CollisionShape2D.new()
	collision.name = "FootCollision"
	collision.shape = shape
	collision.position = Vector2(0, -2)
	add_child(collision)
	var animations := AnimationPlayer.new()
	animations.name = "AnimationPlayer"
	add_child(animations)
	var library := AnimationLibrary.new()
	var idle := Animation.new()
	idle.length = 1
	idle.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("idle", idle)
	animations.add_animation_library("", library)
	animations.play("idle")
	if has_face_features():
		_mount_face()
	var hair := get_node_or_null("ChildHair" if life_stage == "child" else "AgeHair")
	if hair != null:
		hair.changed.connect(_refresh_head_skin)
	_refresh()
	JewelryEquipment.attach(self, "foundation").bind_character(character_data)
	if life_stage in ["child", "teen"]:
		var wardrobe := MermaidWardrobe.new()
		wardrobe.name = "MermaidWardrobe"
		add_child(wardrobe)


func point(x: float, y: float) -> Vector2:
	return Vector2((x - float(art.profile.center)) / 4.0, (y - Profiles.FLOOR_Y) / 4.0).round()


func joint(title: String, parent: Node2D, at: Vector2) -> Node2D:
	var node := Node2D.new()
	node.name = title
	parent.add_child(node)
	node.position = at - (parent.global_position - global_position)
	joints[title] = node
	return node


func part(title: String, parent: Node2D) -> void:
	var sprite := Sprite2D.new()
	sprite.name = title
	sprite.centered = false
	sprite.texture = art.textures[title]
	parent.add_child(sprite)
	sprite.position = art.origin - (parent.global_position - global_position)
	parts[title] = sprite


func set_ear_type(value: String) -> bool:
	if value not in ["HUMAN", "ELF"]:
		return false
	ear_type = value
	if is_instance_valid(rig):
		_refresh()
	return true


func set_crow_horn(value: bool) -> void:
	crow_horn_enabled = value
	if is_instance_valid(rig):
		_refresh()


func apply_skin_tone(value: Color) -> void:
	skin_tone = SkinPalettes.normalize(value)
	if is_instance_valid(rig):
		_refresh()


func _refresh_head_skin() -> void:
	var hair := get_node_or_null("ChildHair" if life_stage == "child" else "AgeHair")
	var back: bool = hair != null and hair.back_view
	SkinArt.sprite(parts.Head, skin_tone, "BackHead" if back else "Head", false, null, false, life_stage)
	FaceMarkings.apply(parts.Head, life_stage, _face_markings, skin_tone, back)
	_refresh_face(hair, back)


func _mount_face() -> void:
	var anchor: Node2D = joints.HeadJoint.get_node("FaceAnchor")
	# At the head's draw depth, after its marking layer and before the front hair.
	anchor.z_index = parts.Head.z_index
	_face_sprite = Sprite2D.new()
	_face_sprite.name = "FaceFeatures"
	_face_sprite.centered = false
	_face_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face_sprite.position = parts.Head.position + parts.Head.get_rect().position
	anchor.add_child(_face_sprite)


func _refresh_face(hair: Node, back: bool) -> void:
	if _face_sprite == null:
		return
	_face_sprite.visible = not back
	if back:
		return
	var front: Sprite2D = hair.front if hair != null else null
	if front != null and not front.visibility_changed.is_connected(_refresh_head_skin):
		front.visibility_changed.connect(_refresh_head_skin)
	var covered := FaceArt.hair_coverage(parts.Head, front)
	var native_face := FaceArt.new().render(art.images.Head, life_stage, skin_tone, _face_features, covered)
	_face_sprite.texture = ImageTexture.create_from_image(native_face)


func _refresh() -> void:
	for title: String in parts:
		if title != "Head":
			SkinArt.sprite(parts[title], skin_tone, title, false, null, false, life_stage)
	_refresh_head_skin()
	for i in ears.size():
		var sprite := ears[i]
		sprite.texture = art.human_ear if ear_type == "HUMAN" else art.elf_ear
		var width := sprite.texture.get_width()
		var edge: Vector2 = art.ear_edges[i]
		var x: float = edge.x - width + 2 if i == 0 else edge.x - 2
		var root_fraction := 0.5 if ear_type == "HUMAN" else 0.7
		var at := Vector2(x, edge.y - sprite.texture.get_height() * root_fraction).round()
		sprite.position = at - (joints.HeadJoint.global_position - global_position)
		SkinArt.sprite(sprite, skin_tone, "Ear", false, null, false, life_stage)
	for horn in horns:
		horn.visible = crow_horn_enabled
	appearance_changed.emit()


func get_face_markings() -> Dictionary:
	return _face_markings.duplicate()


func set_face_markings(value: Dictionary) -> void:
	_face_markings = FaceMarkings.clean(value)
	FaceMarkings.store_for_character(character_data, _face_markings)
	if is_instance_valid(rig):
		_refresh_head_skin()


func has_face_features() -> bool:
	return FaceCatalog.STAGES.has(life_stage)


func get_face_features() -> Dictionary:
	return _face_features.duplicate()


func set_face_features(value: Dictionary) -> void:
	if not has_face_features():
		return
	_face_features = FaceCatalog.clean(value, FaceCatalog.for_character(character_data))
	if character_data != null and character_data.metadata.get(FaceCatalog.META) != _face_features:
		character_data.metadata[FaceCatalog.META] = _face_features.duplicate()
		character_data.emit_changed()
	if is_instance_valid(rig):
		_refresh_head_skin()


func bind_character(data: Resource) -> bool:
	# Same project Resource is accepted; no Human/Elf/age-specific data classes.
	if data == null or data.get_script() != load("res://scripts/data/character_data.gd"):
		return false
	character_data = data
	_face_markings = FaceMarkings.from_character(data)
	_face_features = FaceCatalog.for_character(data)
	set_ear_type(str(data.metadata.get("ear_type", "HUMAN")))
	apply_skin_tone(SkinPalettes.character_color(data, skin_tone))
	get_node("Jewelry").bind_character(data)
	return true


func export_visual_traits() -> Dictionary:
	var traits := {
		"life_stage": life_stage,
		"ear_type": ear_type,
		"skin_tone": skin_tone.to_html(),
		"crow_horn_default": crow_horn_enabled,
		"face_markings": get_face_markings()
	}
	if has_face_features():
		traits[FaceCatalog.META] = get_face_features()
	return traits


func import_visual_traits(data: Dictionary) -> bool:
	if data.get("life_stage") != life_stage or data.get("ear_type") not in ["HUMAN", "ELF"]:
		return false
	if (
		not data.get("skin_tone") is String
		or not Color.html_is_valid(data.skin_tone)
		or not data.get("crow_horn_default") is bool
		or (data.has(FaceCatalog.META) and not data[FaceCatalog.META] is Dictionary)
	):
		return false
	apply_skin_tone(Color(data.skin_tone))
	set_ear_type(data.ear_type)
	set_crow_horn(data.crow_horn_default)
	set_face_markings(FaceMarkings.clean(data.get("face_markings", {})))
	if has_face_features() and data.has(FaceCatalog.META):
		set_face_features(data[FaceCatalog.META])
	return true
