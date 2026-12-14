extends Interactable

const GAME := preload("res://scenes/minigames/xylophone_minigame.tscn")
const ART := preload("res://scripts/minigames/xylophone_art.gd")
var minigame: CanvasLayer
var _hidden_controls: Dictionary = {}


func _ready() -> void:
    super._ready()
    var art := ART.new()
    art.position = Vector2(-68, -82)
    art.scale = Vector2(0.65, 0.65)
    add_child(art)
    minigame = GAME.instantiate()
    add_child(minigame)
    minigame.minigame_opened.connect(_on_opened)
    minigame.minigame_closed.connect(_on_closed)


func can_interact(actor: Node) -> bool:
    if not super.can_interact(actor) or minigame.is_minigame_open():
        return false
    if (
        actor.has_method("is_external_interaction_locked")
        and actor.is_external_interaction_locked()
    ):
        return false
    return (
        actor is Node2D
        and actor.global_position.distance_to($InteractionPosition.global_position) <= 108.0
    )


func get_interaction_anchor_global_position(_actor: Node) -> Vector2:
    return $InteractionPosition.global_position


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    return [make_interaction(&"play_xylophone", "Play Xylophone", "Play Xylophone")]


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    return action_id == &"play_xylophone" and minigame.open_for(actor)


func _on_opened(_actor: Node) -> void:
    _hidden_controls.clear()
    var interface := get_node_or_null("../../../Interface")
    if interface != null:
        for name in ["InteractionUI", "FurnitureControls", "DebugPanel"]:
            var control := interface.get_node_or_null(NodePath(name)) as CanvasItem
            if control != null:
                _hidden_controls[control] = control.visible
                control.hide()
    notify_interactions_changed()


func _on_closed(_actor: Node) -> void:
    for control in _hidden_controls:
        if is_instance_valid(control):
            control.visible = _hidden_controls[control]
    _hidden_controls.clear()
    notify_interactions_changed()
