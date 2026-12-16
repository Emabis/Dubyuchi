extends Node

signal current_player_changed(character_id: String)
signal character_registered(character_id: String)
signal household_registered(household_id: String)
signal registry_saved(character_count: int, household_count: int)

const SAVE_PATH: String = "user://character_data_v1.json"
const SAVE_SCHEMA_VERSION: int = 1
const CharacterDataScript = preload("res://scripts/data/character_data.gd")
const HouseholdDataScript = preload("res://scripts/data/household_data.gd")
const RandomBirthGeneratorScript = preload("res://scripts/random_birth_generator.gd")

const AtomicJSON = preload("res://scripts/persistence/atomic_json.gd")
# Existing registry file also contains the one frozen manual gameplay checkpoint.
# Legacy character registration writes never replace that checkpoint.
var persistence_path: String = SAVE_PATH
var manual_slot: Dictionary = {}
var persistence_read_failed := false
var gameplay_persistence: Node

const Ages = preload("res://scripts/calendar/world_calendar.gd")
var age_system := Ages.new()
var world_calendar: Ages:
	get: return age_system
var characters: Dictionary = {}
var households: Dictionary = {}
var current_player_id: String = ""


func _ready() -> void:
	current_player_changed.connect(func(id): world_calendar.observe(characters,id))
	gameplay_persistence = preload("res://scripts/persistence/gameplay_save.gd").new()
	gameplay_persistence.name = "ManualGameplaySave"
	add_child(gameplay_persistence)
	load_from_disk()


func handle_save_load_input(event: InputEvent) -> bool:
	return (
		gameplay_persistence.handle_input(event)
		if is_instance_valid(gameplay_persistence)
		else false
	)


func _input(event: InputEvent) -> void:
	handle_save_load_input(event)


func save_game() -> bool:
	return gameplay_persistence.save_game()


func load_game() -> bool:
	return gameplay_persistence.load_game()


func start_new_random_life(seed_value: int = -1) -> CharacterData:
	var result: Dictionary = {}
	var candidate_seed := seed_value
	for attempt in range(16):
		result = RandomBirthGeneratorScript.generate_birth(NationDatabase, candidate_seed)
		if result.is_empty():
			return null
		if not _birth_result_collides(result):
			break
		if seed_value < 0:
			candidate_seed = int(result.get("seed", 0)) + attempt + 1
		else:
			candidate_seed = seed_value + attempt + 1

	if result.is_empty() or _birth_result_collides(result):
		push_error("Unable to allocate unique IDs for the generated life.")
		return null

	var generated_characters: Variant = result.get("characters", [])
	if not (generated_characters is Array):
		push_error("Random birth result did not contain a character array.")
		return null
	# The first newborn defines the epoch. Later births use today's date.
	if characters.is_empty():
		var initial := Ages.Dates.normalize(world_calendar.settings.start_date)
		var first := world_calendar.snapshot()
		first.date = result.player.birthday if initial.is_empty() else initial
		if not world_calendar.restore(first):
			return null
	var now := age_system.current_date
	for person in generated_characters:
		if person is CharacterData:
			var dob: Dictionary = person.birthday
			if person.age == 0:
				dob = now.duplicate()
			else:
				dob.year = now.year - person.age
				if Ages.Dates.key(dob) > Ages.Dates.key(now):
					dob.year -= 1
			person.birthday = dob
			if not age_system.bind(person):
				return null
	for character_value in generated_characters:
		if character_value is CharacterData:
			_register_character_internal(character_value)

	var household_value: Variant = result.get("household")
	if household_value is HouseholdData:
		_register_household_internal(household_value)

	var player_value: Variant = result.get("player")
	if not (player_value is CharacterData):
		push_error("Random birth result did not contain a player character.")
		return null
	current_player_id = player_value.character_id
	current_player_changed.emit(current_player_id)
	save_to_disk()
	return player_value


func register_character(character: CharacterData, save_immediately: bool = true) -> bool:
	if character == null:
		return false
	if character.character_id.is_empty() or characters.has(character.character_id):
		return false
	if not age_system.bind(character):
		return false
	_register_character_internal(character)
	if save_immediately:
		save_to_disk()
	return true


func register_household(household: HouseholdData, save_immediately: bool = true) -> bool:
	if household == null:
		return false
	if household.household_id.is_empty() or households.has(household.household_id):
		return false
	_register_household_internal(household)
	if save_immediately:
		save_to_disk()
	return true


func has_current_player() -> bool:
	return not current_player_id.is_empty() and characters.has(current_player_id)


func get_current_player() -> CharacterData:
	return get_character(current_player_id)


func get_character(character_id: String) -> CharacterData:
	return characters.get(character_id) as CharacterData


func get_household(household_id: String) -> HouseholdData:
	return households.get(household_id) as HouseholdData


func get_current_household() -> HouseholdData:
	var player := get_current_player()
	if player == null:
		return null
	return get_household(player.household_id)


func get_characters(character_ids: Array[String]) -> Array[CharacterData]:
	var result: Array[CharacterData] = []
	for character_id in character_ids:
		var character := get_character(character_id)
		if character != null:
			result.append(character)
	return result


func get_parents(character_id: String) -> Array[CharacterData]:
	var character := get_character(character_id)
	if character == null:
		return []
	return get_characters(character.parent_ids)


