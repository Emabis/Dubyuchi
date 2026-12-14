extends Node2D
## Approved modular Child mouths. Does not repaint or reposition any other part.
signal changed

const MOUTH_IDS: Array[String] = [
	"MOUTH_01",
	"MOUTH_02",
	"MOUTH_03",
	"MOUTH_04",
	"MOUTH_05",
	"MOUTH_06",
	"MOUTH_07",
	"MOUTH_08",
	"MOUTH_09",
	"MOUTH_10",
]
const MOUTH_NAMES: Array[String] = [
	"Neutral tiny line",
	"Small smile",
	"Soft curved smile",
	"Tiny open smile",
	"Tiny surprised mouth",
	"Small frown",
	"Sad curved mouth",
	"Tiny pout",
	"Sideways / playful",
	"Tiny open resting",
]
const TEXTURE_PATHS: Array[String] = [
	"res://assets/characters/child/face/mouths/child_mouth_01.png",
	"res://assets/characters/child/face/mouths/child_mouth_02.png",
	"res://assets/characters/child/face/mouths/child_mouth_03.png",
	"res://assets/characters/child/face/mouths/child_mouth_04.png",
	"res://assets/characters/child/face/mouths/child_mouth_05.png",
	"res://assets/characters/child/face/mouths/child_mouth_06.png",
	"res://assets/characters/child/face/mouths/child_mouth_07.png",
	"res://assets/characters/child/face/mouths/child_mouth_08.png",
	"res://assets/characters/child/face/mouths/child_mouth_09.png",
	"res://assets/characters/child/face/mouths/child_mouth_10.png",
]
# Exact approved composite placement, expressed in the existing body canvas.
# Body canvas is 54 x 81 native pixels. Reference canvas starts at (54, 178),
# at 2x native size; approved mouth canvas starts at (99, 248).
# (99 - 54, 248 - 178) / 2 = (22.5, 35). Keep the half-pixel X alignment.
const CANVAS_TOP_LEFT := Vector2(22.5, 35.0)

var _selected_id: String = "MOUTH_01"
var _actor: Node
var _hair: Node
var _sprite: Sprite2D
var _bound_data: Resource
var _texture_cache: Dictionary = {}
var _reported_missing: Dictionary = {}


func _ready() -> void:
	_actor = get_parent()
	if not _actor is CharacterBody2D or _actor.get("life_stage") != "child":
		push_error("ChildMouth must belong to the existing Child base.")
		return
	if _actor.is_node_ready():
		_bind()
	else:
		_actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _bind() -> void:
	if is_instance_valid(_sprite):
		return
	var joints: Dictionary = _actor.get("joints")
	var parts: Dictionary = _actor.get("parts")
	var head_joint: Node2D = joints["HeadJoint"]
	var head: Sprite2D = parts["Head"]
	var anchor := Node2D.new()
	anchor.name = "ChildMouthAnchor"
	anchor.z_index = 5
	head_joint.add_child(anchor)
	_sprite = Sprite2D.new()
	_sprite.name = "MouthSprite"
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# A sibling transform follows the existing HeadJoint without changing it.
	_sprite.position = head.position + CANVAS_TOP_LEFT
	anchor.add_child(_sprite)
	_hair = _actor.get_node_or_null("ChildHair")
	if _hair != null:
		_hair.connect("changed", _refresh)
	_actor.connect("appearance_changed", _on_appearance_changed)
	_sync_bound_data()
	_refresh()


func get_mouth_id() -> String:
	return _selected_id


func get_mouth_index() -> int:
	return MOUTH_IDS.find(_selected_id)


func set_mouth_id(value: String) -> bool:
	if value not in MOUTH_IDS:
		return false
	# Refuse an unavailable choice without replacing the visible/saved mouth.
	if _load_texture(MOUTH_IDS.find(value)) == null:
		changed.emit()
		return false
	_selected_id = value
	if _actor != null:
		var data: Resource = _actor.get("character_data")
		if data != null:
			var metadata_value: Variant = data.get("metadata")
			if metadata_value is Dictionary:
				metadata_value["mouth_id"] = value
				data.emit_changed()
				_bound_data = data
	_refresh()
	return true


func cycle_mouth(direction: int = 1) -> void:
	set_mouth_id(MOUTH_IDS[posmod(get_mouth_index() + direction, MOUTH_IDS.size())])


func is_back_view() -> bool:
	return is_instance_valid(_hair) and bool(_hair.get("back_view"))


func _on_appearance_changed() -> void:
	_sync_bound_data()
	_refresh()


func _sync_bound_data() -> void:
	var data: Resource = _actor.get("character_data")
	if data == _bound_data:
		return
	_bound_data = data
	if data == null:
		return
	var metadata_value: Variant = data.get("metadata")
	if metadata_value is Dictionary:
		var saved: String = str(metadata_value.get("mouth_id", "MOUTH_01"))
		_selected_id = saved if saved in MOUTH_IDS else "MOUTH_01"


func _refresh() -> void:
	if is_instance_valid(_sprite):
		_sprite.texture = _load_texture(get_mouth_index())
		_sprite.visible = _sprite.texture != null and not is_back_view()
	changed.emit()


func _load_texture(index: int) -> Texture2D:
	var asset_path: String = TEXTURE_PATHS[index]
	var cached: Texture2D = _texture_cache.get(asset_path) as Texture2D
	if cached != null:
		return cached
	var loaded: Texture2D
	# Fresh source PNGs work even before the editor creates import resources.
	# These are the same approved transparent sprites; no pixels are generated.
	if FileAccess.file_exists(asset_path):
		var image := Image.new()
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(asset_path)
		if image.load_png_from_buffer(bytes) == OK and not image.is_empty():
			loaded = ImageTexture.create_from_image(image)
	# Exported builds may contain only Godot's imported/remapped resources.
	if loaded == null and ResourceLoader.exists(asset_path, "Texture2D"):
		loaded = ResourceLoader.load(asset_path, "Texture2D") as Texture2D
	if loaded != null:
		_texture_cache[asset_path] = loaded
		_reported_missing.erase(asset_path)
		return loaded
	if not _reported_missing.has(asset_path):
		_reported_missing[asset_path] = true
		push_warning(
			(
                "Child mouth PNG missing or unreadable: "
				+ asset_path
				+ ". Merge the repair's assets folder into the folder containing project.godot."
			)
		)
	return null
