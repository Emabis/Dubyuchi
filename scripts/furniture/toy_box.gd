@tool
extends Interactable
class_name DubyuchiToyBox

## Existing furniture visuals, now driven by real in-memory toy storage.
signal visual_state_changed(state: StringName)
signal toy_count_changed(old_count: int, new_count: int)

const Storage = preload("res://scripts/storage/storage_container.gd")
const StorageUI = preload("res://scripts/storage/toy_box_storage_ui.gd")
var storage_data: RefCounted
var storage_inventory: Node
var storage_ui: CanvasLayer
var storage_connected := false

const CLOSED: StringName = &"closed"
const OPEN_WITH_TOYS: StringName = &"open_with_toys"
const OPEN_EMPTY: StringName = &"open_empty"
const TEST_GROUP: StringName = &"dubyuchi_toy_boxes"
const ASSET_ROOT := "res://assets/furniture/toy_box/"
const ACTION_OPEN: StringName = &"open_toy_box"
const ACTION_CLOSE: StringName = &"close_toy_box"
const OFFSETS := {
    "wooden_bear": [Vector2(-24, -32), Vector2(-24, -43), Vector2(-19, -33)],
    "blue_plastic": [Vector2(-24, -35), Vector2(-24, -42), Vector2(-19, -33)],
    "wicker_bow": [Vector2(-24, -35), Vector2(-24, -41), Vector2(-19, -34)],
    "little_pirate": [Vector2(-24, -36), Vector2(-24, -43), Vector2(-19, -35)],
}

@export_enum("wooden_bear", "blue_plastic", "wicker_bow", "little_pirate")
var variant: String = "wooden_bear":
    set(value):
        variant = value if OFFSETS.has(value) else "wooden_bear"
        if is_node_ready():
            _refresh_variant()

@export_group("Initial Appearance")
@export var initially_open: bool = false
@export_range(0, 100000, 1, "or_greater") var initial_toy_count: int = 3

@export_group("World Interaction")
## Only offer E when the player's feet are close to this box's base.
@export_range(1.0, 200.0, 1.0) var interaction_reach: float = 64.0

@export_group("Temporary 0 Key Test")
@export var test_key_enabled: bool = true
## World pixels measured from the player's feet to the box's floor footprint.
@export_range(1.0, 500.0, 1.0) var test_reach: float = 160.0
## Optional override. Blank finds Player or PlayerCharacter in the current scene.
@export_node_path("Node2D") var test_player_path: NodePath

@onready var _closed_sprite: Sprite2D = $ClosedSprite
@onready var _open_sprite: Sprite2D = $OpenBoxSprite
@onready var _contents_sprite: Sprite2D = $ToyContentsSprite

var _is_open: bool = false
var _toy_count: int = 0


func _ready() -> void:
    _is_open = initially_open
    _toy_count = maxi(initial_toy_count, 0)
    _refresh_variant()
    _refresh_visibility()
    if not Engine.is_editor_hint():
        # Stable room-local ID, independent of runtime root names during staged Load.
        if object_id.is_empty():
            var scene_owner := owner
            while scene_owner != null and scene_owner.owner != null:
                scene_owner = scene_owner.owner
            if scene_owner != null:
                object_id = (
                    scene_owner.scene_file_path + "::" + String(scene_owner.get_path_to(self))
                )
        super._ready()
        add_to_group(TEST_GROUP)
        storage_data = Storage.new(object_id)
        storage_data.contents_changed.connect(_storage_changed)
        call_deferred("_connect_storage")


func _process(_delta: float) -> void:
    if not Engine.is_editor_hint() and not storage_connected:
        _connect_storage()


func _connect_storage() -> void:
    if storage_connected or Engine.is_editor_hint() or not is_inside_tree():
        return
    # Resolve the owning room, including a validated room staged during Load.
    # Never connect a staged box to the old live scene's inventory.
    var room := get_parent()
    while room != null and not room.has_node("ToyInventory"):
        room = room.get_parent()
    if room == null:
        return
    var service := room.get_node_or_null("ToyInventory")
    if service == null or not service.is_node_ready():
        return
    storage_inventory = service
    storage_connected = true
    # Only retire fake test cycling after the real inventory connection exists.
    test_key_enabled = false
    set_toy_count(storage_data.count())
    set_process(false)


func _storage_changed() -> void:
    set_toy_count(storage_data.count())


func can_interact(actor: Node) -> bool:
    if not super.can_interact(actor) or not is_visible_in_tree():
        return false
    var player := actor as Node2D
    if player == null or _actor_is_busy(player):
        return false
    return _distance_from_feet(player) <= interaction_reach


func get_interaction_anchor_global_position(actor: Node) -> Vector2:
    # The existing detector measures from the player's body origin, not feet.
    # Use the box body here so the dresser behind it cannot win on height alone.
    var player := actor as Node2D
    var anchor_x: float = 0.0
    if player != null:
        anchor_x = clampf(to_local(player.global_position).x, -22.0, 22.0)
    return to_global(Vector2(anchor_x, -20.0))


func supports_slots(actor: Node) -> bool:
    return storage_connected and can_interact(actor)