func get_siblings(character_id: String) -> Array[CharacterData]:
	var character := get_character(character_id)
	if character == null:
		return []
	return get_characters(character.sibling_ids)


func set_character_age(character_id: String, new_age: int) -> bool:
	# Compatibility call cannot fabricate a birthday or rewrite a registered age.
	var character := get_character(character_id)
	return character != null and character.age == new_age


func advance_to(date: Dictionary, persist := true) -> bool:
	if not age_system.advance_to(date, characters):
		return false
	return not persist or characters.is_empty() or save_to_disk()


func registry_snapshot() -> Dictionary:
	# Temporary actors keep some worn items locally in the v35 Bedroom.
	if is_inside_tree():
		var room := get_tree().current_scene
		if room != null and room.has_method("capture_age_equipment"):
			room.capture_age_equipment()
	var character_data: Array[Dictionary] = []
	var character_ids: Array = characters.keys()
	character_ids.sort()
	for character_id in character_ids:
		var character := get_character(str(character_id))
		if character != null:
			character_data.append(character.to_dict())

	var household_data: Array[Dictionary] = []
	var household_ids: Array = households.keys()
	household_ids.sort()
	for household_id in household_ids:
		var household := get_household(str(household_id))
		if household != null:
			household_data.append(household.to_dict())

	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"world_clock": age_system.snapshot(),
		"current_player_id": current_player_id,
		"characters": character_data,
		"households": household_data,
	}


func save_to_disk() -> bool:
	# Do not let an unrelated registration overwrite an unreadable existing file.
	if persistence_read_failed:
		return false
	var payload := registry_snapshot()
	if not manual_slot.is_empty():
		payload["manual_save"] = manual_slot.duplicate(true)
	if not AtomicJSON.write(persistence_path, payload):
		return false
	registry_saved.emit(characters.size(), households.size())
	return true


func load_from_disk() -> bool:
	persistence_read_failed = false
	manual_slot = {}
	if not FileAccess.file_exists(persistence_path):
		return false
	var parsed: Variant = AtomicJSON.parse(FileAccess.get_file_as_string(persistence_path))
	if not (parsed is Dictionary):
		persistence_read_failed = true
		push_warning("CharacterData save is invalid; the file was left untouched.")
		return false
	var payload: Dictionary = parsed
	if (
		not (payload.get("schema_version") is int or payload.get("schema_version") is float)
		or payload.schema_version != SAVE_SCHEMA_VERSION
	):
		persistence_read_failed = true
		push_warning("Unsupported CharacterData save schema; the file was left untouched.")
		return false

	if not payload.get("characters") is Array or not payload.get("households") is Array:
		persistence_read_failed = true
		return false
	if payload.get("manual_save") is Dictionary:
		manual_slot = payload.manual_save.duplicate(true)
	elif payload.has("manual_save"):
		persistence_read_failed = true
		return false
	var decoded: Dictionary = gameplay_persistence._decode_registry(payload, true)
	if decoded.is_empty():
		persistence_read_failed = true
		return false
	characters = decoded.characters
	households = decoded.households
	current_player_id = payload.current_player_id
	world_calendar.observe(characters,current_player_id)
	age_system.restore(decoded.clock)
	return true


func validate_integrity() -> PackedStringArray:
	var errors := PackedStringArray()
	var all_ids: Dictionary = {}
	for character_id in characters:
		if all_ids.has(character_id):
			errors.append("duplicate character ID: " + str(character_id))
		all_ids[character_id] = true
		var character := get_character(str(character_id))
		for error in character.validate():
			errors.append("%s: %s" % [character_id, error])
		if not NationDatabase.has_nation(character.nation_id):
			errors.append("%s references unknown nation %s" % [character_id, character.nation_id])
		elif not NationDatabase.has_city(character.nation_id, character.city_id):
			errors.append("%s references unknown city %s" % [character_id, character.city_id])
		for parent_id in character.parent_ids:
			if not characters.has(parent_id):
				errors.append("%s references missing parent %s" % [character_id, parent_id])
		for sibling_id in character.sibling_ids:
			if not characters.has(sibling_id):
				errors.append("%s references missing sibling %s" % [character_id, sibling_id])

	for household_id in households:
		var household := get_household(str(household_id))
		if not NationDatabase.has_city(household.nation_id, household.city_id):
			errors.append("%s references an invalid nation/city pair" % household_id)
		for member_id in household.member_ids:
			if not characters.has(member_id):
				errors.append("%s references missing member %s" % [household_id, member_id])
	return errors


func get_registry_summary() -> Dictionary:
	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"world_clock": age_system.snapshot(),
		"current_player_id": current_player_id,
		"character_count": characters.size(),
		"household_count": households.size(),
		"save_path": SAVE_PATH,
	}


func _register_character_internal(character: CharacterData) -> void:
	characters[character.character_id] = character
	character_registered.emit(character.character_id)


func _register_household_internal(household: HouseholdData) -> void:
	households[household.household_id] = household
	household_registered.emit(household.household_id)


func _birth_result_collides(result: Dictionary) -> bool:
	var generated_characters: Variant = result.get("characters", [])
	if generated_characters is Array:
		for character_value in generated_characters:
			if character_value is CharacterData and characters.has(character_value.character_id):
				return true
	var household_value: Variant = result.get("household")
	return household_value is HouseholdData and households.has(household_value.household_id)
