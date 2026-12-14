extends Node
## Bind supplied bedroom fixtures to existing state models, not new inventories.
var fixture: Node2D
var dresser: Node
var container: RefCounted
var opened := false


func setup(item: Node2D, persistent_id: String = ""):
    var identity = (
        persistent_id if not persistent_id.is_empty() else "bedroom_preview." + str(item.name)
    )
    fixture = item
    if item.definition.bedroom_action == "dresser":
        dresser = load("res://scenes/interactables/dresser_interactable.tscn").instantiate()
        dresser.name = "ExistingDresserState"
        dresser.size_class = "standard"
        dresser.object_id = identity
        add_child(dresser)
        # Fixture already owns supplied art, physical footprint and room input.
        dresser.hide()
        dresser.collision_layer = 0
        dresser.monitoring = false
        dresser.get_node("SolidBody").collision_layer = 0
        dresser.get_node("InteractionCollision").disabled = true
        dresser.interaction_enabled = false
    elif item.definition.bedroom_action == "toy_storage":
        container = load("res://scripts/storage/storage_container.gd").new(identity)


func set_open(value: bool):
    opened = value
    if dresser:
        dresser.set_drawer_state("open" if value else "closed")
    fixture.set_meta("storage_open", value)


func state() -> String:
    if dresser:
        return dresser.get_drawer_state()
    return "open" if opened else "closed"
