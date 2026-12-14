extends Interactable
class_name BuildingBlocksToy

signal play_requested(toy: BuildingBlocksToy, actor: Node)

const ACTION_PLAY: StringName = &"play_blocks"

@onready var interaction_marker: Marker2D = $InteractionPosition


func get_interaction_anchor_global_position(_actor: Node) -> Vector2:
    return interaction_marker.global_position


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    return [make_interaction(ACTION_PLAY, "Play With Blocks", "Play With Blocks")]


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    if action_id != ACTION_PLAY or actor == null:
        return false
    play_requested.emit(self, actor)
    return true
