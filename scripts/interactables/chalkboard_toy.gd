extends Interactable
class_name ChalkboardToy

signal draw_requested(toy: ChalkboardToy, actor: Node)


func get_interaction_anchor_global_position(_actor: Node) -> Vector2:
    return $InteractionPosition.global_position


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    return [make_interaction(&"draw_chalkboard", "Draw on Chalkboard", "Draw on Chalkboard")]


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    if action_id != &"draw_chalkboard" or actor == null:
        return false
    draw_requested.emit(self, actor)
    return true
