extends Node
## Adapter owned by the existing CharacterRegistry, not a second SaveManager.
## No item, clothing, capacity, Needs, or animation authority lives here.
signal operation_finished(message: String, detail: String)
const SaveDates = preload("res://scripts/aging/save_dates.gd")
const AtomicJSON = preload("res://scripts/persistence/atomic_json.gd")
const StateData = preload("res://scripts/persistence/gameplay_state.gd")
const ROOM := "res://scenes/universal_interaction_test_room.tscn"
const BedroomState = preload("res://scripts/furniture/bedroom/main_game/bedroom_save_state.gd")
const SAVE_VERSION := 1
const SAVE_ACTION := &"debug_save_game"
const LOAD_ACTION := &"debug_load_game"
var last_message := ""
var last_detail := ""
var busy := false
var keys_down := {}
var feedback: CanvasLayer
var label: Label
var feedback_seconds := 0.0
var state_data = StateData.new()


class ManualSaveKeys:
	extends Node
	var adapter: Node

	func _input(event: InputEvent) -> void:
		if is_instance_valid(adapter):
			adapter.handle_input(event)


var key_listener: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_install_key_listener")
	for pair in [[SAVE_ACTION, KEY_F6], [LOAD_ACTION, KEY_F9]]:
		if InputMap.has_action(pair[0]):
			continue
		# Existing user/project bindings win. Never steal an occupied key.
		var key := InputEventKey.new()
		key.physical_keycode = pair[1]
		var occupied := false
		for action in InputMap.get_actions():
			for event in InputMap.action_get_events(action):
				if (
					event is InputEventKey
					and (event.keycode == pair[1] or event.physical_keycode == pair[1])
				):
					occupied = true
		if occupied:
			continue
		InputMap.add_action(pair[0])
		InputMap.action_add_event(pair[0], key)


func _install_key_listener() -> void:
	# Existing modal minigames consume all keyboard input. Observe these two
	# debug actions first, so blocked saves still report why they were refused.
	key_listener = ManualSaveKeys.new()
	key_listener.name = "ManualSaveKeys"
	key_listener.adapter = self
	key_listener.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(key_listener)
	get_tree().root.child_entered_tree.connect(_root_child_added)


func _root_child_added(_node: Node) -> void:
	call_deferred("_prioritize_keys")


func _prioritize_keys() -> void:
	if is_instance_valid(key_listener) and is_inside_tree():
		get_tree().root.move_child(key_listener, -1)


func _exit_tree() -> void:
	if get_tree().root.child_entered_tree.is_connected(_root_child_added):
		get_tree().root.child_entered_tree.disconnect(_root_child_added)
	if is_instance_valid(key_listener):
		key_listener.queue_free()


func handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey:
		return false
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if not event.pressed:
		keys_down.erase(key)
		return false
	if not OS.is_debug_build():
		return false
	var save := (
		InputMap.has_action(SAVE_ACTION) and event.is_action_pressed(SAVE_ACTION, true, true)
	)
	var restore := (
		InputMap.has_action(LOAD_ACTION) and event.is_action_pressed(LOAD_ACTION, true, true)
	)
	if not save and not restore:
		return false
	get_viewport().set_input_as_handled()
	if event.echo or keys_down.has(key):
		return true
	keys_down[key] = true
	if save:
		save_game()
	else:
		load_game()
	return true


func _unsafe() -> bool:
	if busy or get_tree().paused:
		return true
	var room := get_tree().current_scene
	if room == null or not room.can_process():
		return true
	if room.has_method("bedroom_busy") and room.bedroom_busy():
		return true
	# Credits temporarily retains its detached gameplay room for Back. Loading
	# over that menu would orphan the retained room and its physical item nodes.
	if room.scene_file_path == "res://scenes/credits_room.tscn":
		return true
	var player := room.get_node_or_null("Player")
	if player != null and player.has_method("is_external_interaction_locked"):
		if player.is_external_interaction_locked() or not player.can_start_toddler_interaction():
			return true
	var inventory := room.get_node_or_null("ToyInventory")
	if inventory != null:
		if (
			inventory.active_item != null
			or inventory.play_motion.phase != inventory.play_motion.IDLE
		):
			return true
		for toy in inventory.items:
			if toy.state not in [toy.State.WORLD, toy.State.INVENTORY, toy.State.STORED]:
				return true
	# Title's existing fade/new-life transition is also unsafe to replace.
	if (
		room.get_script() != null
		and room.get_script().resource_path == "res://scripts/title_screen.gd"
	):
		if room.get("_starting"):
			return true
	return false


