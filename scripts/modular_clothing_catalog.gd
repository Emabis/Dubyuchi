class_name ModularClothingCatalog
extends RefCounted

const CATALOG_PATH: String = "res://assets/clothing/modular/catalog.json"
const MERFOLK_PATH: String = "res://assets/characters/clan_clothing/merfolk/toddler/catalog.json"

var _catalog_path: String = CATALOG_PATH

var _items_by_id: Dictionary = {}
var _ordered_ids: Array[String] = []
var _rules: Dictionary = {}


func _init(catalog_path: String = CATALOG_PATH) -> void:
	_catalog_path = catalog_path
	_load_catalog()


func _load_catalog() -> void:
	_items_by_id.clear()
	_ordered_ids.clear()
	_rules.clear()
	var file: FileAccess = FileAccess.open(_catalog_path, FileAccess.READ)
	if file == null:
		push_error("Modular clothing catalog could not be opened: %s" % _catalog_path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		push_error("Modular clothing catalog is not valid JSON: %s" % _catalog_path)
		return
	var catalog: Dictionary = parsed
	_rules = Dictionary(catalog.get("rules", {})).duplicate(true)
	_append_items(catalog.get("items", []))
	if _catalog_path == CATALOG_PATH and FileAccess.file_exists(MERFOLK_PATH):
		var merfolk = JSON.parse_string(FileAccess.get_file_as_string(MERFOLK_PATH))
		if merfolk is Dictionary:
			_append_items(merfolk.get("items", []))
		else:
			push_error("Merfolk toddler clothing catalog is not valid JSON.")


func _append_items(raw_items: Array) -> void:
	for raw_item: Variant in raw_items:
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = Dictionary(raw_item).duplicate(true)
		var item_id: String = String(item.get("id", ""))
		if item_id.is_empty() or _items_by_id.has(item_id):
			continue
		_items_by_id[item_id] = item
		_ordered_ids.append(item_id)


func get_item_data(item_id: String) -> Dictionary:
	var normalized_id: String = item_id.strip_edges().to_lower()
	if not _items_by_id.has(normalized_id):
		return {}
	return Dictionary(_items_by_id[normalized_id]).duplicate(true)


func has_item(item_id: String) -> bool:
	return _items_by_id.has(item_id.strip_edges().to_lower())


func can_equip(item_id: String, gender: String, is_toddler: bool = true) -> bool:
	var item: Dictionary = get_item_data(item_id)
	if item.is_empty() or (item.get("toddler_only", false) and not is_toddler):
		return false
	var allowed_genders: Array = item.get("allowed_genders", [])
	return allowed_genders.is_empty() or allowed_genders.has(gender)


func get_available_item_ids(
	slot: String, gender: String, category: String = "", is_toddler: bool = true
) -> Array[String]:
	var normalized_slot: String = slot.strip_edges().to_lower()
	var normalized_category: String = category.strip_edges().to_lower()
	var result: Array[String] = []
	for item_id: String in _ordered_ids:
		var item: Dictionary = _items_by_id[item_id]
		if String(item.get("slot", "")) != normalized_slot:
			continue
		if item.get("toddler_only", false) and not is_toddler:
			continue
		if (
			not normalized_category.is_empty()
			and String(item.get("category", "")) != normalized_category
		):
			continue
		var allowed_genders: Array = item.get("allowed_genders", [])
		if not allowed_genders.is_empty() and not allowed_genders.has(gender):
			continue
		result.append(item_id)
	return result


func get_rules() -> Dictionary:
	return _rules.duplicate(true)


func get_item_count() -> int:
	return _ordered_ids.size()
