extends Area2D
class_name Interactable

## Universal world-object interaction contract.
##
## The player never checks an object's concrete type. It asks this component
## for actions and sends the selected action ID back to the object.

signal interactions_changed(interactable: Interactable)
signal interaction_executed(
    interactable: Interactable, action_id: StringName, actor: Node, succeeded: bool
)

@export var object_id: String = ""
@export var interaction_name: String = "Interactable"
@export var interaction_prompt: String = "Interact"
@export var interaction_enabled: bool = true
@export_range(-100, 100, 1) var interaction_priority: int = 0
@export var persistent_state: Dictionary = {}
@export var debug_enabled: bool = false


func _ready() -> void:
    add_to_group(&"interactable")
    monitoring = true
    monitorable = true
    if object_id.is_empty():
        object_id = String(get_path())


func can_interact(actor: Node) -> bool:
    return interaction_enabled and actor != null and is_instance_valid(actor)


func get_interaction_anchor_global_position(_actor: Node) -> Vector2:
    return global_position


func get_target_priority(_actor: Node) -> int:
    return interaction_priority


func get_available_interactions(actor: Node) -> Array[Dictionary]:
    if not can_interact(actor):
        return []

    var available: Array[Dictionary] = []
    for option in _build_interactions(actor):
        if bool(option.get("enabled", true)):
            available.append(option.duplicate(true))
    available.sort_custom(_sort_interactions)
    return available


func perform_interaction(action_id: StringName, actor: Node) -> bool:
    for option in get_available_interactions(actor):
        if StringName(option.get("id", &"")) != action_id:
            continue
        var succeeded := _execute_interaction(action_id, actor)
        if debug_enabled:
            print("[Interaction] ", interaction_name, " executed ", action_id, " -> ", succeeded)
        interaction_executed.emit(self, action_id, actor, succeeded)
        return succeeded

    if debug_enabled:
        print("[Interaction] Rejected unavailable action ", action_id, " on ", interaction_name)
    interaction_executed.emit(self, action_id, actor, false)
    return false


func get_persistent_state() -> Dictionary:
    return persistent_state.duplicate(true)


func apply_persistent_state(state: Dictionary) -> void:
    persistent_state = state.duplicate(true)
    notify_interactions_changed()


func notify_interactions_changed() -> void:
    interactions_changed.emit(self)


func make_interaction(
    action_id: StringName,
    label: String,
    prompt_text: String = "",
    sort_order: int = 0,
    metadata: Dictionary = {}
) -> Dictionary:
    return {
        "id": action_id,
        "label": label,
        "prompt_text": prompt_text if not prompt_text.is_empty() else label,
        "sort_order": sort_order,
        "enabled": true,
        "metadata": metadata.duplicate(true),
    }


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    return [make_interaction(&"interact", interaction_prompt, interaction_prompt)]


func _execute_interaction(_action_id: StringName, _actor: Node) -> bool:
    return false


func _sort_interactions(a: Dictionary, b: Dictionary) -> bool:
    var a_order := int(a.get("sort_order", 0))
    var b_order := int(b.get("sort_order", 0))
    if a_order == b_order:
        return String(a.get("label", "")) < String(b.get("label", ""))
    return a_order < b_order