func save_game() -> bool:
	if _unsafe():
		return _message("FINISH CURRENT INTERACTION FIRST")
	var registry := get_parent()
	var room := get_tree().current_scene
	var codec = BedroomState.new() if room.scene_file_path == BedroomState.ROOM else state_data
	if room.scene_file_path not in [ROOM, BedroomState.ROOM]:
		return _message(
			"SAVE FAILED", "Manual saving supports the interaction room and home Bedroom."
		)
	if not registry.has_current_player():
		return _message(
			"SAVE FAILED",
            "No existing CharacterData identity is active. Start an existing new life before testing the room; no placeholder identity was created."
		)
	busy = true
	var world: Dictionary = codec.capture(room, registry.current_player_id)
	var snapshot: Dictionary = registry.registry_snapshot()
	# Freeze the physical trait beside life_stage in the same CharacterData.
	# Legacy gameplay still derives the trait from its established species field.
	if not world.is_empty() and world.has("appearance"):
		for row in snapshot.characters:
			if row.character_id == registry.current_player_id:
				row.metadata["ear_type"] = world.appearance.get(
					"ear_type", str(world.appearance.species).to_upper()
				)
	var decoded := _decode_registry(snapshot)
	if (
		world.is_empty()
		or decoded.is_empty()
		or not _valid_compatibility(_compatibility(), registry.current_player_id)
	):
		busy = false
		return _message(
			"SAVE FAILED",
			codec.error if world.is_empty() else "CharacterRegistry identity is invalid."
		)
	var slot := {
		"save_version": SAVE_VERSION,
		"registry": snapshot,
		"gameplay": world,
		"compatibility": _compatibility()
	}
	# Validate the same ownership/shape rules used by Load before writing anything.
	if not codec.validate(world):
		busy = false
		return _message("SAVE FAILED", codec.error)
	var payload := snapshot.duplicate(true)
	payload["manual_save"] = slot
	var ok := AtomicJSON.write(registry.persistence_path, payload)
	if ok:
		registry.manual_slot = slot.duplicate(true)
		registry.persistence_read_failed = false
	busy = false
	return _message(
		"GAME SAVED" if ok else "SAVE FAILED",
		"" if ok else "Could not verify/replace the save file. Previous save was kept.",
		ok
	)


