extends RefCounted
class_name RandomBirthGenerator

const CharacterDataScript = preload("res://scripts/data/character_data.gd")
const HouseholdDataScript = preload("res://scripts/data/household_data.gd")
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")

const MALE_NAMES: Array[String] = [
	"Sterlin",
	"Marcus",
	"Devon",
	"Elias",
	"Tobias",
	"Rowan",
	"Kian",
	"Hadrien",
	"Noel",
	"Emery",
	"Felix",
	"Jalen",
	"Callum",
	"Aryan",
	"Reed",
	"Soren",
	"Atlas",
	"Lucian",
	"Caspian",
	"Declan",
	"Theo",
	"Jasper",
	"Orion",
	"Remy",
	"Zane",
	"Ivan",
	"Dorian",
	"Kai",
	"Elliot",
	"Milo",
	"Adrian",
	"Hugo",
	"Oliver",
	"Luca",
	"Finn",
	"Ezra",
	"Nathan",
	"Cole",
	"Ash",
	"Sage",
]

const FEMALE_NAMES: Array[String] = [
	"Maya",
	"Lottie",
	"Imogen",
	"Daisy",
	"Georgia",
	"Amber",
	"Noemi",
	"Breanna",
	"Emilia",
	"Aratani",
	"Lila",
	"Matilda",
	"Takara",
	"Zara",
	"Nova",
	"Lyra",
	"Sera",
	"Veda",
	"Iris",
	"Celeste",
	"Niamh",
	"Freya",
	"Amara",
	"Kira",
	"Raya",
	"Sable",
	"Thea",
	"Vivienne",
	"Elara",
	"Mira",
	"Indigo",
	"Soleil",
	"Lena",
	"Nadia",
	"Hana",
	"Sage",
	"Quinn",
	"Blair",
	"Reeve",
	"Ember",
]

const SURNAMES: Array[String] = [
	"Veth",
	"Ardyn",
	"Corwin",
	"Solas",
	"Dunmore",
	"Helvar",
	"Taren",
	"Brixton",
	"Ostell",
	"Varin",
	"Kaslow",
	"Drevan",
	"Ilmor",
	"Solren",
	"Harvik",
	"Tethis",
	"Corren",
	"Velmar",
	"Ashford",
	"Drakon",
	"Elsmere",
	"Holt",
	"Kiral",
	"Solace",
	"Wren",
	"Calder",
	"Fennick",
	"Graye",
	"Hollow",
	"Irons",
]

const HOUSEHOLD_STRUCTURES: Array[Dictionary] = [
	{"value": "two_parents", "weight": 56.0},
	{"value": "single_mother", "weight": 13.0},
	{"value": "single_father", "weight": 4.0},
	{"value": "divorced_shared_custody", "weight": 9.0},
	{"value": "separated", "weight": 5.0},
	{"value": "widowed_mother", "weight": 4.0},
	{"value": "widowed_father", "weight": 2.0},
	{"value": "two_mothers", "weight": 3.5},
	{"value": "two_fathers", "weight": 3.5},
]

const MULTIPLE_BIRTHS: Array[Dictionary] = [
	{"value": "single", "weight": 96.5},
	{"value": "twin", "weight": 2.7},
	{"value": "triplet", "weight": 0.6},
	{"value": "quad", "weight": 0.2},
]

const PARENT_DYNAMICS: Array[Dictionary] = [
	{"value": "strict", "weight": 2.0},
	{"value": "lenient", "weight": 1.0},
	{"value": "caring", "weight": 2.0},
	{"value": "absent", "weight": 1.0},
]

const HAIR_ALLELES: Array[Dictionary] = [
	{"value": "black", "weight": 12.0},
	{"value": "dark_brown", "weight": 18.0},
	{"value": "brown", "weight": 35.0},
	{"value": "light_brown", "weight": 12.0},
	{"value": "auburn", "weight": 8.0},
	{"value": "blonde", "weight": 10.0},
	{"value": "red", "weight": 5.0},
]

