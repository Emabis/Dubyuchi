extends Node2D
## All lower-limb parts share one draw stack. No joint's sock may draw after
## another joint's shoe. Assets remain separate and independently equipable.
const Frames = preload("res://scripts/test_rooms/child_gameplay/child_drawn_leg_frames.gd")
const SkinArt = preload("res://scripts/appearance/skin_art.gd")
const LOWER = ["ThighL", "CalfL", "FootL", "ThighR", "CalfR", "FootR"]
const PARTS = ["ThighL", "CalfL", "FootL", "ThighR", "CalfR", "FootR"]
const ORDER = ["shirt", "tights", "socks", "shoes", "bottoms", "dress", "cardigan"]
var actor: Node2D
var clothing: Node2D
var frames: RefCounted
var body: Sprite2D
var copies: Dictionary = {}
var originals: Dictionary = {}
var current_frame: Dictionary
var pose_state: String = "IDLE"
var pose_index: int = 0
var pose_stage: String = ""
var mask_shader: Shader


func _init(base: Node2D) -> void:
	actor = base


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clothing = actor.get_node("ChildClothing")
	frames = Frames.new(actor)
	body = Sprite2D.new()
	body.centered = false
	body.position = actor.art.origin
	add_child(body)
	mask_shader = Shader.new()
	mask_shader.code = """shader_type canvas_item;
uniform sampler2D leg_mask:filter_nearest;
uniform vec2 mask_size=vec2(54.0,81.0);
uniform vec2 canvas_size=vec2(54.0,81.0);
uniform vec2 ankle_offset=vec2(0.0);
void fragment(){
 vec4 tex=texture(TEXTURE,UV);
 vec2 at=(UV*canvas_size+ankle_offset)/mask_size;
 if(at.x<0.0||at.y<0.0||at.x>=1.0||at.y>=1.0){tex.a=0.0;}
 else{tex.a*=step(0.5,texture(leg_mask,at).a);}
 COLOR=tex;
} """
	for slot in ORDER:
		var group: Dictionary = {}
		for part in PARTS:
			var sprite = Sprite2D.new()
			sprite.name = slot + "_" + part
			sprite.centered = false
			sprite.position = actor.art.origin
			add_child(sprite)
			group[part] = sprite
			if slot in ["socks", "tights"] and part in LOWER:
				var material = ShaderMaterial.new()
				material.shader = mask_shader
				sprite.material = material
		copies[slot] = group
	for part in LOWER:
		originals[actor.parts[part]] = actor.parts[part].visible
	clothing.changed.connect(refresh)
	refresh()


func _source_layer(slot: String, part: String) -> Sprite2D:
	# Older installed clothing controllers may not define socks/shoes, or may
	# only provide some body parts. Optional layers must not prevent room entry.
	if not is_instance_valid(clothing):
		return null
	var slots: Variant = clothing.get("_slot_layers")
	if not slots is Dictionary:
		return null
	var group: Variant = slots.get(slot)
	if not group is Dictionary:
		return null
	var source: Variant = group.get(part)
	if typeof(source) != TYPE_OBJECT or not is_instance_valid(source):
		return null
	return source as Sprite2D


func refresh() -> void:
	if not is_instance_valid(body):
		return
	for slot in ORDER:
		for part in PARTS:
			var source: Sprite2D = _source_layer(slot, part)
			var copy: Sprite2D = copies[slot][part]
			if source == null:
				# Clear the previous item as well: a removed slot must not leave a stale
				# sock or shoe painted into later animation frames.
				copy.texture = null
				copy.hide()
				continue
			copy.texture = source.texture
			copy.visible = source.texture != null
			source.hide()
			if copy.material and copy.texture:
				copy.material.set_shader_parameter("canvas_size", Vector2(copy.texture.get_size()))
	for part in LOWER:
		actor.parts[part].hide()
	apply(pose_state, pose_index, pose_stage)


func apply(state: String, index: int, stage: String = "") -> void:
	pose_state = state
	pose_index = index
	pose_stage = stage
	current_frame = frames.get_frame(state, index, stage)
	SkinArt.sprite(body, actor.skin_tone, "ChildLegs", false, current_frame.texture, false, "child")
	for slot in ORDER:
		for part in PARTS:
			var copy: Sprite2D = copies[slot][part]
			var offset: Vector2 = (
				current_frame.offsets[part.right(1)] if part in LOWER else Vector2.ZERO
			)
			# Shorts hems retain their approved waist/hip attachment. Sock and shoe
			# pieces all use the same socket, with no independent rotations/scales.
			if slot in ["bottoms", "dress", "cardigan", "shirt"] and part.begins_with("Thigh"):
				offset = Vector2.ZERO
			copy.position = actor.art.origin + offset
			copy.rotation = 0.0
			copy.scale = Vector2.ONE
			if copy.material:
				copy.material.set_shader_parameter("leg_mask", current_frame.texture)
				copy.material.set_shader_parameter("ankle_offset", offset)
				copy.material.set_shader_parameter(
					"mask_size", Vector2(actor.art.width, actor.art.height)
				)


func _exit_tree() -> void:
	for source in originals:
		if is_instance_valid(source):
			source.visible = originals[source]
	if is_instance_valid(clothing):
		for slot in ORDER:
			for part in PARTS:
				var source: Sprite2D = _source_layer(slot, part)
				if source != null:
					source.visible = source.texture != null
