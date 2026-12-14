extends Node
## Room adapter only: observes existing interactions; owns no movement locks.
const Needs = preload("res://scripts/needs/character_needs.gd")
const HUD = preload("res://scenes/ui/needs_hud.tscn")
const DEBUG_DRAIN_ACTION := &"debug_drain_all_needs"
const DEBUG_DRAIN_AMOUNT := 20.0


# A root-level input listener receives the debug chord before modal minigames.
# It owns no Needs data and is removed with this room adapter.
class NeedsDebugInput:
    extends Node
    var adapter: Node

    func _input(event: InputEvent) -> void:
        if is_instance_valid(adapter):
            adapter._debug_drain_input(event)


var _debug_input: Node
var _debug_keys_down: Dictionary = {}
@export var temporary_shortcuts_enabled := true
@export var sleep_energy_interval_seconds := 2.0
@export var sleep_energy_gain := 1.0
@export var block_fun_gain := 5.0
@export var block_fun_cooldown_seconds := 0.25
@export var chalk_fun_gain := 1.0
@export var chalk_fun_interval_seconds := 0.5
@export var note_fun_gain := 1.0
@export var note_fun_cooldown_seconds := 0.2
var _sleep_elapsed: Dictionary = {}
@export var potty_bladder_per_second := 12.5
var _open_games: Array[Node] = []
var room: Node
var hud: CanvasLayer
var _beds: Array[Node] = []
var _clock := 0.0
var _next_award: Dictionary = {}


static func install(target_room: Node) -> Node:
    if target_room.has_node("NeedsIntegration"):
        return target_room.get_node("NeedsIntegration")
    var integration = load("res://scripts/needs/needs_integration.gd").new()
    integration.name = "NeedsIntegration"
    target_room.add_child(integration)
    return integration


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    room = get_parent()
    hud = HUD.instantiate()
    room.add_child(hud)
    var needs := _needs_for(room.get_node_or_null("Player"))
    if needs != null:
        hud.bind_needs(needs)
    _install_debug_drain()
    _scan(room)
    get_tree().node_added.connect(_node_added)
    call_deferred("_reserve_hud_space")


func _exit_tree() -> void:
    if is_instance_valid(_debug_input):
        _debug_input.queue_free()
    if get_tree().node_added.is_connected(_node_added):
        get_tree().node_added.disconnect(_node_added)


func _install_debug_drain() -> void:
    if not OS.is_debug_build():
        return
    if not InputMap.has_action(DEBUG_DRAIN_ACTION):
        InputMap.add_action(DEBUG_DRAIN_ACTION)
        var shifted_eight := InputEventKey.new()
        shifted_eight.physical_keycode = KEY_8
        shifted_eight.shift_pressed = true
        InputMap.action_add_event(DEBUG_DRAIN_ACTION, shifted_eight)
        var asterisk := InputEventKey.new()
        asterisk.keycode = KEY_ASTERISK
        InputMap.action_add_event(DEBUG_DRAIN_ACTION, asterisk)
        var keypad := InputEventKey.new()
        keypad.keycode = KEY_KP_MULTIPLY
        InputMap.action_add_event(DEBUG_DRAIN_ACTION, keypad)
    _debug_input = NeedsDebugInput.new()
    _debug_input.name = "NeedsDebugInput"
    _debug_input.adapter = self
    # Receive releases even while paused, so a held key cannot become stuck.
    # Actual draining below is still forbidden while simulation is paused.
    _debug_input.process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().root.add_child(_debug_input)


func _debug_drain_input(event: InputEvent) -> void:
    if not event is InputEventKey:
        return
    var key_id: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
    if not event.pressed:
        _debug_keys_down.erase(key_id)
        return
    if not temporary_shortcuts_enabled or not OS.is_debug_build() or get_tree().paused:
        return
    if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
        return
    if not event.is_action_pressed(DEBUG_DRAIN_ACTION, true):
        return
    var needs := _needs_for(room.get_node_or_null("Player"))
    if needs == null or not needs.is_simulating():
        return
    var focused := get_viewport().gui_get_focus_owner()
    if focused is LineEdit or focused is TextEdit:
        return
    get_viewport().set_input_as_handled()
    if event.echo or _debug_keys_down.has(key_id):
        return
    _debug_keys_down[key_id] = true
    var effects := {}
    for need in Needs.NEEDS:
        effects[String(need)] = {"remove": DEBUG_DRAIN_AMOUNT}
    needs.apply_interaction_effects(DEBUG_DRAIN_ACTION, effects)


func _node_added(node: Node) -> void:
    call_deferred("_watch_added", node.get_instance_id())


