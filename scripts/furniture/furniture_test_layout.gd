extends Node2D
## Phase 4, stage 1: supplied furniture in the existing gameplay room.
const FIXTURE = preload("res://scripts/furniture/furniture_fixture.gd")
const SIZE := Vector2(5680, 4900)
const CELL := Vector2(1320, 1100)
var fixtures: Array[Node2D] = []
var definitions: Array = []
var labels: Array[Label] = []
var debug_visible := false


var include_fixtures := true

func _ready() -> void:
    if not include_fixtures:
        return
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var data: Dictionary = JSON.parse_string(
        FileAccess.get_file_as_string("res://resources/furniture/phase4_catalog.json")
    )
    definitions = data.objects
    for spec in definitions:
        var fixture = FIXTURE.new()
        add_child(fixture)
        fixture.setup(spec, float(data.world_pixel_scale))
        fixtures.append(fixture)
        var cell_origin := Vector2(200 + spec.cell[0] * CELL.x, 200 + spec.cell[1] * CELL.y)
        var title := Label.new()
        title.name = str(spec.id) + "Label"
        title.text = str(spec.section) + "\n" + str(spec.label)
        title.position = cell_origin + Vector2(44, 28)
        title.add_theme_font_size_override("font_size", 31)
        title.add_theme_color_override("font_color", Color("49382c"))
        title.z_index = 3000
        add_child(title)
        labels.append(title)
        var ident := Label.new()
        ident.text = str(spec.id)
        ident.position = cell_origin + Vector2(44, 108)
        ident.add_theme_font_size_override("font_size", 24)
        ident.add_theme_color_override("font_color", Color("647369"))
        ident.z_index = 3000
        add_child(ident)
        labels.append(ident)
    queue_redraw()


func sort_with_actor(actor: Node2D) -> void:
    # Depth-sort whole modular entities in separate z bands. Internal approved
    # hair/clothing/sock/shoe order is retained rather than interleaved by Y-sort.
    var drawables: Array = fixtures.duplicate()
    drawables.append(actor)
    drawables.sort_custom(
        func(a: Node2D, b: Node2D) -> bool: return a.global_position.y < b.global_position.y
    )
    for i in drawables.size():
        drawables[i].z_index = 32 + i * 64


func toggle_debug() -> void:
    debug_visible = not debug_visible
    for f in fixtures:
        f.set_debug_visible(debug_visible)


func _draw() -> void:
    for spec in definitions:
        var at := Vector2(200 + spec.cell[0] * CELL.x, 200 + spec.cell[1] * CELL.y)
        var rect := Rect2(at, CELL - Vector2(96, 96))
        draw_rect(rect, Color("d8d0b9"))
        draw_rect(rect, Color("8b9c8e"), false, 5.0)
        draw_line(at + Vector2(32, 156), at + Vector2(rect.size.x - 32, 156), Color("b6ad95"), 2.0)
        # A unobstructed walking lane in every test bay.
        draw_line(at + Vector2(40, 918), at + Vector2(rect.size.x - 40, 918), Color("c4bba1"), 2.0)
