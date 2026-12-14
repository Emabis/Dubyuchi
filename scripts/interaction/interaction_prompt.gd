extends Control
class_name InteractionPrompt

## Temporary, compact interaction prompt with a small multi-action picker.

@export var detector_path: NodePath

@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: Label = $PromptPanel/Margin/PromptLabel
@onready var action_panel: PanelContainer = $ActionPanel
@onready var action_title: Label = $ActionPanel/Margin/Actions/Title
@onready var action_buttons: VBoxContainer = $ActionPanel/Margin/Actions/ActionButtons
@onready var action_help: Label = $ActionPanel/Margin/Actions/Help
@onready var status_label: Label = $StatusLabel
@onready var status_timer: Timer = $StatusTimer

var _detector: PlayerInteractionDetector
var _menu_options: Array[Dictionary] = []


func _ready() -> void:
    _detector = get_node_or_null(detector_path) as PlayerInteractionDetector
    if _detector == null:
        push_error("InteractionPrompt detector_path is invalid: %s" % detector_path)
        visible = false
        return
    _detector.target_changed.connect(_on_target_changed)
    _detector.interactions_changed.connect(_on_interactions_changed)
    _detector.interaction_options_requested.connect(_open_action_menu)
    _detector.interaction_executed.connect(_on_interaction_executed)
    status_timer.timeout.connect(_clear_status)
    action_panel.visible = false
    status_label.visible = false
    _on_interactions_changed(_detector.get_current_target(), _detector.get_current_interactions())


func _unhandled_input(event: InputEvent) -> void:
    if not action_panel.visible:
        return
    if event.is_action_pressed(&"ui_cancel"):
        _close_action_menu()
        get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.pressed and not event.echo:
        var index := _number_key_index(event.keycode)
        if index >= 0 and index < _menu_options.size():
            _select_option(StringName(_menu_options[index].get("id", &"")))
            get_viewport().set_input_as_handled()


func is_action_menu_open() -> bool:
    return action_panel.visible


func cancel_action_menu() -> void:
    _close_action_menu()


func _on_target_changed(_target: Interactable) -> void:
    _close_action_menu()


func _on_interactions_changed(target: Interactable, interactions: Array[Dictionary]) -> void:
    var sitting = _detector.get_actor().get_node_or_null("SittingState")
    if sitting != null and sitting.active:
        prompt_panel.visible = true
        prompt_label.text = sitting.prompt_text()
        _close_action_menu()
        return
    if _actor_is_resting():
        prompt_panel.visible = true
        prompt_label.text = "W — Wake Up"
        _close_action_menu()
        return
    if target == null or interactions.is_empty():
        prompt_panel.visible = false
        _close_action_menu()
        return
    prompt_panel.visible = true
    if interactions.size() == 1:
        prompt_label.text = (
            "E — %s"
            % String(interactions[0].get("prompt_text", interactions[0].get("label", "Interact")))
        )
    else:
        var labels: Array[String] = []
        for option in interactions:
            labels.append(String(option.get("label", "Interact")))
        prompt_label.text = "E — Choose: %s" % " / ".join(labels)
    if target.has_method("supports_slots") and target.supports_slots(_detector.get_actor()):
        prompt_label.text += "\n$ — Open Slots"


func _open_action_menu(target: Interactable, interactions: Array[Dictionary]) -> void:
    _menu_options = interactions.duplicate(true)
    action_title.text = target.interaction_name
    for child in action_buttons.get_children():
        child.queue_free()
    for index in range(_menu_options.size()):
        var option := _menu_options[index]
        var button := Button.new()
        button.focus_mode = Control.FOCUS_ALL
        button.text = "%d — %s" % [index + 1, String(option.get("label", "Interact"))]
        button.pressed.connect(_select_option.bind(StringName(option.get("id", &""))))
        action_buttons.add_child(button)
    action_help.text = "Press 1–9 or click • Esc closes"
    action_panel.visible = true
    await get_tree().process_frame
    if action_buttons.get_child_count() > 0:
        (action_buttons.get_child(0) as Button).grab_focus()


func _select_option(action_id: StringName) -> void:
    _close_action_menu()
    _detector.execute_option(action_id)


func _close_action_menu() -> void:
    action_panel.visible = false
    _menu_options.clear()


func _on_interaction_executed(target: Interactable, action_id: StringName, succeeded: bool) -> void:
    status_label.text = (
        "%s: %s%s"
        % [
            target.interaction_name,
            String(action_id).capitalize(),
            "" if succeeded else " (unavailable)",
        ]
    )
    status_label.visible = true
    status_timer.start()


func _clear_status() -> void:
    status_label.visible = false


func _actor_is_resting() -> bool:
    if _detector == null:
        return false
    var actor := _detector.get_actor()
    return actor != null and actor.has_method(&"is_resting") and bool(actor.call(&"is_resting"))


func _number_key_index(keycode: Key) -> int:
    match keycode:
        KEY_1:
            return 0
        KEY_2:
            return 1
        KEY_3:
            return 2
        KEY_4:
            return 3
        KEY_5:
            return 4
        KEY_6:
            return 5
        KEY_7:
            return 6
        KEY_8:
            return 7
        KEY_9:
            return 8
        _:
            return -1
