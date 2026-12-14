extends Area2D
class_name PlayerInteractionDetector
const SlotShortcut = preload("res://scripts/interaction/slot_shortcut.gd")

## Reusable player-side proximity detector.
##
## Interactable Area2Ds advertise themselves on collision layer 3 (value 4).
## This detector is the only side that searches. World objects never poll for
## the player.

signal target_changed(target: Interactable)
signal interactions_changed(target: Interactable, interactions: Array[Dictionary])
signal interaction_options_requested(target: Interactable, interactions: Array[Dictionary])
signal interaction_executed(target: Interactable, action_id: StringName, succeeded: bool)

@export var interaction_action: StringName = &"interact"
@export_range(0.0, 64.0, 1.0) var target_hysteresis: float = 12.0
@export_range(0.02, 0.5, 0.01) var refresh_interval: float = 0.10
@export var debug_enabled: bool = false

var _candidates: Array[Interactable] = []
var _current_target: Interactable = null
var _current_interactions: Array[Dictionary] = []
var _refresh_elapsed: float = 0.0


func _ready() -> void:
    SlotShortcut.install()
    monitoring = true
    monitorable = false
    area_entered.connect(_on_area_entered)
    area_exited.connect(_on_area_exited)
    call_deferred(&"_seed_existing_overlaps")


func _physics_process(delta: float) -> void:
    _refresh_elapsed += delta
    if _refresh_elapsed < refresh_interval:
        return
    _refresh_elapsed = 0.0
    _refresh_target()


func _input(event: InputEvent) -> void:
    if not SlotShortcut.matches(event):
        return
    var actor := get_actor()
    # An active furniture UI owns the keyboard while its existing lock is held.
    if (
        actor.has_method("is_external_interaction_locked")
        and actor.is_external_interaction_locked()
    ):
        return
    # Handle the modified chord before the action menu can treat it as plain 4.
    if SlotShortcut.pressed(event):
        request_slots()
    get_viewport().set_input_as_handled()


func request_slots() -> bool:
    var actor := get_actor()
    if get_tree().paused:
        return false
    if (
        actor.has_method("can_start_toddler_interaction")
        and not actor.can_start_toddler_interaction()
    ):
        return false
    _refresh_target()
    var target := _current_target
    if (
        target == null
        or not target.has_method("supports_slots")
        or not target.supports_slots(actor)
    ):
        return false
    var succeeded: bool = target.open_slots(actor)
    interaction_executed.emit(target, SlotShortcut.ACTION, succeeded)
    _refresh_target()
    return succeeded


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed(interaction_action):
        # Do not consume E when there is no interaction target. This preserves
        # existing scene-specific E controls such as the clothing test room.
        if request_interaction():
            get_viewport().set_input_as_handled()


func get_actor() -> Node:
    return get_parent()


func get_current_target() -> Interactable:
    return _current_target


func get_current_interactions() -> Array[Dictionary]:
    return _current_interactions.duplicate(true)


func get_candidate_count() -> int:
    _cleanup_candidates()
    return _candidates.size()


func request_interaction() -> bool:
    var actor := get_actor()
    if (
        actor.has_method("can_start_toddler_interaction")
        and not actor.can_start_toddler_interaction()
    ):
        return false
    _refresh_target()
    if _current_target == null or _current_interactions.is_empty():
        return false
    if _current_interactions.size() == 1:
        execute_option(StringName(_current_interactions[0].get("id", &"")))
        return true
    interaction_options_requested.emit(_current_target, _current_interactions.duplicate(true))
    return true


func execute_option(action_id: StringName) -> bool:
    var actor := get_actor()
    if (
        actor.has_method("can_start_toddler_interaction")
        and not actor.can_start_toddler_interaction()
    ):
        return false
    _refresh_target()
    if _current_target == null:
        return false
    var executed_target := _current_target
    var succeeded := executed_target.perform_interaction(action_id, get_actor())
    interaction_executed.emit(executed_target, action_id, succeeded)
    _refresh_target()
    return succeeded


func _seed_existing_overlaps() -> void:
    for area in get_overlapping_areas():
        _on_area_entered(area)
    _refresh_target()


func _on_area_entered(area: Area2D) -> void:
    var interactable := area as Interactable
    if interactable == null or _candidates.has(interactable):
        return
    _candidates.append(interactable)
    if not interactable.interactions_changed.is_connected(_on_interactable_changed):
        interactable.interactions_changed.connect(_on_interactable_changed)
    if debug_enabled:
        print("[InteractionDetector] Entered: ", interactable.interaction_name)
    _refresh_target()


func _on_area_exited(area: Area2D) -> void:
    var interactable := area as Interactable
    if interactable == null:
        return
    _candidates.erase(interactable)
    if interactable.interactions_changed.is_connected(_on_interactable_changed):
        interactable.interactions_changed.disconnect(_on_interactable_changed)
    if debug_enabled:
        print("[InteractionDetector] Exited: ", interactable.interaction_name)
    _refresh_target()


func _on_interactable_changed(_interactable: Interactable) -> void:
    _refresh_target()


func _cleanup_candidates() -> void:
    var valid_candidates: Array[Interactable] = []
    for candidate in _candidates:
        if candidate != null and is_instance_valid(candidate):
            valid_candidates.append(candidate)
    _candidates = valid_candidates


func _refresh_target() -> void:
    _cleanup_candidates()
    var actor := get_actor()
    var best: Interactable = null
    var best_distance := INF
    var best_priority := -100000

    for candidate in _candidates:
        if not candidate.can_interact(actor):
            continue
        var options := candidate.get_available_interactions(actor)
        if options.is_empty():
            continue
        var distance := global_position.distance_squared_to(
            candidate.get_interaction_anchor_global_position(actor)
        )
        var priority := candidate.get_target_priority(actor)
        if (
            distance < best_distance - 0.01
            or (is_equal_approx(distance, best_distance) and priority > best_priority)
        ):
            best = candidate
            best_distance = distance
            best_priority = priority

    # Keep the current target when it is almost tied with the nearest one. This
    # prevents the prompt from flickering between two adjacent objects.
    if (
        _current_target != null
        and _candidates.has(_current_target)
        and _current_target.can_interact(actor)
        and not _current_target.get_available_interactions(actor).is_empty()
    ):
        var current_distance := global_position.distance_squared_to(
            _current_target.get_interaction_anchor_global_position(actor)
        )
        if current_distance <= best_distance + target_hysteresis * target_hysteresis:
            best = _current_target

    var target_was_changed := best != _current_target
    if target_was_changed:
        _current_target = best
        if debug_enabled:
            print(
                "[InteractionDetector] Target: ", "none" if best == null else best.interaction_name
            )
        target_changed.emit(_current_target)

    var refreshed: Array[Dictionary] = []
    if _current_target != null:
        refreshed = _current_target.get_available_interactions(actor)
    if target_was_changed or refreshed != _current_interactions:
        _current_interactions = refreshed
        interactions_changed.emit(_current_target, _current_interactions.duplicate(true))
