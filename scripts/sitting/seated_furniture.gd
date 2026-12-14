extends Interactable
@export_enum("high_chair", "potty") var seat_context := "high_chair"
@export_enum("Empty", "Pee", "Poop", "Pee + poop") var contents_state := 0
@export_flags("Pee", "Poop") var use_result := 1
var occupant: Node
const CONTENTS = [
    preload("res://assets/furniture/sitting_approved/empty_overlay.png"),
    preload("res://assets/furniture/sitting_approved/pee_overlay.png"),
    preload("res://assets/furniture/sitting_approved/poop_overlay.png"),
    preload("res://assets/furniture/sitting_approved/pee_poop_overlay.png")
]


func _ready():
    super._ready()
    if seat_context == "potty":
        set_contents_state(contents_state)


func can_interact(actor: Node) -> bool:
    var sitting = actor.get_node_or_null("SittingState") if actor != null else null
    return (
        super.can_interact(actor)
        and occupant == null
        and sitting != null
        and sitting.can_enter()
        and actor.global_position.distance_to($StandingAnchor.global_position) <= 116.0
    )


func get_interaction_anchor_global_position(_actor: Node) -> Vector2:
    return $StandingAnchor.global_position


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    var words = "Sit in High Chair" if seat_context == "high_chair" else "Use Potty"
    return [make_interaction(&"sit", words, words)]


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    return action_id == &"sit" and actor.get_node("SittingState").enter(self)


func set_contents_state(value: int):
    contents_state = clampi(value, 0, 3)
    persistent_state["contents"] = contents_state
    if has_node("Contents"):
        $Contents.texture = CONTENTS[contents_state]


func apply_persistent_state(state: Dictionary):
    super.apply_persistent_state(state)
    set_contents_state(int(state.get("contents", 0)))


func _unhandled_input(event: InputEvent):
    # Explicit test-room visual-state control. Nothing empties itself.
    if (
        seat_context != "potty"
        or occupant != null
        or not event.is_action_pressed("potty_preview_state")
        or event.is_echo()
    ):
        return
    var player = get_tree().current_scene.get_node_or_null("Player")
    if player != null and can_interact(player):
        set_contents_state((contents_state + 1) % 4)
        get_viewport().set_input_as_handled()
