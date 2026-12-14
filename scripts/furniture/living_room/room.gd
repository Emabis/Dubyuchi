extends "res://scripts/test_rooms/child_gameplay/room.gd"
const COUCH_CONTROLLER = preload("res://scripts/furniture/living_room/utility_controller.gd")
var context_prompt: String = ""
const LIVING_SIZE = Vector2(4000, 3000)


func _build_room():
    furniture_layout = preload("res://scripts/furniture/living_room/layout.gd").new()
    furniture_layout.name = "LivingRoomLayout"
    add_child(furniture_layout)
    for r in [
        Rect2(-24, -24, 4048, 24),
        Rect2(-24, 3000, 4048, 24),
        Rect2(-24, 0, 24, 3000),
        Rect2(4000, 0, 24, 3000)
    ]:
        _wall(r)


func _ready():
    super._ready()
    interaction.queue_free()
    interaction = COUCH_CONTROLLER.new()
    add_child(interaction)
    interaction.setup(actor, "child", motor)
    actor.position = Vector2(1004, 1640)
    camera.limit_right = 4000
    camera.limit_bottom = 3000
    var title = get_node("DevelopmentHUD").get_child(0).get_child(0)
    title.text = "LIVING ROOM · LAMP / STORAGE / RUG / DECOR REVIEW"
    demo_label.text = "E: use / finish watching · F4: Child / Toddler · F3: anchors"


func _draw():
    draw_rect(Rect2(Vector2.ZERO, LIVING_SIZE), Color("c6bea6"))
    for y in range(0, 3001, 100):
        draw_line(Vector2(0, y), Vector2(4000, y), Color("b6ad95"), 1)
    draw_rect(Rect2(Vector2.ZERO, LIVING_SIZE), Color("526f68"), false, 8)


func switch_age(age: String):
    if interaction.busy or (toddler_interaction and toddler_interaction.busy):
        return
    super.switch_age(age)
    if toddler_interaction and toddler_interaction.get_script() != COUCH_CONTROLLER:
        toddler_interaction.queue_free()
        toddler_interaction = COUCH_CONTROLLER.new()
        add_child(toddler_interaction)
        toddler_interaction.setup(toddler, "toddler")


func _unhandled_input(event: InputEvent):
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_E:
            var c = interaction if active_age == "child" else toddler_interaction
            if c.busy:
                c.requested_finish = true
            else:
                var nearest = nearest_interactive(c)
                if nearest:
                    c.request(nearest)
            get_viewport().set_input_as_handled()
        elif event.keycode == KEY_F4:
            switch_age("toddler" if active_age == "child" else "child")
            get_viewport().set_input_as_handled()
        elif event.keycode == KEY_F3:
            furniture_layout.toggle_debug()
            get_viewport().set_input_as_handled()
        elif event.keycode == KEY_ESCAPE:
            _return_to_menu()
            get_viewport().set_input_as_handled()


func _process(dt: float):
    super._process(dt)
    var c = interaction if active_age == "child" else toddler_interaction
    if c:
        debug_label.text = (
            active_age.to_upper() + " · " + c.phase + "\nFixed furniture scale · Separate age poses"
        )
        shadow.visible = (
            not c.busy
            or c.phase in ["APPROACH", "EXIT"]
            or (
                c.fixture != null
                and c.fixture.definition.kind in ["tv", "bookshelf", "lamp", "cabinet"]
            )
        )
        context_prompt = ""
        if c.busy:
            context_prompt = str(
                (
                    {
                        "bookshelf": "E — Finish browsing",
                        "lamp": "E — Turn off / finish",
                        "cabinet": "E — Close cabinet / finish"
                    }
                    . get(c.fixture.definition.kind, "E — Finish")
                )
            )
        else:
            var nearest = nearest_interactive(c)
            if nearest:
                context_prompt = str(
                    (
                        {
                            "bookshelf": "E — Browse bookshelf",
                            "lamp": "E — Turn lamp on",
                            "cabinet": "E — Open cabinet"
                        }
                        . get(nearest.definition.kind, "E — Use")
                    )
                )
        demo_label.text = (
            context_prompt
            if not context_prompt.is_empty()
            else "E: use / finish · F4: Child / Toddler · F3: anchors"
        )


func nearest_interactive(c: Node) -> Node2D:
    var nearest: Node2D = null
    var distance := 260.0
    for item in furniture_layout.fixtures:
        if not item.definition.get("interactive", false):
            continue
        var d = c.adapter.foot_position().distance_to(
            item.anchor_position("StandPoint", active_age)
        )
        if d < distance:
            nearest = item
            distance = d
    return nearest
