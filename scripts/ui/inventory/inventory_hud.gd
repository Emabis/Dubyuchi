extends CanvasLayer
## UI foundation only: empty slots and a future expansion hook, no item data.
signal expansion_requested

const SLOT_TEXTURE = preload("res://assets/ui/dubyuchi_inventory/slot_empty.png")
@export_range(1, 6) var slot_count := 6
@onready var panel: NinePatchRect = $Root/InventoryBar
@onready var slots: HBoxContainer = $Root/InventoryBar/Inset/Content/ItemSlots
@onready var more_button: Button = $Root/InventoryBar/Inset/Content/MoreButton
var _room: Node
var _open_minigames: Dictionary = {}


func _enter_tree() -> void:
    if is_node_ready():
        call_deferred("_resume_observation")


func _ready() -> void:
    _room = get_parent()
    for index in range(slot_count):
        var slot := TextureRect.new()
        slot.name = "EmptySlot%02d" % (index + 1)
        slot.texture = SLOT_TEXTURE
        slot.custom_minimum_size = Vector2(34, 34)
        slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slots.add_child(slot)
    more_button.pressed.connect(func(): expansion_requested.emit())
    _watch_tree(_room)
    _resume_observation()
    panel.item_rect_changed.connect(_clear_interaction_prompt)
    call_deferred("_clear_interaction_prompt")


func _clear_interaction_prompt() -> void:
    # Leave the existing prompt intact; reserve eight pixels above the new bar.
    var prompt := _room.get_node_or_null("Interface/InteractionUI/PromptPanel") as Control
    if prompt == null:
        return
    var bar_rect := panel.get_global_rect()
    var prompt_rect := prompt.get_global_rect()
    if prompt_rect.position.x < bar_rect.end.x and prompt_rect.end.x > bar_rect.position.x:
        prompt.global_position.y = minf(
            prompt.global_position.y, bar_rect.position.y - 8.0 - prompt.size.y
        )


func _resume_observation() -> void:
    if not is_inside_tree():
        return
    if not get_tree().node_added.is_connected(_node_added):
        get_tree().node_added.connect(_node_added)


func _exit_tree() -> void:
    if get_tree().node_added.is_connected(_node_added):
        get_tree().node_added.disconnect(_node_added)


func _node_added(node: Node) -> void:
    call_deferred("_watch_added", node.get_instance_id())


func _watch_added(id: int) -> void:
    var node := instance_from_id(id)
    if is_instance_valid(node) and node is Node:
        _watch(node)


func _watch_tree(node: Node) -> void:
    _watch(node)
    for child in node.get_children():
        _watch_tree(child)


func _watch(node: Node) -> void:
    if not _room.is_ancestor_of(node):
        return
    if not node.has_signal("minigame_opened") or not node.has_signal("minigame_closed"):
        return
    var id := node.get_instance_id()
    var opened := _minigame_opened.bind(id)
    if node.minigame_opened.is_connected(opened):
        return
    node.minigame_opened.connect(opened)
    node.minigame_closed.connect(_minigame_closed.bind(id))
    node.tree_exiting.connect(_minigame_removed.bind(id))
    if node.has_method("is_minigame_open") and node.is_minigame_open():
        _minigame_opened(null, id)


func _minigame_opened(_actor: Node, id: int) -> void:
    _open_minigames[id] = true
    hide()


func _minigame_closed(_actor: Node, id: int) -> void:
    _minigame_removed(id)


func _minigame_removed(id: int) -> void:
    _open_minigames.erase(id)
    visible = _open_minigames.is_empty()