func load_game() -> bool:
	if _unsafe():
		return _message("FINISH CURRENT INTERACTION FIRST")
	var registry := get_parent()
	if not FileAccess.file_exists(registry.persistence_path):
		return _message("NO SAVE FOUND")
	var file := FileAccess.open(registry.persistence_path, FileAccess.READ)
	if file == null:
		return _message("SAVE COULD NOT BE LOADED", "Save file cannot be read.")
	if file.get_length() > 16 * 1024 * 1024:
		file.close()
		return _message("SAVE COULD NOT BE LOADED", "Save file exceeds this format's size limit.")
	var parsed = AtomicJSON.parse(file.get_as_text())
	file.close()
	if (
		not parsed is Dictionary
		or not StateData.number(
			parsed.get("schema_version"), registry.SAVE_SCHEMA_VERSION, registry.SAVE_SCHEMA_VERSION
		)
	):
		return _message("SAVE COULD NOT BE LOADED", "Invalid JSON or unsupported registry version.")
	if not parsed.has("manual_save"):
		return _message(
			"NO SAVE FOUND", "Existing character registry has no manual gameplay checkpoint yet."
		)
	var slot = parsed.manual_save
	if (
		not slot is Dictionary
		or not StateData.number(slot.get("save_version"), SAVE_VERSION, SAVE_VERSION)
		or not slot.get("registry") is Dictionary
	):
		return _message("SAVE COULD NOT BE LOADED", "Unsupported or incomplete manual save.")
	var decoded := _decode_registry(slot.registry)
	if (
		decoded.is_empty()
		or not _valid_compatibility(
			slot.get("compatibility"), slot.registry.get("current_player_id")
		)
	):
		return _message(
			"SAVE COULD NOT BE LOADED", "Invalid CharacterData/household/compatibility references."
		)
	var saved_room = (
		str(slot.get("gameplay", {}).get("room_id", ""))
		if slot.get("gameplay") is Dictionary
		else ""
	)
	if saved_room == BedroomState.ROOM:
		return _message("BEDROOM UNAVAILABLE", "This save needs the private furniture pack. Your save is unchanged.")
	var codec = BedroomState.new() if saved_room == BedroomState.ROOM else state_data
	if not codec.validate(slot.get("gameplay")):
		return _message("SAVE COULD NOT BE LOADED", codec.error)
	busy = true
	# Synchronous staging: no process/physics frame, input or render occurs before
	# validation completes. All staged nodes belong to their own new room.
	var packed := load(saved_room) as PackedScene
	if packed == null:
		busy = false
		return _message("SAVE COULD NOT BE LOADED", "Saved room resource is unavailable.")
	var staged := packed.instantiate()
	if saved_room == BedroomState.ROOM:
		staged.restore_characters = decoded.characters
		staged.restore_state = slot.gameplay
		staged.restore_compatibility = slot.compatibility
	# Reuse immutable procedural texture resources if the old room is still live.
	# Its bed uses named generated textures; regenerating those same cache paths
	# while staging would produce Godot resource-path conflicts. No art changes.
	var live_room := get_tree().current_scene
	if live_room != null and live_room.scene_file_path == ROOM and saved_room == ROOM:
		for node in staged.find_children("*", "", true, false):
			var live := live_room.get_node_or_null(staged.get_path_to(node))
			if live != null and live.get_script() == node.get_script():
				var cache = live.get("_variant_textures")
				if cache is Dictionary:
					node.set("_variant_textures", cache.duplicate())
	staged.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(staged)
	if saved_room == ROOM:
		staged._install_character_needs()
		staged._install_inventory_ui()
	var ok: bool = codec.restore(staged, slot.gameplay)
	if ok and saved_room == ROOM:
		# Reuse the wardrobe's existing per-character file. Write only after every
		# gameplay/reference/capacity check succeeds, before committing live state.
		var path := state_data.wardrobe_path(slot.registry.current_player_id)
		ok = AtomicJSON.write(path, {"version": 1, "slots": slot.gameplay.outfit_slots})
		if not ok:
			codec.error = "Could not restore the existing wardrobe slot file. Live game was kept."
	if not ok:
		staged.free()
		busy = false
		return _message("SAVE COULD NOT BE LOADED", codec.error)
	# No fallible operations after this point. Replace, do not append to, the room.
	var old := get_tree().current_scene
	registry.characters = decoded.characters
	registry.households = decoded.households
	registry.current_player_id = slot.registry.current_player_id
	registry.manual_slot = slot.duplicate(true)
	registry.persistence_read_failed = false
	var global := get_node("/root/GlobalData")
	for key in slot.compatibility:
		global.set(key, slot.compatibility[key])
	registry.world_calendar.observe(registry.characters,registry.current_player_id)
	registry.age_system.restore(decoded.clock)
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	# During staging both adapters coexist. Godot gives the second root
	# observer a temporary name. Transfer the name only on a committed load.
	var adapter := staged.get_node_or_null("NeedsIntegration")
	if adapter != null:
		var listener: Node = adapter.get("_debug_input")
		var prior := get_tree().root.get_node_or_null("NeedsDebugInput")
		if is_instance_valid(listener):
			if prior != null and prior != listener and prior.is_queued_for_deletion():
				prior.name = "RetiringNeedsInput"
			listener.name = "NeedsDebugInput"
	get_tree().current_scene = staged
	staged.process_mode = Node.PROCESS_MODE_INHERIT
	_prioritize_keys()
	registry.current_player_changed.emit(registry.current_player_id)
	busy = false
	return _message("GAME LOADED", "", true)


