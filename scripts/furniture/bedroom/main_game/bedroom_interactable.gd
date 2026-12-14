extends "res://scripts/interaction/interactable.gd"
## Universal interaction contract; no separate input manager.
var fixture: Node2D


func _ready():
    object_id = fixture.instance_id
    interaction_name = fixture.definition.label
    collision_layer = 4
    collision_mask = 0
    var shape = CollisionShape2D.new()
    var circle = CircleShape2D.new()
    circle.radius = 88
    shape.shape = circle
    position = fixture.markers.StandPoint.position
    add_child(shape)
    if fixture.furniture_id == "BED_01":
        var left = shape.duplicate()
        left.position.x = -2 * position.x
        add_child(left)
    super._ready()


func binding(actor: Node) -> Node:
    return actor.get_node_or_null("BedroomBinding")


func can_interact(actor: Node) -> bool:
    if not super.can_interact(actor):
        return false
    var b = binding(actor)
    if b == null or b.busy():
        return false
    if fixture.has_meta("occupant") and fixture.get_meta("occupant") != null:
        return false
    if fixture.definition.has("test_ages"):
        return b.age in fixture.definition.test_ages
    return b.age in ["child", "toddler"]


func get_interaction_anchor_global_position(actor: Node) -> Vector2:
    var right = global_position
    if fixture.furniture_id != "BED_01":
        return right
    var left = fixture.to_global(Vector2(-position.x, position.y))
    return (
        left
        if (
            actor.global_position.distance_squared_to(left)
            < actor.global_position.distance_squared_to(right)
        )
        else right
    )


func _build_interactions(_actor: Node) -> Array[Dictionary]:
    if fixture.furniture_id == "BED_01":
        return [
            make_interaction(&"sleep_left", "Sleep — left side"),
            make_interaction(&"sleep_right", "Sleep — right side")
        ]
    if fixture.furniture_id == "BED_KID_01":
        return [make_interaction(&"sleep", "Sleep")]
    if fixture.infant_crib:
        return [make_interaction(&"crib_toggle", "Infant — sleep / awake")]
    if fixture.has_meta("physical_animation"):
        var open = fixture.get_meta("physical_animation").target > 0
        var light = fixture.definition.get("bedroom_action", "") == "lamp"
        return [
            make_interaction(
                &"toggle",
                ("Switch off" if open else "Switch on") if light else ("Close" if open else "Open")
            )
        ]
    return [
        make_interaction(
            &"use",
            str(
                (
                    {
                        "desk_link": "Sit at desk",
                        "desk_sit": "Sit at desk",
                        "sit": "Sit",
                        "browse": "Browse",
                        "mirror": "Look in mirror"
                    }
                    . get(fixture.definition.get("bedroom_action", ""), "Use")
                )
            )
        )
    ]


func _execute_interaction(action_id: StringName, actor: Node) -> bool:
    if action_id == &"crib_toggle":
        fixture.infant_crib.set_state(
            (
                fixture.infant_crib.AWAKE
                if fixture.infant_crib.state == fixture.infant_crib.SLEEP
                else fixture.infant_crib.SLEEP
            )
        )
        return true
    return binding(actor).request(fixture, action_id)