func open_slots(actor: Node) -> bool:
    return supports_slots(actor) and perform_interaction(ACTION_OPEN, actor)


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    if storage_connected:
        return [make_interaction(ACTION_OPEN, "Open Toy Box", "Open Toy Box")]
    if _is_open:
        return [make_interaction(ACTION_CLOSE, "Close Toy Box", "Close Toy Box")]
    return [make_interaction(ACTION_OPEN, "Open Toy Box", "Open Toy Box")]


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    if storage_connected:
        if action_id != ACTION_OPEN or not can_interact(actor):
            return false
        if not is_instance_valid(storage_ui):
            storage_ui = StorageUI.new()
            storage_ui.name = "ToyBoxStorageUI"
            add_child(storage_ui)
        return storage_ui.open_for(actor, self, storage_inventory, storage_data)
    if not can_interact(actor):
        return false
    match action_id:
        ACTION_OPEN:
            if _is_open:
                return false
            set_open(true)
            return true
        ACTION_CLOSE:
            if not _is_open:
                return false
            set_open(false)
            return true
    return false


func _refresh_variant() -> void:
    var positions: Array = OFFSETS[variant]
    _closed_sprite.texture = load(ASSET_ROOT + variant + "_closed.png") as Texture2D
    _open_sprite.texture = load(ASSET_ROOT + variant + "_open.png") as Texture2D
    _contents_sprite.texture = load(ASSET_ROOT + variant + "_contents.png") as Texture2D
    _closed_sprite.position = positions[0]
    _open_sprite.position = positions[1]
    _contents_sprite.position = positions[2]


func get_visual_state() -> StringName:
    if not _is_open:
        return CLOSED
    return OPEN_WITH_TOYS if _toy_count > 0 else OPEN_EMPTY


func is_open() -> bool:
    return _is_open


func get_toy_count() -> int:
    return _toy_count


func set_open(value: bool) -> void:
    if not value and is_instance_valid(storage_ui) and storage_ui.phase != "closed":
        storage_ui.close()
        return
    var previous := get_visual_state()
    _is_open = value
    _refresh_visibility()
    _emit_visual_change(previous)


func set_toy_count(value: int) -> void:
    if storage_connected:
        value = storage_data.count()
    var previous := get_visual_state()
    var old_count := _toy_count
    _toy_count = maxi(value, 0)
    _refresh_visibility()
    if old_count != _toy_count:
        toy_count_changed.emit(old_count, _toy_count)
    _emit_visual_change(previous)


func _refresh_visibility() -> void:
    if not is_node_ready():
        return
    _closed_sprite.visible = not _is_open
    _open_sprite.visible = _is_open
    _contents_sprite.visible = _is_open and _toy_count > 0


func _emit_visual_change(previous: StringName) -> void:
    var current := get_visual_state()
    if previous != current:
        visual_state_changed.emit(current)
        notify_interactions_changed()


## Intentionally sets a fake count for testing. Disable the test before hooking
## up inventory; real inventory should call set_toy_count() and set_open().
func cycle_test_state() -> void:
    if storage_connected:
        return
    match get_visual_state():
        CLOSED:
            set_toy_count(3)
            set_open(true)
        OPEN_WITH_TOYS:
            set_toy_count(0)
        OPEN_EMPTY:
            set_open(false)


func _unhandled_key_input(event: InputEvent) -> void:
    if Engine.is_editor_hint() or not test_key_enabled:
        return
    var key := event as InputEventKey
    if key == null or not key.pressed or key.echo:
        return
    if key.alt_pressed or key.ctrl_pressed or key.meta_pressed or key.shift_pressed:
        return
    if key.keycode != KEY_0 and key.keycode != KEY_KP_0:
        if key.physical_keycode != KEY_0 and key.physical_keycode != KEY_KP_0:
            return
    var actor := _resolve_test_player()
    if actor == null:
        return
    if _actor_is_busy(actor):
        return
    if _nearest_enabled_box(actor) != self:
        return
    cycle_test_state()
    get_viewport().set_input_as_handled()


func _actor_is_busy(actor: Node2D) -> bool:
    if actor.has_method("is_external_interaction_locked"):
        if bool(actor.call("is_external_interaction_locked")):
            return true
    if actor.has_method("is_resting") and bool(actor.call("is_resting")):
        return true
    var sitting := actor.get_node_or_null("SittingState")
    return sitting != null and bool(sitting.get("active"))


func _resolve_test_player() -> Node2D:
    if not test_player_path.is_empty():
        return get_node_or_null(test_player_path) as Node2D
    var room := get_tree().current_scene
    if room == null:
        return null
    var actor := room.get_node_or_null("Player") as Node2D
    if actor == null:
        actor = room.get_node_or_null("PlayerCharacter") as Node2D
    return actor


func _distance_from_feet(actor: Node2D) -> float:
    var feet := actor.global_position
    var actor_shape := actor.get_node_or_null("CollisionShape2D") as Node2D
    if actor_shape != null:
        feet = actor_shape.global_position
    var local_feet := to_local(feet)
    var nearest := Vector2(clampf(local_feet.x, -22.0, 22.0), clampf(local_feet.y, -7.0, 0.0))
    return feet.distance_to(to_global(nearest))


func _nearest_enabled_box(actor: Node2D) -> DubyuchiToyBox:
    var nearest: DubyuchiToyBox = null
    var best_distance: float = INF
    for node in get_tree().get_nodes_in_group(TEST_GROUP):
        var box := node as DubyuchiToyBox
        if box == null or not box.test_key_enabled or not box.is_visible_in_tree():
            continue
        if box._resolve_test_player() != actor:
            continue
        var distance := box._distance_from_feet(actor)
        if distance <= box.test_reach and distance < best_distance:
            nearest = box
            best_distance = distance
    return nearest
