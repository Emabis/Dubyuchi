extends Node2D
## Bedroom-only physical state; all moving faces use exact supplied atlas pixels.
var fixture: Node2D
var amount := 0.0
var target := 0.0
var front: Sprite2D
var fronts: Array = []
var recess: Polygon2D
var rect := Rect2()
var source: Sprite2D
var glow: Polygon2D
var observed: Array = ["CLOSED"]


func setup(item: Node2D):
    fixture = item
    source = fixture.sprites[0]
    if fixture.definition.has("drawer"):
        var r = fixture.definition.drawer
        rect = Rect2(r[0], r[1], r[2], r[3])
        recess = Polygon2D.new()
        recess.color = Color("51453f")
        add_child(recess)
        front = _crop(rect)
        add_child(front)
    elif fixture.definition.has("door_regions"):
        for r in fixture.definition.door_regions:
            var area = Rect2(r[0], r[1], r[2], r[3])
            var door = _crop(area)
            var backing = Polygon2D.new()
            backing.color = Color("50463f")
            var p = source.position + area.position * fixture.world_factor
            backing.polygon = PackedVector2Array(
                [
                    p,
                    p + Vector2(area.size.x * fixture.world_factor, 0),
                    p + area.size * fixture.world_factor,
                    p + Vector2(0, area.size.y * fixture.world_factor)
                ]
            )
            add_child(backing)
            add_child(door)
            fronts.append({"sprite": door, "rect": area, "position": door.position})
    if fixture.definition.bedroom_action == "lamp":
        glow = Polygon2D.new()
        glow.color = Color(1.0, 0.85, 0.49, 0.18)
        var points = PackedVector2Array()
        var c = fixture.definition.glow_center
        for i in 16:
            points.append(
                (
                    Vector2(c[0], c[1]) * fixture.world_factor
                    + Vector2.from_angle(TAU * i / 16.0) * 110
                )
            )
        glow.polygon = points
        glow.z_index = -1
        add_child(glow)
        glow.hide()
    _update()


func _crop(area: Rect2) -> Sprite2D:
    var s = Sprite2D.new()
    s.centered = false
    s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var tex = source.texture.duplicate()
    tex.region = Rect2(tex.region.position + area.position, area.size)
    s.texture = tex
    s.position = source.position + area.position * fixture.world_factor
    s.scale = source.scale
    return s


func set_open(opened: bool):
    target = 1.0 if opened else 0.0
    observed.append("OPENING" if opened else "CLOSING")
    if fixture.has_meta("bedroom_storage"):
        fixture.get_meta("bedroom_storage").set_open(opened)


func _process(dt: float):
    var before = amount
    amount = move_toward(amount, target, dt * 1.8)
    if before != amount:
        _update()
        if is_equal_approx(amount, target):
            observed.append("OPEN" if target > 0 else "CLOSED")


func _update():
    if front:
        var d = roundf(amount * 3) * 3 * fixture.world_factor
        front.position = source.position + rect.position * fixture.world_factor + Vector2(0, d)
        var p = source.position + rect.position * fixture.world_factor
        var size = rect.size * fixture.world_factor
        recess.polygon = PackedVector2Array(
            [p, p + Vector2(size.x, 0), p + size + Vector2(0, d), p + Vector2(0, size.y + d)]
        )
        # Continuous side walls keep the moving drawer front attached to its cabinet.
        queue_redraw()
    for i in fronts.size():
        var row = fronts[i]
        var s: Sprite2D = row.sprite
        var area: Rect2 = row.rect
        var width = 1.0 - 0.78 * amount
        s.scale.x = fixture.world_factor * width
        s.position = row.position
        if i % 2 == 1:
            s.position.x += area.size.x * fixture.world_factor * (1 - width)
    if glow:
        glow.visible = amount > 0.3


func _draw():
    if not front or amount <= 0:
        return
    var p = source.position + rect.position * fixture.world_factor
    var depth = roundf(amount * 3) * 3 * fixture.world_factor
    var width = rect.size.x * fixture.world_factor
    # Colors sampled from the source drawer edge rather than a replacement art style.
    var im = source.texture.get_image()
    var c = im.get_pixel(int(rect.position.x), int(rect.position.y + 3))
    if c.a < 0.5:
        c = Color("7d6557")
    draw_rect(Rect2(p, Vector2(3 * fixture.world_factor, depth)), c)
    draw_rect(
        Rect2(
            p + Vector2(width - 3 * fixture.world_factor, 0),
            Vector2(3 * fixture.world_factor, depth)
        ),
        c
    )
