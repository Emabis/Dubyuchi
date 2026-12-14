extends "res://scripts/furniture/furniture_fixture.gd"
## Placeable approved item. Visual/state controllers are the approved implementation.
@export var furniture_id := ""
@export var instance_id := ""
@export var paired_furniture: NodePath
var interaction: Area2D
var infant_crib: Node2D


static func catalog() -> Dictionary:
	var result = {}
	for path in [
		"res://resources/furniture/bedroom_beds_catalog.json",
        "res://resources/furniture/bedroom_furniture_catalog.json"
	]:
		for row in JSON.parse_string(FileAccess.get_file_as_string(path)).objects:
			if not "BUNK" in row.id:
				result[row.id] = row
	return result


func _ready():
	var spec = catalog().get(furniture_id, {}).duplicate(true)
	assert(not spec.is_empty(), "Unknown Bedroom furniture ID")
	var placed = position
	var placed_name = name
	spec.world_position = [0, 0]
	setup(spec, 4)
	name = placed_name
	position = placed
	if instance_id.is_empty():
		instance_id = str(get_path())
	add_to_group("bedroom_furniture")
	var action = str(spec.get("bedroom_action", ""))
	if action in ["walk_over", "static", "lamp"]:
		collision.disabled = true
	if action == "walk_over":
		z_index = 1
	if action in ["dresser", "toy_storage"]:
		var bridge = preload("res://scripts/furniture/bedroom/storage_bridge.gd").new()
		add_child(bridge)
		bridge.setup(self, instance_id)
		set_meta("bedroom_storage", bridge)
	if spec.has("drawer") or spec.has("door_regions") or action == "lamp":
		var anim = (
			preload("res://scripts/furniture/bedroom/remaining_storage_animation.gd").new()
			if spec.has("review_open_drawers") or spec.has("review_open_door")
			else preload("res://scripts/furniture/bedroom/fixture_animation.gd").new()
		)
		add_child(anim)
		anim.setup(self)
		set_meta("physical_animation", anim)
	if furniture_id == "CRIB_01":
		infant_crib = preload("res://scripts/furniture/bedroom/infant_crib.gd").new()
		add_child(infant_crib)
		infant_crib.setup(self)
	if action not in ["walk_over", "static", "divider"]:
		interaction = (
			preload("res://scripts/furniture/bedroom/main_game/bedroom_interactable.gd").new()
		)
		interaction.name = "Interaction"
		interaction.fixture = self
		add_child(interaction)


func get_state() -> Dictionary:
	return {
		"furniture_id": furniture_id,
		"position": [position.x, position.y],
		"open":
		get_meta("physical_animation").target > 0 if has_meta("physical_animation") else false,
		"crib_state": infant_crib.state if infant_crib else ""
	}


func apply_state(state: Dictionary):
	position = Vector2(state.position[0], state.position[1])
	if has_meta("physical_animation"):
		var anim = get_meta("physical_animation")
		anim.set_open(state.open)
		anim.amount = anim.target
		anim._update()
	if has_meta("bedroom_storage"):
		get_meta("bedroom_storage").set_open(state.open)
	if infant_crib:
		infant_crib.set_state(state.crib_state)
	if interaction:
		interaction.notify_interactions_changed()
