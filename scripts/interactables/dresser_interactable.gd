extends Interactable
class_name DresserInteractable

signal drawer_state_changed(dresser: DresserInteractable, old_state: String, new_state: String)

const WARDROBE = preload("res://scenes/ui/wardrobe/wardrobe_ui.tscn")
var wardrobe: CanvasLayer

const STATE_CLOSED := "closed"
const STATE_OPEN := "open"
const ASSET_ROOT := "res://assets/furniture/toddler_dressers"
const VALID_VARIANTS: Array[String] = ["classic_wood", "white", "cubby_bins", "cute_bear"]

@export_enum("classic_wood", "white", "cubby_bins", "cute_bear")
var dresser_variant: String = "classic_wood"
@export_enum("closed", "open") var initial_drawer_state: String = STATE_CLOSED
@export_enum("toddler", "standard") var size_class: String = "toddler"
@export var display_scale: Vector2 = Vector2.ONE
@export_group("Interaction Detection")
@export var interaction_area_size: Vector2 = Vector2(156.0, 56.0)
@export var interaction_area_position: Vector2 = Vector2(-10.0, 60.0)
@export_group("Physical Floor Footprint")
@export var physical_footprint_size: Vector2 = Vector2(126.0, 16.0)
@export var physical_footprint_position: Vector2 = Vector2(-10.0, 80.0)
@export_group("Interaction Anchor")
@export var interaction_position: Vector2 = Vector2(0.0, 92.0)

@onready var dresser_sprite: Sprite2D = $DresserSprite
@onready var interaction_shape: CollisionShape2D = $InteractionCollision
@onready var solid_shape: CollisionShape2D = $SolidBody/CollisionShape2D
@onready var interaction_marker: Marker2D = $InteractionPosition

var drawer_state: String = STATE_CLOSED


func _ready() -> void:
    super._ready()
    _apply_configuration()
    set_dresser_variant(dresser_variant, false)
    set_drawer_state(initial_drawer_state, false)


func get_interaction_anchor_global_position(_actor: Node) -> Vector2:
    # The furniture marker describes floor contact, while the player's origin
    # is above its feet. Keep the existing collider just in front of the drawer.
    var feet := _actor.get_node_or_null("CollisionShape2D") as CollisionShape2D
    if feet == null or not feet.shape is RectangleShape2D:
        return interaction_marker.global_position
    var floor_point := interaction_marker.global_position
    var footprint := solid_shape.shape as RectangleShape2D
    if footprint != null:
        var front_edge := (
            solid_shape.global_position.y
            + footprint.size.y * absf(solid_shape.global_scale.y) / 2.0
        )
        var foot_half_height: float = feet.shape.size.y * absf(feet.global_scale.y) / 2.0
        floor_point.y = maxf(floor_point.y, front_edge + foot_half_height + 2.0)
    return floor_point - (feet.global_position - (_actor as Node2D).global_position)


func get_drawer_state() -> String:
    return drawer_state


func set_dresser_variant(new_variant: String, announce: bool = true) -> void:
    dresser_variant = (new_variant if VALID_VARIANTS.has(new_variant) else "classic_wood")
    persistent_state["dresser_variant"] = dresser_variant
    _refresh_texture()
    if announce:
        notify_interactions_changed()


func set_drawer_state(new_state: String, announce: bool = true) -> void:
    var normalized := new_state.to_lower()
    if normalized != STATE_CLOSED and normalized != STATE_OPEN:
        normalized = STATE_CLOSED
    var old_state := drawer_state
    drawer_state = normalized
    persistent_state["drawer_state"] = drawer_state
    persistent_state["size_class"] = size_class
    _refresh_texture()
    if old_state != drawer_state:
        if debug_enabled:
            print("[Dresser] ", object_id, ": ", old_state, " -> ", drawer_state)
        if announce:
            drawer_state_changed.emit(self, old_state, drawer_state)
        notify_interactions_changed()


func get_persistent_state() -> Dictionary:
    var state := super.get_persistent_state()
    state["dresser_variant"] = dresser_variant
    state["drawer_state"] = drawer_state
    state["size_class"] = size_class
    return state


func apply_persistent_state(state: Dictionary) -> void:
    super.apply_persistent_state(state)
    set_dresser_variant(String(state.get("dresser_variant", dresser_variant)), false)
    set_drawer_state(String(state.get("drawer_state", STATE_CLOSED)))


func can_interact(actor: Node) -> bool:
    return (
        super.can_interact(actor)
        and (wardrobe == null or wardrobe.phase == "closed")
        and not (
            actor.has_method("is_external_interaction_locked")
            and actor.is_external_interaction_locked()
        )
    )


func supports_slots(actor: Node) -> bool:
    return actor.has_method("get_equipped_clothing_items") and can_interact(actor)


func open_slots(actor: Node) -> bool:
    if not supports_slots(actor) or not perform_interaction(&"wardrobe", actor):
        return false
    wardrobe.open_outfit_slots()
    return true


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    if _actor.has_method("get_equipped_clothing_items"):
        return [make_interaction(&"wardrobe", "Wardrobe", "Open Wardrobe")]
    if drawer_state == STATE_CLOSED:
        return [make_interaction(&"open", "Open", "Open Dresser")]
    return [make_interaction(&"close", "Close", "Close Dresser")]


func _execute_interaction(action_id: StringName, _actor: Node) -> bool:
    if action_id == &"wardrobe":
        if wardrobe == null:
            wardrobe = WARDROBE.instantiate()
            add_child(wardrobe)
        return wardrobe.open_for(_actor, self)
    match action_id:
        &"open":
            if drawer_state != STATE_CLOSED:
                return false
            set_drawer_state(STATE_OPEN)
            return true
        &"close":
            if drawer_state != STATE_OPEN:
                return false
            set_drawer_state(STATE_CLOSED)
            return true
        _:
            return false


func _apply_configuration() -> void:
    dresser_sprite.scale = display_scale
    dresser_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    interaction_marker.position = interaction_position
    interaction_shape.position = interaction_area_position
    solid_shape.position = physical_footprint_position
    var area_rectangle := interaction_shape.shape as RectangleShape2D
    if area_rectangle != null:
        area_rectangle.size = interaction_area_size
    var solid_rectangle := solid_shape.shape as RectangleShape2D
    if solid_rectangle != null:
        solid_rectangle.size = physical_footprint_size


func _refresh_texture() -> void:
    if dresser_sprite == null:
        return
    var texture_path := "%s/dresser_%s_%s.png" % [ASSET_ROOT, dresser_variant, drawer_state]
    dresser_sprite.texture = load(texture_path) as Texture2D
