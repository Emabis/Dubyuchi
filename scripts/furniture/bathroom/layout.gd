extends "res://scripts/furniture/furniture_test_layout.gd"


func _ready():
    var data: Dictionary = JSON.parse_string(
        FileAccess.get_file_as_string("res://resources/furniture/bathroom/catalog.json")
    )
    definitions = data.objects
    for spec in definitions:
        var f = FIXTURE.new()
        add_child(f)
        f.setup(spec, 4)
        fixtures.append(f)
        if spec.kind == "mat" or spec.get("wall", false):
            f.collision.disabled = true
        if spec.has("drawer") or spec.has("door_regions") or spec.has("supplied_open"):
            var anim = (
                preload("res://scripts/furniture/bathroom/supplied_storage_state.gd").new()
                if spec.has("supplied_open")
                else preload("res://scripts/furniture/bedroom/fixture_animation.gd").new()
            )
            f.add_child(anim)
            anim.setup(f)
            f.set_meta("physical_animation", anim)
        if spec.kind in ["sink", "bath", "shower"]:
            var effects = preload("res://scripts/furniture/bathroom/water_layers.gd").new()
            f.add_child(effects)
            effects.setup(f)
            f.set_meta("water", effects)
    for entry in data.labels:
        var l = Label.new()
        l.text = entry[0]
        l.position = Vector2(entry[1][0], entry[1][1])
        l.z_index = 3000
        l.add_theme_font_size_override("font_size", 28)
        l.add_theme_color_override("font_color", Color("394c4a"))
        add_child(l)
        labels.append(l)
    queue_redraw()


func sort_with_actor(actor: Node2D):
    super.sort_with_actor(actor)
    for f in fixtures:
        if f.definition.kind == "mat":
            f.z_index = 1
    var sink = get_node("SINK_01")
    get_node("STEP_STOOL_01").z_index = sink.z_index + 8


func _draw():
    for row in 3:
        for col in 4:
            var pos = Vector2(260 + col * 1000, [320, 1380, 2410][row])
            var size = Vector2(890, [1020, 990, 770][row])
            draw_rect(Rect2(pos, size), Color("d8dfd7"))
            draw_rect(Rect2(pos, size), Color("8ba7a0"), false, 3)
            draw_line(pos + Vector2(20, 70), pos + Vector2(870, 70), Color("adbfba"), 2)
