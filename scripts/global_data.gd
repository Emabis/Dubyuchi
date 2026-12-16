extends Node
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")

signal new_life_started(character_id: String)

var current_character_id: String = ""
var current_baby_skin: String = ""
var current_blanket_color: String = ""
var current_birth_nation: String = ""
var current_birth_city: String = ""
var current_family_wealth: String = ""
var current_health_note: String = ""
var current_sibling_count: int = 0

const BLANKET_OPTIONS: Array[String] = [
	"pink",
	"blue",
	"mint",
	"purple",
	"coral",
	"green",
	"yellow",
]
const HEALTH_NOTES: Array[String] = [
	"healthy newborn",
	"born early",
	"needs extra checkups",
	"quiet but stable",
	"strong heartbeat",
]
const MONTH_NAMES: Array[String] = [
	"January",
	"February",
	"March",
	"April",
	"May",
	"June",
	"July",
	"August",
	"September",
	"October",
	"November",
	"December",
]

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if CharacterRegistry.has_current_player():
		_sync_compatibility_fields(CharacterRegistry.get_current_player())


func start_new_life(seed_value: int = -1) -> CharacterData:
	var player := CharacterRegistry.start_new_random_life(seed_value)
	if player == null:
		return null
	current_blanket_color = _pick(BLANKET_OPTIONS)
	current_health_note = _pick(HEALTH_NOTES)
	_sync_compatibility_fields(player)
	TimeManager.sync_player()
	new_life_started.emit(player.character_id)
	return player


func generate_new_life_data() -> void:
	# Compatibility wrapper for older scenes. The UI no longer exposes this as a reroll.
	start_new_life()


func has_current_life() -> bool:
	return CharacterRegistry.has_current_player()


func get_current_character() -> CharacterData:
	return CharacterRegistry.get_current_player()


func get_birth_summary() -> String:
	var player := get_current_character()
	if player == null:
		return "No life has been generated."

	var nation := NationDatabase.get_nation(player.nation_id)
	var city := NationDatabase.get_city(player.nation_id, player.city_id)
	var household := CharacterRegistry.get_household(player.household_id)
	var parents := CharacterRegistry.get_parents(player.character_id)
	var siblings := CharacterRegistry.get_siblings(player.character_id)
	var birthday_text := _format_birthday(player.birthday)
	var parent_text := "None recorded"
	if not parents.is_empty():
		var parent_parts: PackedStringArray = []
		for parent in parents:
			var presence := str(parent.metadata.get("presence_status", "present"))
			parent_parts.append("%s (age %d, %s)" % [parent.name, parent.age, presence])
		parent_text = ", ".join(parent_parts)
	var sibling_text := "None"
	if not siblings.is_empty():
		var sibling_parts: PackedStringArray = []
		for sibling in siblings:
			sibling_parts.append("%s (age %d)" % [sibling.name, sibling.age])
		sibling_text = ", ".join(sibling_parts)

	var genetics := player.genetics
	var hair := _expressed_genetic_trait(genetics, "hair_color")
	var eyes := _expressed_genetic_trait(genetics, "eye_color")
	var texture := _expressed_genetic_trait(genetics, "hair_texture")
	var household_structure := "unknown"
	var wealth_band := "unknown"
	var housing := "unknown"
	if household != null:
		household_structure = household.structure.replace("_", " ")
		wealth_band = household.wealth_band.replace("_", " ")
		housing = str(household.circumstances.get("housing_type", "unknown")).replace("_", " ")

	return (
        "Born into a random life — no rerolls\n"
		+ "Name: %s\n" % player.name
		+ "Character ID: %s\n" % player.character_id
		+ (
            "Birthday: %s | Age: %d | Stage: %s\n"
			% [birthday_text, player.age, player.AgeStages.label(player.life_stage)]
		)
		+ (
            "Sex/Gender: %s/%s | IQ: %d\n"
			% [player.sex.capitalize(), player.gender.capitalize(), player.iq]
		)
		+ (
            "Nation: %s (%s) | City: %s (%s)\n"
			% [
				nation.name if nation != null else player.nation_id,
				player.nation_id,
				city.name if city != null else player.city_id,
				player.city_id,
			]
		)
		+ "Household: %s | Wealth: %s | Home: %s\n" % [household_structure, wealth_band, housing]
		+ "Parents: %s\n" % parent_text
		+ "Siblings: %s\n" % sibling_text
		+ (
            "Genetics: %s skin, %s %s hair, %s eyes\n"
			% [
				SkinPalettes.name_for(SkinPalettes.character_color(player)),
				hair.replace("_", " "),
				texture.replace("_", " "),
				eyes.replace("_", " "),
			]
		)
	)


func _sync_compatibility_fields(player: CharacterData) -> void:
	current_character_id = player.character_id
	var nation := NationDatabase.get_nation(player.nation_id)
	var city := NationDatabase.get_city(player.nation_id, player.city_id)
	var household := CharacterRegistry.get_household(player.household_id)
	current_birth_nation = nation.name if nation != null else player.nation_id
	current_birth_city = city.name if city != null else player.city_id
	current_family_wealth = household.wealth_band if household != null else "unknown"
	current_sibling_count = player.sibling_ids.size()
	var skin_index := int(player.genetics.get("skin_tone_index", 0))
	current_baby_skin = "light" if skin_index <= 2 else "dark"
	if current_blanket_color.is_empty():
		current_blanket_color = _pick(BLANKET_OPTIONS)
	if current_health_note.is_empty():
		current_health_note = _pick(HEALTH_NOTES)


func _format_birthday(value: Dictionary) -> String:
	var month := clampi(int(value.get("month", 1)), 1, 12)
	var day := maxi(int(value.get("day", 1)), 1)
	var year := int(value.get("year", 0))
	return "%s %d, Year %d" % [MONTH_NAMES[month - 1], day, year]


func _expressed_genetic_trait(genetics: Dictionary, key: String) -> String:
	var trait_data: Variant = genetics.get(key, {})
	if trait_data is Dictionary:
		return str(trait_data.get("expressed", "unknown"))
	return "unknown"


func _pick(options: Array[String]) -> String:
	return options[_rng.randi_range(0, options.size() - 1)]