func _watch_added(instance_id: int) -> void:
    var node := instance_from_id(instance_id)
    if is_instance_valid(node) and node is Node:
        _watch(node)


func _scan(node: Node) -> void:
    _watch(node)
    for child in node.get_children():
        _scan(child)


func _watch(node: Node) -> void:
    if not is_instance_valid(node) or not room.is_ancestor_of(node):
        return
    if node.has_signal("bed_animation_phase_changed") and node not in _beds:
        _beds.append(node)
        node.bed_animation_phase_changed.connect(_sleep_phase_changed)
    if node.has_signal("minigame_opened") and node.has_signal("minigame_closed"):
        var opened := _minigame_opened.bind(node)
        if not node.minigame_opened.is_connected(opened):
            node.minigame_opened.connect(opened)
            node.minigame_closed.connect(_minigame_closed.bind(node))
            node.tree_exiting.connect(_minigame_removed.bind(node))
        if node.has_method("is_minigame_open") and node.is_minigame_open():
            _minigame_opened(node.get("_actor"), node)
    var script = node.get_script()
    if script == null:
        return
    var path: String = script.resource_path
    if path.ends_with("/building_blocks_minigame.gd"):
        var cb := _blocks_played.bind(node)
        if not node.play_progress.is_connected(cb):
            node.play_progress.connect(cb)
    elif path.ends_with("/xylophone_minigame.gd"):
        var cb := _note_played.bind(node)
        if not node.note_played.is_connected(cb):
            node.note_played.connect(cb)
    elif path.ends_with("/chalkboard_minigame.gd"):
        if node.surface != null:
            var cb := _chalk_drawn.bind(node)
            if not node.surface.paint_applied.is_connected(cb):
                node.surface.paint_applied.connect(cb)


func _needs_for(actor: Node) -> Node:
    return actor.get_node_or_null("CharacterNeeds") if is_instance_valid(actor) else null


func _process(delta: float) -> void:
    var actor := room.get_node_or_null("Player")
    var actor_needs := _needs_for(actor)
    if actor_needs == null or not actor_needs.is_simulating():
        return
    _clock += delta
    _restore_potty(actor, actor_needs, delta)
    _restore_sleep(delta)


func _sleep_phase_changed(bed: Node, _phase: String) -> void:
    # No saved partial interval can leak into entry, exit or a later sleep session.
    _sleep_elapsed.erase(bed.get_instance_id())


func _restore_sleep(delta: float) -> void:
    for i in range(_beds.size() - 1, -1, -1):
        var bed := _beds[i]
        if not is_instance_valid(bed):
            _beds.remove_at(i)
            continue
        var id := bed.get_instance_id()
        var actor: Node = bed.get("_occupant")
        if (
            not bed.has_method("get_animation_phase")
            or bed.get_animation_phase() != "sleeping"
            or not is_instance_valid(actor)
            or not actor.has_method("is_resting")
            or not actor.is_resting()
        ):
            _sleep_elapsed.erase(id)
            continue
        var needs := _needs_for(actor)
        if needs == null or not needs.is_simulating():
            continue
        var interval := maxf(0.01, sleep_energy_interval_seconds)
        var elapsed := float(_sleep_elapsed.get(id, 0.0)) + delta
        var ticks := floori(elapsed / interval)
        _sleep_elapsed[id] = fmod(elapsed, interval)
        if ticks > 0:
            needs.apply_interaction_effects(
                &"bed_sleep", {"energy": {"add": maxf(0.0, sleep_energy_gain) * ticks}}
            )


func _restore_potty(actor: Node, needs: Node, delta: float) -> void:
    var sitting := actor.get_node_or_null("SittingState")
    if sitting == null or not sitting.active or sitting.transitioning or sitting.context != "potty":
        return
    var potty: Node = sitting.furniture
    if not is_instance_valid(potty) or potty.occupant != actor or potty.use_result == 0:
        return
    needs.apply_interaction_effects(
        &"potty_use", {"bladder": {"add": maxf(0.0, potty_bladder_per_second) * delta}}
    )


func _minigame_opened(actor: Node, game: Node) -> void:
    if actor != room.get_node_or_null("Player"):
        return
    if game not in _open_games:
        _open_games.append(game)
    _update_minigame_hud()


func _minigame_closed(_actor: Node, game: Node) -> void:
    _minigame_removed(game)


func _minigame_removed(game: Node) -> void:
    _open_games.erase(game)
    _update_minigame_hud()