const EYE_ALLELES: Array[Dictionary] = [
	{"value": "brown", "weight": 48.0},
	{"value": "dark_brown", "weight": 17.0},
	{"value": "hazel", "weight": 14.0},
	{"value": "green", "weight": 9.0},
	{"value": "blue", "weight": 9.0},
	{"value": "grey", "weight": 3.0},
]

const HAIR_TEXTURE_ALLELES: Array[Dictionary] = [
	{"value": "straight", "weight": 31.0},
	{"value": "wavy", "weight": 29.0},
	{"value": "curly", "weight": 24.0},
	{"value": "coily", "weight": 16.0},
]

const HAIR_DOMINANCE: Dictionary = {
	"black": 10,
	"dark_brown": 9,
	"brown": 8,
	"light_brown": 7,
	"auburn": 6,
	"blonde": 4,
	"red": 2,
}

const EYE_DOMINANCE: Dictionary = {
	"dark_brown": 7,
	"brown": 6,
	"hazel": 5,
	"green": 4,
	"blue": 3,
	"grey": 2,
}

const TEXTURE_DOMINANCE: Dictionary = {
	"coily": 4,
	"curly": 3,
	"wavy": 2,
	"straight": 1,
}


static func generate_birth(nation_database: Node, seed_value: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var actual_seed := seed_value
	if actual_seed < 0:
		actual_seed = int(Time.get_unix_time_from_system() * 1000000.0) ^ Time.get_ticks_usec()
	rng.seed = actual_seed

	var nation: NationData = nation_database.get_random_nation(rng)
	if nation == null:
		push_error("Random birth failed because the nation database is empty.")
		return {}
	var city: CityData = nation_database.get_random_city(nation.nation_id, rng)
	if city == null:
		push_error("Random birth failed because %s has no cities." % nation.nation_id)
		return {}

	var family_name := SURNAMES[rng.randi_range(0, SURNAMES.size() - 1)]
	var household_id := _new_id("household", rng)
	var structure := str(_weighted_value(HOUSEHOLD_STRUCTURES, rng))
	var wealth_band := _generate_wealth_band(nation, rng)
	var parent_dynamic := str(_weighted_value(PARENT_DYNAMICS, rng))
	var older_ages := _generate_older_sibling_ages(nation.get_average_fertility(), rng)
	var oldest_child_age := 0
	for sibling_age in older_ages:
		oldest_child_age = maxi(oldest_child_age, sibling_age)

	var parent_specs := _get_parent_specs(structure)
	var parent_characters: Array[CharacterData] = []
	var present_parent_ids: Array[String] = []
	var all_parent_ids: Array[String] = []
	var used_given_names: Dictionary = {}
	var first_parent_age := maxi(_triangular_int(rng, 20, 38), 18 + oldest_child_age)
	var first_parent_genetics: Dictionary = {}

	for index in range(parent_specs.size()):
		var spec: Dictionary = parent_specs[index]
		var parent_age := first_parent_age
		if index > 0:
			parent_age = clampi(
				first_parent_age + rng.randi_range(-4, 6), 18 + oldest_child_age, 55
			)
		var parent_sex := str(spec.get("sex", "female"))
		var parent_given := _unique_given_name(parent_sex, used_given_names, rng)
		used_given_names[parent_given] = true
		var genetics := _random_genetics(rng, SkinPalettes.genes_id(first_parent_genetics))
		if first_parent_genetics.is_empty():
			first_parent_genetics = genetics

		var parent := CharacterDataScript.new() as CharacterData
		parent.character_id = _new_id("char", rng)
		parent.given_name = parent_given
		parent.family_name = family_name
		parent.name = "%s %s" % [parent_given, family_name]
		parent.birthday = _random_birthday(-parent_age, rng)
		parent.set_age(parent_age)
		parent.sex = parent_sex
		parent.gender = parent_sex
		parent.iq = generate_iq(rng)
		parent.nation_id = nation.nation_id
		parent.city_id = city.city_id
		parent.genetics = genetics
		parent.metadata = {
			"role": str(spec.get("role", "parent")),
			"presence_status": str(spec.get("presence", "present")),
			"generated_at_birth": true,
		}
		if str(spec.get("presence", "present")) in ["present", "shared_custody", "separated"]:
			parent.household_id = household_id
			present_parent_ids.append(parent.character_id)
		parent_characters.append(parent)
		all_parent_ids.append(parent.character_id)

	var contributor_a: Dictionary = parent_characters[0].genetics
	var contributor_b: Dictionary = parent_characters[1].genetics
	var player_sex := "male" if rng.randf() * 100.0 < nation.get_male_birth_percent() else "female"
	var player_given := _unique_given_name(player_sex, used_given_names, rng)
	used_given_names[player_given] = true
	var player := CharacterDataScript.new() as CharacterData
	player.character_id = _new_id("char", rng)
	player.given_name = player_given
	player.family_name = family_name
	player.name = "%s %s" % [player_given, family_name]
	player.birthday = _random_birthday(0, rng)
	player.set_age(0)
	player.sex = player_sex
	player.gender = player_sex
	player.iq = generate_iq(rng)
	player.nation_id = nation.nation_id
	player.city_id = city.city_id
	player.household_id = household_id
	player.parent_ids = all_parent_ids.duplicate()
	player.genetics = _inherit_genetics(contributor_a, contributor_b, rng)
	player.is_player = true
	player.metadata = {
		"role": "player",
		"birth_order": older_ages.size() + 1,
		"generated_at_birth": true,
	}

	var sibling_characters: Array[CharacterData] = []
	for sibling_age in older_ages:
		var sibling_sex := (
			"male" if rng.randf() * 100.0 < nation.get_male_birth_percent() else "female"
		)
		var sibling_given := _unique_given_name(sibling_sex, used_given_names, rng)
		used_given_names[sibling_given] = true
		var sibling := _make_sibling(
			sibling_given,
			family_name,
			sibling_age,
			sibling_sex,
			nation.nation_id,
			city.city_id,
			household_id,
			all_parent_ids,
			_inherit_genetics(contributor_a, contributor_b, rng),
			_random_birthday(-sibling_age, rng),
			"older_sibling",
			rng
		)
		sibling_characters.append(sibling)

	var birth_type := str(_weighted_value(MULTIPLE_BIRTHS, rng))
	var multiple_count := int({"single": 0, "twin": 1, "triplet": 2, "quad": 3}.get(birth_type, 0))
	var identical_multiple := multiple_count > 0 and rng.randf() < 0.35
	for _index in range(multiple_count):
		var sibling_sex := (
			player.sex
			if identical_multiple
			else ("male" if rng.randf() * 100.0 < nation.get_male_birth_percent() else "female")
		)
		var sibling_given := _unique_given_name(sibling_sex, used_given_names, rng)
		used_given_names[sibling_given] = true
		var sibling_genetics := (
			player.genetics.duplicate(true)
			if identical_multiple
			else (_inherit_genetics(contributor_a, contributor_b, rng))
		)
		var multiple_sibling := _make_sibling(
			sibling_given,
			family_name,
			0,
			sibling_sex,
			nation.nation_id,
			city.city_id,
			household_id,
			all_parent_ids,
			sibling_genetics,
			player.birthday,
			birth_type,
			rng
		)
		multiple_sibling.metadata["identical_multiple"] = identical_multiple
		sibling_characters.append(multiple_sibling)

	var child_ids: Array[String] = [player.character_id]
	for sibling in sibling_characters:
		child_ids.append(sibling.character_id)
	player.sibling_ids = child_ids.duplicate()
	player.sibling_ids.erase(player.character_id)
	for sibling in sibling_characters:
		sibling.sibling_ids = child_ids.duplicate()
		sibling.sibling_ids.erase(sibling.character_id)
	for parent in parent_characters:
		parent.metadata["child_ids"] = child_ids.duplicate()

	var planned_younger_siblings := _generate_planned_younger_count(
		nation.get_average_fertility(), child_ids.size(), rng
	)
	var household := HouseholdDataScript.new() as HouseholdData
	household.household_id = household_id
	household.nation_id = nation.nation_id
	household.city_id = city.city_id
	household.family_name = family_name
	household.structure = structure
	household.wealth_band = wealth_band
	household.parent_ids = present_parent_ids.duplicate()
	household.child_ids = child_ids.duplicate()
	household.member_ids = present_parent_ids.duplicate()
	household.member_ids.append_array(child_ids)
	household.circumstances = {
		"generation_seed": actual_seed,
		"all_parent_ids": all_parent_ids.duplicate(),
		"parent_dynamic": parent_dynamic,
		"economic_security": _economic_security(wealth_band, nation),
		"housing_type": _housing_for_wealth(wealth_band, rng),
		"birth_type": birth_type,
		"identical_multiple": identical_multiple,
		"planned_younger_sibling_count": planned_younger_siblings,
		"poverty_percent_at_birth": float(nation.economy.get("poverty_percent", 0.0)),
		"unemployment_percent_at_birth": float(nation.economy.get("unemployment_percent", 0.0)),
	}

	var characters: Array[CharacterData] = []
	characters.append_array(parent_characters)
	characters.append(player)
	characters.append_array(sibling_characters)
	return {
		"seed": actual_seed,
		"player": player,
		"household": household,
		"characters": characters,
	}


static func generate_iq(rng: RandomNumberGenerator) -> int:
	# Truncated normal distribution: mean 100, standard deviation 15, range 70..145.
	# Rejection sampling avoids a pile-up at the endpoints. IQ is never zero.
	for _attempt in range(24):
		var u1 := maxf(rng.randf(), 0.000001)
		var u2 := rng.randf()
		var standard_normal := sqrt(-2.0 * log(u1)) * cos(TAU * u2)
		var value := roundi(100.0 + standard_normal * 15.0)
		if value >= 70 and value <= 145:
			return value
	return 100


static func _make_sibling(
	given_name: String,
	family_name: String,
	sibling_age: int,
	sibling_sex: String,
	nation_id: String,
	city_id: String,
	household_id: String,
	parent_ids: Array[String],
	genetics: Dictionary,
	birthday: Dictionary,
	role: String,
	rng: RandomNumberGenerator
) -> CharacterData:
	var sibling := CharacterDataScript.new() as CharacterData
	sibling.character_id = _new_id("char", rng)
	sibling.given_name = given_name
	sibling.family_name = family_name
	sibling.name = "%s %s" % [given_name, family_name]
	sibling.birthday = birthday.duplicate(true)
	sibling.set_age(sibling_age)
	sibling.sex = sibling_sex
	sibling.gender = sibling_sex
	sibling.iq = generate_iq(rng)
	sibling.nation_id = nation_id
	sibling.city_id = city_id
	sibling.household_id = household_id
	sibling.parent_ids = parent_ids.duplicate()
	sibling.genetics = genetics.duplicate(true)
	sibling.metadata = {"role": role, "generated_at_birth": true}
	return sibling


static func _get_parent_specs(structure: String) -> Array[Dictionary]:
	match structure:
		"single_mother":
			return [
				{"sex": "female", "role": "mother", "presence": "present"},
				{"sex": "male", "role": "father", "presence": "absent"},
			]
		"single_father":
			return [
				{"sex": "female", "role": "mother", "presence": "absent"},
				{"sex": "male", "role": "father", "presence": "present"},
			]
		"divorced_shared_custody":
			return [
				{"sex": "female", "role": "mother", "presence": "shared_custody"},
				{"sex": "male", "role": "father", "presence": "shared_custody"},
			]
		"separated":
			return [
				{"sex": "female", "role": "mother", "presence": "separated"},
				{"sex": "male", "role": "father", "presence": "separated"},
			]
		"widowed_mother":
			return [
				{"sex": "female", "role": "mother", "presence": "present"},
				{"sex": "male", "role": "father", "presence": "deceased"},
			]
		"widowed_father":
			return [
				{"sex": "female", "role": "mother", "presence": "deceased"},
				{"sex": "male", "role": "father", "presence": "present"},
			]
		"two_mothers":
			return [
				{"sex": "female", "role": "mother", "presence": "present"},
				{"sex": "female", "role": "mother", "presence": "present"},
			]
		"two_fathers":
			return [
				{"sex": "male", "role": "father", "presence": "present"},
				{"sex": "male", "role": "father", "presence": "present"},
			]
		_:
			return [
				{"sex": "female", "role": "mother", "presence": "present"},
				{"sex": "male", "role": "father", "presence": "present"},
			]


static func _generate_older_sibling_ages(
	fertility_children: float, rng: RandomNumberGenerator
) -> Array[int]:
	var weights: Array[Dictionary]
	if fertility_children <= 3.0:
		weights = [
			{"value": 0, "weight": 58.0},
			{"value": 1, "weight": 28.0},
			{"value": 2, "weight": 11.0},
			{"value": 3, "weight": 3.0},
		]
	elif fertility_children <= 5.0:
		weights = [
			{"value": 0, "weight": 38.0},
			{"value": 1, "weight": 30.0},
			{"value": 2, "weight": 20.0},
			{"value": 3, "weight": 9.0},
			{"value": 4, "weight": 3.0},
		]
	elif fertility_children <= 7.0:
		weights = [
			{"value": 0, "weight": 25.0},
			{"value": 1, "weight": 28.0},
			{"value": 2, "weight": 24.0},
			{"value": 3, "weight": 15.0},
			{"value": 4, "weight": 8.0},
		]
	else:
		weights = [
			{"value": 0, "weight": 15.0},
			{"value": 1, "weight": 22.0},
			{"value": 2, "weight": 25.0},
			{"value": 3, "weight": 22.0},
			{"value": 4, "weight": 16.0},
		]
	var count := int(_weighted_value(weights, rng))
	var result: Array[int] = []
	var age_cursor := 0
	for _index in range(count):
		age_cursor += rng.randi_range(2, 4)
		result.append(age_cursor)
	return result


static func _generate_planned_younger_count(
	fertility_children: float, children_at_birth: int, rng: RandomNumberGenerator
) -> int:
	var expected_remaining := maxi(roundi(fertility_children) - children_at_birth, 0)
	var cap := mini(expected_remaining, 4)
	if cap <= 0:
		return 0
	var result := 0
	for _index in range(cap):
		if rng.randf() < 0.55:
			result += 1
	return result


static func _generate_wealth_band(nation: NationData, rng: RandomNumberGenerator) -> String:
	var poverty := clampf(float(nation.economy.get("poverty_percent", 20.0)), 0.0, 95.0)
	var non_poverty := 100.0 - poverty
	var noble_weight := 0.25 if "monarchy" in nation.government.to_lower() else 0.05
	var wealthy_weight := maxf(non_poverty * 0.08, 1.0)
	var comfortable_weight := maxf(non_poverty * 0.25, 3.0)
	var middle_weight := maxf(
		100.0 - poverty - wealthy_weight - comfortable_weight - noble_weight, 1.0
	)
	var weights: Array[Dictionary] = [
		{"value": "destitute", "weight": maxf(poverty * 0.25, 0.5)},
		{"value": "poor", "weight": maxf(poverty * 0.75, 1.0)},
		{"value": "middle", "weight": middle_weight},
		{"value": "comfortable", "weight": comfortable_weight},
		{"value": "wealthy", "weight": wealthy_weight},
		{"value": "noble", "weight": noble_weight},
	]
	return str(_weighted_value(weights, rng))


static func _economic_security(wealth_band: String, nation: NationData) -> String:
	var unemployment := float(nation.economy.get("unemployment_percent", 10.0))
	if wealth_band in ["destitute", "poor"]:
		return "precarious"
	if wealth_band == "middle" and unemployment >= 30.0:
		return "fragile"
	if wealth_band in ["wealthy", "noble"]:
		return "secure"
	return "stable"


static func _housing_for_wealth(wealth_band: String, rng: RandomNumberGenerator) -> String:
	match wealth_band:
		"destitute":
			return str(
				_weighted_value(
					[
						{"value": "temporary_shelter", "weight": 55.0},
						{"value": "crowded_room", "weight": 45.0},
					],
					rng
				)
			)
		"poor":
			return str(
				_weighted_value(
					[
						{"value": "small_rental", "weight": 65.0},
						{"value": "shared_house", "weight": 35.0},
					],
					rng
				)
			)
		"comfortable":
			return "comfortable_home"
		"wealthy":
			return "large_home"
		"noble":
			return "estate"
		_:
			return str(
				_weighted_value(
					[
						{"value": "modest_home", "weight": 72.0},
						{"value": "apartment", "weight": 28.0},
					],
					rng
				)
			)


static func _random_genetics(rng: RandomNumberGenerator, anchor_skin: String = "") -> Dictionary:
	var natural := SkinPalettes.NATURAL_IDS
	var skin_index := rng.randi_range(0, natural.size() - 1)
	var anchor_index := natural.find(anchor_skin)
	if anchor_index >= 0:
		skin_index = clampi(anchor_index + rng.randi_range(-1, 1), 0, natural.size() - 1)
	var skin_id: String = natural[skin_index]
	var hair_a := str(_weighted_value(HAIR_ALLELES, rng))
	var hair_b := str(_weighted_value(HAIR_ALLELES, rng))
	var eye_a := str(_weighted_value(EYE_ALLELES, rng))
	var eye_b := str(_weighted_value(EYE_ALLELES, rng))
	var texture_a := str(_weighted_value(HAIR_TEXTURE_ALLELES, rng))
	var texture_b := str(_weighted_value(HAIR_TEXTURE_ALLELES, rng))
	return {
		"skin_tone_index": SkinPalettes.RAMPS[skin_id].legacy,
		"skin_palette_id": skin_id,
		"hair_color":
		{
			"alleles": [hair_a, hair_b],
			"expressed": _expressed_allele(hair_a, hair_b, HAIR_DOMINANCE),
		},
		"eye_color":
		{
			"alleles": [eye_a, eye_b],
			"expressed": _expressed_allele(eye_a, eye_b, EYE_DOMINANCE),
		},
		"hair_texture":
		{
			"alleles": [texture_a, texture_b],
			"expressed": _expressed_allele(texture_a, texture_b, TEXTURE_DOMINANCE),
		},
		"height_potential_percentile": rng.randi_range(5, 95),
	}


static func _inherit_genetics(
	parent_a: Dictionary, parent_b: Dictionary, rng: RandomNumberGenerator
) -> Dictionary:
	var hair_a := _random_parent_allele(parent_a, "hair_color", rng, "brown")
	var hair_b := _random_parent_allele(parent_b, "hair_color", rng, "brown")
	var eye_a := _random_parent_allele(parent_a, "eye_color", rng, "brown")
	var eye_b := _random_parent_allele(parent_b, "eye_color", rng, "brown")
	var texture_a := _random_parent_allele(parent_a, "hair_texture", rng, "straight")
	var texture_b := _random_parent_allele(parent_b, "hair_texture", rng, "straight")
	var natural := SkinPalettes.NATURAL_IDS
	var a := natural.find(SkinPalettes.genes_id(parent_a))
	var b := natural.find(SkinPalettes.genes_id(parent_b))
	var default_rank := natural.find("tan_gold")
	if a < 0:
		a = b if b >= 0 else default_rank
	if b < 0:
		b = a
	var skin_average := roundi((a + b) * 0.5)
	var height_average := roundi(
		(
			(
				float(parent_a.get("height_potential_percentile", 50))
				+ float(parent_b.get("height_potential_percentile", 50))
			)
			* 0.5
		)
	)
	var skin_id: String = natural[clampi(skin_average + rng.randi_range(-1, 1), 0, natural.size() - 1)]
	return {
		"skin_tone_index": SkinPalettes.RAMPS[skin_id].legacy,
		"skin_palette_id": skin_id,
		"hair_color":
		{
			"alleles": [hair_a, hair_b],
			"expressed": _expressed_allele(hair_a, hair_b, HAIR_DOMINANCE),
		},
		"eye_color":
		{
			"alleles": [eye_a, eye_b],
			"expressed": _expressed_allele(eye_a, eye_b, EYE_DOMINANCE),
		},
		"hair_texture":
		{
			"alleles": [texture_a, texture_b],
			"expressed": _expressed_allele(texture_a, texture_b, TEXTURE_DOMINANCE),
		},
		"height_potential_percentile": clampi(height_average + rng.randi_range(-12, 12), 1, 99),
	}


static func _random_parent_allele(
	genetics: Dictionary, trait_key: String, rng: RandomNumberGenerator, fallback: String
) -> String:
	var trait_data: Variant = genetics.get(trait_key, {})
	if trait_data is Dictionary:
		var alleles: Variant = trait_data.get("alleles", [])
		if alleles is Array and not alleles.is_empty():
			return str(alleles[rng.randi_range(0, alleles.size() - 1)])
	return fallback


static func _expressed_allele(a: String, b: String, dominance: Dictionary) -> String:
	return a if int(dominance.get(a, 0)) >= int(dominance.get(b, 0)) else b


static func _random_birthday(year: int, rng: RandomNumberGenerator) -> Dictionary:
	var month := rng.randi_range(1, 12)
	var days_in_month: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var day := rng.randi_range(1, days_in_month[month - 1])
	return {"year": year, "month": month, "day": day}


static func _unique_given_name(
	sex: String, used_names: Dictionary, rng: RandomNumberGenerator
) -> String:
	var pool := MALE_NAMES if sex == "male" else FEMALE_NAMES
	for _attempt in range(80):
		var candidate := pool[rng.randi_range(0, pool.size() - 1)]
		if not used_names.has(candidate):
			return candidate
	return "%s%d" % [pool[rng.randi_range(0, pool.size() - 1)], used_names.size() + 1]


static func _triangular_int(rng: RandomNumberGenerator, minimum: int, maximum: int) -> int:
	return roundi((rng.randf_range(minimum, maximum) + rng.randf_range(minimum, maximum)) * 0.5)


static func _new_id(prefix: String, rng: RandomNumberGenerator) -> String:
	return (
        "%s_%08x%08x%08x%08x"
		% [
			prefix,
			rng.randi_range(0, 2147483647),
			rng.randi_range(0, 2147483647),
			rng.randi_range(0, 2147483647),
			rng.randi_range(0, 2147483647),
		]
	)


static func _weighted_value(entries: Array, rng: RandomNumberGenerator) -> Variant:
	if entries.is_empty():
		return null
	var total_weight := 0.0
	for entry_value in entries:
		if entry_value is Dictionary:
			total_weight += maxf(float(entry_value.get("weight", 0.0)), 0.0)
	if total_weight <= 0.0:
		return entries[rng.randi_range(0, entries.size() - 1)].get("value")
	var roll := rng.randf_range(0.0, total_weight)
	for entry_value in entries:
		if not (entry_value is Dictionary):
			continue
		roll -= maxf(float(entry_value.get("weight", 0.0)), 0.0)
		if roll <= 0.0:
			return entry_value.get("value")
	return entries.back().get("value")
