extends Interactable
## The same node and sprite represent one physical item throughout its lifecycle.
enum State { WORLD, INVENTORY, IN_USE, DROP_PREVIEW, STORED }
var storage_container: RefCounted
var state := State.WORLD
var item_id := ""
var item_category := &"Toy"
var pickup_allowed := true
var definition: Dictionary
var controller: Node
var sprite: Sprite2D
var footprint := Vector2(24, 10)
var solid: StaticBody2D
var area_shape: CollisionShape2D
var body_shape: CollisionShape2D


func _ready() -> void:
    super._ready()
    object_id = item_id
    interaction_name = definition.name
    collision_mask = 0
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    footprint = definition.footprint
    sprite = Sprite2D.new()
    sprite.name = "ToySprite"
    sprite.texture = load(definition.texture)
    sprite.scale = Vector2.ONE * preload("res://scripts/toys/pickup/toy_settings.gd").WORLD_SCALE
    sprite.position.y = -sprite.texture.get_height() + 4
    add_child(sprite)
    area_shape = CollisionShape2D.new()
    area_shape.name = "PickupFootprint"
    area_shape.shape = _make_shape()
    add_child(area_shape)
    solid = StaticBody2D.new()
    solid.name = "SmallWorldCollision"
    solid.collision_mask = 0
    add_child(solid)
    body_shape = CollisionShape2D.new()
    body_shape.shape = _make_shape()
    solid.add_child(body_shape)
    set_state(State.WORLD)


func _make_shape() -> Shape2D:
    if definition.id == "ball":
        var circle := CircleShape2D.new()
        circle.radius = footprint.x / 2
        return circle
    var rectangle := RectangleShape2D.new()
    rectangle.size = footprint
    return rectangle


func set_state(next: State) -> void:
    state = next
    var on_floor := state == State.WORLD
    interaction_enabled = on_floor
    collision_layer = 4 if on_floor else 0
    solid.collision_layer = 1 if on_floor else 0
    area_shape.set_deferred("disabled", not on_floor)
    body_shape.set_deferred("disabled", not on_floor)
    sprite.visible = state not in [State.INVENTORY, State.STORED]
    sprite.modulate = Color.WHITE
    sprite.rotation = 0
    z_index = 20 if state == State.IN_USE else 2
    notify_interactions_changed()


func can_interact(actor: Node) -> bool:
    return (
        super.can_interact(actor)
        and pickup_allowed
        and state == State.WORLD
        and is_instance_valid(controller)
        and controller.can_pick_up(self, actor)
    )


func get_interaction_anchor_global_position(actor: Node) -> Vector2:
    # The existing detector is at the player's origin, above its floor collider.
    # Advertise a reachable standing point just below the toy in that same space.
    var floor_offset: Vector2 = actor.body_collision.global_position - actor.global_position
    return global_position + Vector2(0, 36) - floor_offset


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    return [make_interaction(&"pickup_toy", "Pick Up " + interaction_name)]


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    return action_id == &"pickup_toy" and controller.pick_up(self, actor)