func _update_minigame_hud() -> void:
    if not is_instance_valid(hud):
        return
    var above := 60
    for game in _open_games:
        if is_instance_valid(game) and game is CanvasLayer:
            above = maxi(above, game.layer + 1)
    hud.layer = above
    hud.set_minigame_mode(not _open_games.is_empty())


func _award_play(game: Node, source: StringName, amount: float, cooldown: float) -> void:
    if not is_instance_valid(game) or not game.is_minigame_open() or get_tree().paused:
        return
    var needs := _needs_for(game.get("_actor"))
    if needs == null or not needs.is_simulating():
        return
    var key := str(game.get_instance_id()) + "/" + String(source)
    if _clock < float(_next_award.get(key, -1.0)):
        return
    _next_award[key] = _clock + cooldown
    needs.apply_interaction_effects(source, {"fun": {"add": maxf(0.0, amount)}})


func _blocks_played(_fun_amount: float, _creativity: float, _motor: float, game: Node) -> void:
    _award_play(game, &"blocks_play", block_fun_gain, block_fun_cooldown_seconds)


func _note_played(_index: int, _note: String, game: Node) -> void:
    _award_play(game, &"xylophone_play", note_fun_gain, note_fun_cooldown_seconds)


func _chalk_drawn(_distance: float, game: Node) -> void:
    if game.surface == null or game.surface.erasing:
        return
    _award_play(game, &"chalkboard_play", chalk_fun_gain, chalk_fun_interval_seconds)


func _unhandled_input(event: InputEvent) -> void:
    if not temporary_shortcuts_enabled or get_tree().paused:
        return
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed:
        return
    var actor := room.get_node_or_null("Player")
    if actor == null:
        return
    if actor.is_external_interaction_locked() or actor.is_resting():
        return
    var sitting := actor.get_node_or_null("SittingState")
    if sitting != null and sitting.active:
        return
    var prompt := room.get_node_or_null("Interface/InteractionUI")
    if prompt != null and prompt.is_action_menu_open():
        return
    var focused := get_viewport().gui_get_focus_owner()
    if focused is LineEdit or focused is TextEdit:
        return
    var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
    var need: StringName
    match key:
        KEY_9, KEY_KP_9:
            need = &"hunger"
        KEY_0, KEY_KP_0:
            # Toy-box shortcut has priority independent of node event order.
            for box in get_tree().get_nodes_in_group(&"dubyuchi_toy_boxes"):
                if (
                    box.has_method("_nearest_enabled_box")
                    and box._nearest_enabled_box(actor) != null
                ):
                    return
            need = &"hygiene"
        KEY_QUOTELEFT:
            need = &"social"
        _:
            return
    var needs := _needs_for(actor)
    if needs != null:
        needs.apply_interaction_effects(&"temporary_test_key", {String(need): {"set": 100.0}})
        get_viewport().set_input_as_handled()


func _reserve_hud_space() -> void:
    # Layout only. Keep the existing object controls accessible above the HUD.
    var controls := room.get_node_or_null("Interface/FurnitureControls") as Control
    var furniture := (
        controls.get_node_or_null("FurniturePanel") as Control if controls != null else null
    )
    var debug_panel := room.get_node_or_null("Interface/DebugPanel") as Control
    if furniture != null:
        var available_top := 110.0
        if debug_panel != null and debug_panel.visible:
            available_top = debug_panel.get_global_rect().end.y + 8.0
        var scroll := ScrollContainer.new()
        scroll.name = "FurnitureScrollRegion"
        scroll.theme = furniture.theme
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
        controls.add_child(scroll)
        furniture.reparent(scroll)
        furniture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        furniture.position = Vector2.ZERO
        var update_layout := func():
            if hud.side_mode:
                return
            var top: float = available_top
            var bottom: float = hud.panel.get_global_rect().position.y - 8.0
            var width: float = furniture.get_combined_minimum_size().x + 16.0
            scroll.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
            scroll.offset_left = -width - 16.0
            scroll.offset_right = -16.0
            scroll.offset_top = top
            scroll.offset_bottom = maxf(top + 48.0, bottom)
        update_layout.call()
        hud.panel.item_rect_changed.connect(update_layout)
    var prompt := room.get_node_or_null("Interface/InteractionUI/PromptPanel") as Control
    if prompt != null:
        prompt.position.y = 574
        prompt.size.y = 46
    var status := room.get_node_or_null("Interface/InteractionUI/StatusLabel") as Control
    if status != null:
        status.position.y = 546
    var help := room.get_node_or_null("Interface/SittingHelp") as Label
    if help != null:
        help.position = Vector2(210, 117)
        help.add_theme_font_size_override("font_size", 14)