func _decode_registry(data: Dictionary, resolve_legacy_nations := false) -> Dictionary:
	if (
		not StateData.number(data.get("schema_version"), 1, 1)
		or not data.get("characters") is Array
		or not data.get("households") is Array
		or not data.get("current_player_id") is String
	):
		return {}
	var clock := SaveDates.clock_for(data)
	if clock.is_empty():
		return {}
	var candidate = get_parent().get_script().new()
	if not candidate.age_system.restore(clock):
		candidate.free()
		return {}
	var valid := true
	for source in data.characters:
		var row := SaveDates.prepare(source,clock,not data.has("world_clock"))
		if not _typed_record(row, candidate.CharacterDataScript.new().to_dict()):
			valid = false
			break
		var character = candidate.CharacterDataScript.from_dict(row)
		if (
			not candidate.age_system.bind(character)
			or not _json_equal(character.to_dict(), row)
			or not character.validate().is_empty()
			or candidate.characters.has(character.character_id)
		):
			valid = false
			break
		if resolve_legacy_nations:
			character.nation_id = get_node("/root/NationDatabase").resolve_nation_id(
				character.nation_id
			)
		candidate.characters[character.character_id] = character
	for row in data.households:
		if not _typed_record(row, candidate.HouseholdDataScript.new().to_dict()):
			valid = false
			break
		var household = candidate.HouseholdDataScript.from_dict(row)
		if (
			not _json_equal(household.to_dict(), row)
			or household.household_id.is_empty()
			or candidate.households.has(household.household_id)
		):
			valid = false
			break
		if resolve_legacy_nations:
			household.nation_id = get_node("/root/NationDatabase").resolve_nation_id(
				household.nation_id
			)
		candidate.households[household.household_id] = household
	candidate.current_player_id = data.current_player_id
	if not candidate.has_current_player() or not candidate.validate_integrity().is_empty():
		valid = false
	for character in candidate.characters.values():
		if (
			not character.household_id.is_empty()
			and not candidate.households.has(character.household_id)
		):
			valid = false
	for household in candidate.households.values():
		for id in household.parent_ids + household.child_ids:
			if not candidate.characters.has(id) or id not in household.member_ids:
				valid = false
	var result := (
		{"characters": candidate.characters, "households": candidate.households, "clock":clock} if valid else {}
	)
	candidate.free()
	return result


func _json_equal(a: Variant, b: Variant) -> bool:
	# JSON numbers decode as floats; normalize before Dictionary equality.
	return (
		JSON.parse_string(JSON.stringify(a, "", true, true))
		== JSON.parse_string(JSON.stringify(b, "", true, true))
	)


func _typed_record(row: Variant, template: Dictionary) -> bool:
	if not row is Dictionary or row.size() != template.size():
		return false
	for key in template:
		if not row.has(key):
			return false
		var expected = template[key]
		var value = row[key]
		if expected is int:
			if not StateData.number(value, -1000000000, 1000000000) or int(value) != value:
				return false
		elif expected is Array:
			if not value is Array:
				return false
			for id in value:
				if not id is String:
					return false
		elif typeof(expected) != typeof(value):
			return false
	return true


const COMPATIBILITY_FIELDS := [
	"current_character_id",
	"current_baby_skin",
	"current_blanket_color",
	"current_birth_nation",
	"current_birth_city",
	"current_family_wealth",
	"current_health_note",
	"current_sibling_count"
]


func _compatibility() -> Dictionary:
	var result := {}
	for key in COMPATIBILITY_FIELDS:
		result[key] = get_node("/root/GlobalData").get(key)
	return result


func _valid_compatibility(data: Variant, id: Variant) -> bool:
	if (
		not data is Dictionary
		or data.size() != COMPATIBILITY_FIELDS.size()
		or not data.get("current_character_id") is String
		or data.current_character_id != id
	):
		return false
	for key in COMPATIBILITY_FIELDS:
		if key == "current_sibling_count":
			if not StateData.number(data.get(key), 0, 10000) or int(data[key]) != data[key]:
				return false
		elif not data.get(key) is String:
			return false
	return true


func _message(message: String, detail := "", success := false) -> bool:
	last_message = message
	last_detail = detail
	if not detail.is_empty():
		push_warning(message + ": " + detail)
	if feedback == null:
		_build_feedback()
	label.text = message
	label.tooltip_text = detail
	feedback.show()
	feedback_seconds = 3.0
	operation_finished.emit(message, detail)
	return success


func _build_feedback() -> void:
	feedback = CanvasLayer.new()
	feedback.layer = 90
	add_child(feedback)
	var root := Control.new()
	feedback.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var panel := NinePatchRect.new()
	panel.texture = preload("res://assets/ui/dubyuchi_needs/panel.png")
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 16
	panel.offset_right = 394
	panel.offset_top = -86
	panel.offset_bottom = -16
	panel.patch_margin_left = 26
	panel.patch_margin_right = 26
	panel.patch_margin_top = 26
	panel.patch_margin_bottom = 26
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = Label.new()
	panel.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("382b25"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if feedback_seconds > 0:
		feedback_seconds -= delta
		if feedback_seconds <= 0:
			feedback.hide()
