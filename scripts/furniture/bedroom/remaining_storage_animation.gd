extends "res://scripts/furniture/bedroom/fixture_animation.gd"
## Only the three explicitly requested storage states. Source atlases stay unchanged.
var panels: Array = []
var door: Polygon2D
var door_area: Rect2


func setup(item: Node2D):
    fixture = item
    source = fixture.sprites[0]
    if fixture.definition.has("review_open_drawers"):
        for r in fixture.definition.review_open_drawers:
            var area = Rect2(r[0], r[1], r[2], r[3])
            var face = _crop(area)
            var cavity = Polygon2D.new()
            cavity.color = Color("51453f")
            add_child(cavity)
            var interior = Polygon2D.new()
            interior.color = Color("79614d")
            add_child(interior)
            var left = Polygon2D.new()
            left.color = Color("9b7753")
            add_child(left)
            var right = Polygon2D.new()
            right.color = Color("654d40")
            add_child(right)
            add_child(face)
            panels.append(
                {
                    "area": area,
                    "face": face,
                    "cavity": cavity,
                    "interior": interior,
                    "left": left,
                    "right": right
                }
            )
    else:
        var r = fixture.definition.review_open_door
        door_area = Rect2(r[0], r[1], r[2], r[3])
        door = Polygon2D.new()
        door.texture = ImageTexture.create_from_image(
            source.texture.get_image().get_region(Rect2i(door_area))
        )
        door.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        door.uv = PackedVector2Array(
            [
                Vector2.ZERO,
                Vector2(door_area.size.x, 0),
                door_area.size,
                Vector2(0, door_area.size.y)
            ]
        )
        add_child(door)
    _update()


func quad(node: Polygon2D, points: Array):
    node.polygon = PackedVector2Array(points)


func _update():
    if not is_instance_valid(source):
        return
    var f = fixture.world_factor
    var depth = roundf(amount * 4) * 3 * f
    for row in panels:
        var a: Rect2 = row.area
        var p = source.position + a.position * f
        var w = a.size.x * f
        var h = a.size.y * f
        row.face.position = p + Vector2(0, depth)
        quad(row.cavity, [p, p + Vector2(w, 0), p + Vector2(w, h), p + Vector2(0, h)])
        # Visible box interior and two continuous side walls join front to cabinet.
        quad(
            row.interior,
            [
                p + Vector2(3 * f, 0),
                p + Vector2(w - 3 * f, 0),
                p + Vector2(w - 3 * f, depth),
                p + Vector2(3 * f, depth)
            ]
        )
        quad(row.left, [p, p + Vector2(3 * f, 0), p + Vector2(3 * f, depth), p + Vector2(0, depth)])
        quad(
            row.right,
            [
                p + Vector2(w - 3 * f, 0),
                p + Vector2(w, 0),
                p + Vector2(w, depth),
                p + Vector2(w - 3 * f, depth)
            ]
        )
        for k in ["cavity", "interior", "left", "right", "face"]:
            row[k].visible = amount > 0
    if door:
        var p = source.position + door_area.position * f
        var width = door_area.size.x * f * (1 - 0.52 * amount)
        var drop = roundf(amount * 3) * 3 * f
        quad(
            door,
            [
                p,
                p + Vector2(width, drop),
                p + Vector2(width, door_area.size.y * f + drop),
                p + Vector2(0, door_area.size.y * f)
            ]
        )
        door.visible = amount > 0
    queue_redraw()


func _draw():
    if not door or amount <= 0:
        return
    var f = fixture.world_factor
    var p = source.position + door_area.position * f
    draw_rect(Rect2(p, door_area.size * f), Color("574d43"))
    # Interior shelves are visible only behind this one open door leaf.
    for y in [18, 39]:
        draw_rect(Rect2(p + Vector2(3, y) * f, Vector2(18, 3) * f), Color("9b795e"))
    # Stationary hinge pixels remain on the cabinet edge.
    for y in [6, 45]:
        draw_rect(Rect2(p + Vector2(-1, y) * f, Vector2(2, 5) * f), Color("797276"))
