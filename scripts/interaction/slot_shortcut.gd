extends RefCounted
## Additive runtime binding: preserves the project's existing input map.
const ACTION: StringName = &"open_storage_slots"


static func install() -> void:
    if not InputMap.has_action(ACTION):
        InputMap.add_action(ACTION)
    var chord := InputEventKey.new()
    chord.physical_keycode = KEY_4
    chord.shift_pressed = true
    if not InputMap.action_has_event(ACTION, chord):
        InputMap.action_add_event(ACTION, chord)
    # Also accept keyboards that report the dollar symbol as the logical key.
    for shifted in [false, true]:
        var symbol := InputEventKey.new()
        symbol.keycode = KEY_DOLLAR
        symbol.shift_pressed = shifted
        if not InputMap.action_has_event(ACTION, symbol):
            InputMap.action_add_event(ACTION, symbol)


static func matches(event: InputEvent) -> bool:
    return event is InputEventKey and InputMap.has_action(ACTION) and event.is_action(ACTION, true)


static func pressed(event: InputEvent) -> bool:
    return matches(event) and event.pressed and not event.echo
