extends RefCounted
## Small in-memory container. References existing physical items; creates none.
signal contents_changed
const Toy = preload("res://scripts/toys/pickup/pickup_toy.gd")
const TOY_BOX_CAPACITY := 12
var container_id := ""
var capacity := TOY_BOX_CAPACITY
var accepted_item_categories: Array[StringName] = [&"Toy"]
var slots: Array = []
var last_error := ""
var _transferring := false


func _init(id: String = "", max_items: int = TOY_BOX_CAPACITY) -> void:
	container_id = id
	capacity = maxi(0, max_items)
	slots.resize(capacity)


func count() -> int:
	return slots.size() - slots.count(null)


func stored_item_ids() -> Array[String]:
	var result: Array[String] = []
	for item in slots:
		if is_instance_valid(item):
			result.append(item.item_id)
	return result


func snapshot() -> Dictionary:
	return {
		"container_id": container_id,
		"capacity": capacity,
		"accepted_item_categories": accepted_item_categories.duplicate(),
		"stored_item_ids": stored_item_ids()
	}


func _registered(item: Variant, inventory: Node) -> bool:
	if not is_instance_valid(item) or not item is Toy or not is_instance_valid(inventory):
		return false
	if item.controller != inventory or item.item_id.is_empty() or inventory.items.count(item) != 1:
		return false
	# A duplicate ID is rejected rather than silently replacing another object.
	var ids := 0
	for candidate in inventory.items:
		if is_instance_valid(candidate) and candidate.item_id == item.item_id:
			ids += 1
	return ids == 1


func store_rejection(item: Variant, inventory: Node) -> String:
	if _transferring:
		return "TRANSFER IN PROGRESS"
	if not _registered(item, inventory):
		return "ITEM UNAVAILABLE"
	if not accepted_item_categories.has(item.item_category):
		return "TOYS ONLY"
	if (
		item.state != Toy.State.INVENTORY
		or inventory.slots.count(item) != 1
		or item.storage_container != null
	):
		return "ITEM NOT IN INVENTORY"
	if slots.has(item) or stored_item_ids().has(item.item_id):
		return "ITEM ALREADY STORED"
	if count() >= capacity or not slots.has(null):
		return "TOY BOX FULL"
	return ""


func store(item: Variant, inventory: Node) -> bool:
	last_error = store_rejection(item, inventory)
	if not last_error.is_empty():
		return false
	_transferring = true
	var source: int = inventory.slots.find(item)
	var destination := slots.find(null)
	inventory.slots[source] = null
	slots[destination] = item
	item.storage_container = self
	item.set_state(Toy.State.STORED)
	# Both ownership tables and state are consistent before any UI notification.
	contents_changed.emit()
	inventory.inventory_changed.emit()
	_transferring = false
	return true


func take_rejection(index: int, inventory: Node) -> String:
	if _transferring:
		return "TRANSFER IN PROGRESS"
	if index < 0 or index >= slots.size():
		return "ITEM UNAVAILABLE"
	var item = slots[index]
	if not _registered(item, inventory):
		return "ITEM UNAVAILABLE"
	if (
		item.state != Toy.State.STORED
		or item.storage_container != self
		or slots.count(item) != 1
		or inventory.slots.has(item)
	):
		return "ITEM NOT STORED HERE"
	var reason: String = inventory.pocket_rejection(item)
	if not reason.is_empty():
		return reason
	return ""


func take(index: int, inventory: Node) -> bool:
	last_error = take_rejection(index, inventory)
	if not last_error.is_empty():
		return false
	_transferring = true
	var item = slots[index]
	var destination: int = inventory.first_free_pocket_slot()
	slots[index] = null
	inventory.slots[destination] = item
	item.storage_container = null
	item.set_state(Toy.State.INVENTORY)
	contents_changed.emit()
	inventory.inventory_changed.emit()
	_transferring = false
	return true
