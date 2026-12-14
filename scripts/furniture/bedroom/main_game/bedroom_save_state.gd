extends RefCounted
## Room codec registered in the existing atomic CharacterRegistry save adapter.
const ROOM = "res://scenes/homes/home_bedroom.tscn"
const State = preload("res://scripts/persistence/gameplay_state.gd")
const Fixture = preload("res://scripts/furniture/bedroom/main_game/bedroom_fixture.gd")
var error := ""


func fail(message: String) -> bool:
	error = message
	return false


func capture(room: Node, _character_id: String) -> Dictionary:
	var rows = {}
	for id in room.furniture:
		rows[id] = room.furniture[id].get_state()
	var needs = {}
	if room.actor and room.actor.has_node("CharacterNeeds"):
		needs = room.actor.get_node("CharacterNeeds").export_state()
	return {
		"room_id": ROOM,
		"active_character_id": room.active_character_id,
		"player_position": [room.actor.position.x, room.actor.position.y] if room.actor else [0, 0],
		"furniture": rows,
		"needs": needs
	}


func validate(data: Variant) -> bool:
	if not data is Dictionary or data.get("room_id") != ROOM:
		return fail("Unsupported Bedroom room.")
	if (
		not data.get("active_character_id") is String
		or not State.vector(data.get("player_position"))
	):
		return fail("Invalid Bedroom actor reference/position.")
	if not data.get("furniture") is Dictionary or not data.get("needs") is Dictionary:
		return fail("Missing Bedroom state.")
	var catalog = Fixture.catalog()
	if data.furniture.size() != catalog.size():
		return fail("Bedroom furniture set mismatch.")
	var expected = {}
	for id in catalog:
		expected["home.bedroom." + id] = id
	for id in data.furniture:
		var row = data.furniture[id]
		if not expected.has(id) or not row is Dictionary or row.get("furniture_id") != expected[id]:
			return fail("Invalid Bedroom instance ID.")
		if (
			not State.vector(row.get("position"))
			or not row.get("open") is bool
			or not row.get("crib_state") is String
		):
			return fail("Invalid furniture state.")
		if (
			row.furniture_id == "CRIB_01"
			and row.crib_state not in ["INFANT_CRIB_SLEEP", "INFANT_CRIB_AWAKE_LYING"]
		):
			return fail("Invalid crib state.")
	return true


func restore(room: Node, data: Dictionary) -> bool:
	if not validate(data):
		return false
	if room.character(data.active_character_id) == null:
		return fail("Missing saved household character.")
	for id in data.furniture:
		if not room.furniture.has(id):
			return fail("Missing furniture instance.")
		room.furniture[id].apply_state(data.furniture[id])
	if room.actor:
		# Earlier saves recorded zero for ages that had no Bedroom actor.
		if data.player_position != [0, 0] or room.active_age in ["child", "toddler"]:
			room.actor.position = Vector2(data.player_position[0], data.player_position[1])
		if room.actor.has_node("CharacterNeeds") and not data.needs.is_empty():
			if not room.actor.get_node("CharacterNeeds").import_state(data.needs):
				return fail("Invalid existing needs state.")
	return true
