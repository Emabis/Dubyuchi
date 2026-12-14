extends "res://scripts/test_rooms/child_gameplay/room.gd"
const BATH_USE = preload("res://scripts/furniture/bathroom/controller.gd")
var child_bathroom: Node
var toddler_bathroom: Node
var potty: Node2D


func _build_room():
    furniture_layout = preload("res://scripts/furniture/bathroom/layout.gd").new()
    furniture_layout.name = "BathroomLayout"
    add_child(furniture_layout)
    for rect in [
        Rect2(0, 0, 4500, 24),
        Rect2(0, 3400, 4500, 24),
        Rect2(0, 0, 24, 3400),
        Rect2(4500, 0, 24, 3400)
    ]:
        _wall(rect)
    potty = load("res://scenes/interactables/potty.tscn").instantiate()
    potty.name = "ExistingApprovedPotty"
    add_child(potty)
    potty.position = Vector2(700, 2100)
    queue_redraw()


func _ready():
    super._ready()
    child_bathroom = BATH_USE.new()
    add_child(child_bathroom)
    child_bathroom.setup(actor, "child", motor)
    demo_label.text = "BATHROOM · E use / finish · F4 Child / Toddler · F3 anchors · Approved potty retained"


func switch_age(age: String):
    if (child_bathroom and child_bathroom.busy) or (toddler_bathroom and toddler_bathroom.busy):
        return
    if toddler and toddler.get_node("SittingState").active:
        return
    super.switch_age(age)
    if toddler and not toddler_bathroom:
        toddler_bathroom = BATH_USE.new()
        add_child(toddler_bathroom)
        toddler_bathroom.setup(toddler, "toddler")


func _unhandled_input(event: InputEvent):
    if event is InputEventKey and event.pressed and not event.echo:
        var c = child_bathroom if active_age == "child" else toddler_bathroom
        if event.keycode == KEY_E:
            if active_age == "toddler" and toddler.get_node("SittingState").active:
                return
            if c and c.busy:
                c.requested_finish = true
            elif (
                active_age == "toddler"
                and (
                    toddler.global_position.distance_to(
                        potty.get_node("StandingAnchor").global_position
                    )
                    < 116
                )
            ):
                potty.perform_interaction(&"sit", toddler)
            elif c:
                var nearest: Node2D
                var distance = 250.0
                var mode = ""
                for f in furniture_layout.fixtures:
                    if not (
                        preload("res://scripts/furniture/bathroom/profile.gd")
                        . get_profile(f, active_age)
                        . available
                    ):
                        continue
                    var d = c.adapter.foot_position().distance_to(f.anchor_position("StandPoint"))
                    if d < distance:
                        distance = d
                        nearest = f
                        mode = ""
                    if f.markers.has("CabinetPoint"):
                        var cabinet_distance = c.adapter.foot_position().distance_to(
                            f.anchor_position("CabinetPoint")
                        )
                        if cabinet_distance < distance:
                            distance = cabinet_distance
                            nearest = f
                            mode = "storage"
                if nearest:
                    c.request(nearest, mode)
            get_viewport().set_input_as_handled()
            return
        if event.keycode == KEY_F4:
            switch_age("toddler" if active_age == "child" else "child")
            get_viewport().set_input_as_handled()
            return
        if event.keycode == KEY_F3:
            furniture_layout.toggle_debug()
            get_viewport().set_input_as_handled()
            return
        if event.keycode == KEY_ESCAPE:
            _return_to_menu()
            return


func _process(dt: float):
    super._process(dt)
    if potty:
        potty.z_index = 200
