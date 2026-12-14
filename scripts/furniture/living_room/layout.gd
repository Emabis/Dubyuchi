extends "res://scripts/furniture/furniture_test_layout.gd"
var zones: Array = []


func _ready():
    var data: Dictionary = JSON.parse_string(
        FileAccess.get_file_as_string("res://resources/furniture/living_room/couch_review.json")
    )
    definitions = data.objects
    zones = data.zones
    for spec in definitions:
        var f = (
            preload("res://scripts/furniture/living_room/tv_fixture.gd").new()
            if spec.kind == "tv"
            else (
                preload("res://scripts/furniture/living_room/utility_fixture.gd").new()
                if spec.kind in ["lamp", "cabinet", "rug", "decor"]
                else FIXTURE.new()
            )
        )
        add_child(f)
        f.setup(spec, data.world_pixel_scale)
        fixtures.append(f)
        f.set_meta("interactive", bool(spec.get("interactive", false)))
    for zone in zones:
        var r = zone.rect
        var label = Label.new()
        label.text = (
            zone.name
            + "\n"
            + (
                str(
                    (
                        {
                            "COUCH / SOFA": "APPROVED COUCH",
                            "ARMCHAIR": "APPROVED ARMCHAIR",
                            "COFFEE TABLE": "APPROVED COFFEE TABLE",
                            "TV / TV STAND": "APPROVED TV GROUP",
                            "BOOKSHELF": "APPROVED BOOKSHELF",
                            "SIDE TABLE": "APPROVED SIDE TABLE",
                            "LAMP": "ON / OFF REVIEW",
                            "CABINET / STORAGE": "OPEN / CLOSE REVIEW",
                            "RUG": "WALKABLE · REVIEW",
                            "OPTIONAL DECOR": "WALL PICTURES / PLANT"
                        }
                        . get(zone.name, "")
                    )
                )
                if zone.active
                else "Reserved · later approval"
            )
        )
        label.position = Vector2(r[0] + 16, r[1] + 14)
        label.add_theme_font_size_override("font_size", 38 if zone.name == "SIDE TABLE" else 42)
        if zone.name == "LAMP":
            label.position.y = 300
        if zone.name == "BOOKSHELF":
            label.position.y = 210
        if zone.name == "COFFEE TABLE":
            label.position.y = 2160
        if zone.name == "TV / TV STAND":
            label.position.y = 410
        label.add_theme_color_override(
            "font_color", Color("49382c") if zone.active else Color("807763")
        )
        label.z_index = 2
        add_child(label)
        labels.append(label)
    var plant_label = Label.new()
    plant_label.text = "PLANT\nDECOR"
    plant_label.position = Vector2(2620, 80)
    plant_label.add_theme_font_size_override("font_size", 42)
    plant_label.add_theme_color_override("font_color", Color("49382c"))
    plant_label.z_index = 2
    add_child(plant_label)
    labels.append(plant_label)
    queue_redraw()


func _draw():
    for zone in zones:
        var r = zone.rect
        var rect = Rect2(r[0], r[1], r[2], r[3])
        draw_rect(rect, Color("d8d0b9") if zone.active else Color("c9c0a9"))
        draw_rect(rect, Color("8b9c8e") if zone.active else Color("b1a78d"), false, 3)


func sort_with_actor(actor: Node2D) -> void:
    # Use ground contact for both existing ages, including Toddler's local offset.
    # Keep whole modular actors in independent z bands.
    var ground = actor.global_position.y
    if actor.has_node("CollisionShape2D"):
        ground = actor.get_node("CollisionShape2D").global_position.y
    var drawables: Array = []
    for f in fixtures:
        if (
            not f.definition.get("ground_layer", false)
            and not f.definition.get("wall_layer", false)
        ):
            drawables.append(f)
    drawables.append(actor)
    drawables.sort_custom(
        func(a: Node2D, b: Node2D) -> bool:
            return (
                (ground if a == actor else a.global_position.y)
                < (ground if b == actor else b.global_position.y)
            )
    )
    for i in drawables.size():
        drawables[i].z_index = 32 + i * 64
