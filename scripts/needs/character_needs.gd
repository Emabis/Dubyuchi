extends Node
class_name CharacterNeeds
## Reusable actor component. Intervals count active gameplay seconds only.
signal need_changed(need: StringName, value: float, previous: float)
signal interaction_effect_applied(source: StringName, changes: Dictionary)
const NEEDS: Array[StringName] = [&"hunger", &"energy", &"hygiene", &"fun", &"social", &"bladder"]
@export var decay_enabled := true
@export var initial_value := 100.0
@export var decay_interval_seconds: Dictionary = {
    "hunger": 216.0,
    "energy": 144.0,
    "hygiene": 216.0,
    "fun": 216.0,
    "social": 216.0,
    "bladder": 144.0
}
@export var simulation_active := true
var _decay_elapsed: Dictionary = {}
var _values: Dictionary = {}


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    for need in NEEDS:
        if not _values.has(need):
            _values[need] = clampf(initial_value, 0.0, 100.0)


func get_need(need: StringName) -> float:
    return float(_values.get(need, clampf(initial_value, 0.0, 100.0))) if need in NEEDS else 0.0


func set_need(need: StringName, value: float) -> bool:
    if need not in NEEDS or not is_finite(value):
        return false
    var previous := get_need(need)
    var next := clampf(value, 0.0, 100.0)
    _values[need] = next
    if next != previous:
        need_changed.emit(need, next, previous)
    return true


func add_need(need: StringName, amount: float) -> bool:
    if not is_finite(amount) or amount < 0.0:
        return false
    return set_need(need, get_need(need) + amount)


func remove_need(need: StringName, amount: float) -> bool:
    if not is_finite(amount) or amount < 0.0:
        return false
    return set_need(need, get_need(need) - amount)


func is_simulating() -> bool:
    if not is_inside_tree() or not simulation_active or not can_process():
        return false
    var scene := get_tree().current_scene
    return scene != null and scene.is_ancestor_of(self) and get_parent().can_process()


func _process(delta: float) -> void:
    if not decay_enabled or not is_simulating() or not is_finite(delta) or delta <= 0.0:
        return
    for need in NEEDS:
        var interval := float(decay_interval_seconds.get(need, 0.0))
        if not is_finite(interval) or interval <= 0.0:
            continue
        var elapsed := float(_decay_elapsed.get(need, 0.0)) + delta
        var points := floori(elapsed / interval)
        _decay_elapsed[need] = fmod(elapsed, interval)
        if points > 0:
            remove_need(need, float(points))


func apply_interaction_effects(source: StringName, effects: Dictionary) -> void:
    var changed := {}
    for key in effects:
        var need := StringName(key)
        if need not in NEEDS or not effects[key] is Dictionary:
            continue
        var old := get_need(need)
        var effect: Dictionary = effects[key]
        if effect.has("set"):
            set_need(need, float(effect["set"]))
        if effect.has("add"):
            add_need(need, float(effect["add"]))
        if effect.has("remove"):
            remove_need(need, float(effect["remove"]))
        if old != get_need(need):
            changed[need] = get_need(need)
    if not changed.is_empty():
        interaction_effect_applied.emit(source, changed)


static func state_for(value: float) -> String:
    # Values stay continuous. Ceil matches the visible integer and prevents an
    # ambiguous gap between 50 and 51 while a slow fractional decay is underway.
    var display := ceili(clampf(value, 0.0, 100.0))
    if display == 0:
        return "Empty"
    if display <= 25:
        return "Bad"
    if display <= 50:
        return "Okay"
    if display <= 74:
        return "Good"
    return "Very Good"


static func color_for(value: float) -> String:
    match state_for(value):
        "Empty":
            return "empty"
        "Bad":
            return "red"
        "Okay":
            return "yellow"
        _:
            return "green"


func export_state() -> Dictionary:
    var result := {}
    for need in NEEDS:
        result[String(need)] = get_need(need)
    return {"version": 1, "needs": result}


func import_state(data: Dictionary) -> bool:
    if data.get("version") != 1 or not data.get("needs") is Dictionary:
        return false
    var values: Dictionary = data["needs"]
    for need in NEEDS:
        if not values.has(String(need)):
            return false
        var value = values[String(need)]
        if not (value is float or value is int) or not is_finite(float(value)):
            return false
    for need in NEEDS:
        set_need(need, float(values[String(need)]))
    return true
