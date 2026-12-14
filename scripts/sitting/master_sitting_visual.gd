extends Node2D
## Phase 1 visual only. One mesh shared by all seated furniture previews.
## Input is the CURRENT clothed actor rendered at native resolution on 96x96.
## No default character, body texture, clothing item, skin or hair is assigned here.
var mesh_node: Polygon2D
var seat_anchor := Vector2(48, 59)
var feet_anchor := Vector2(48, 70)


func set_appearance(appearance: Texture2D) -> void:
    assert(appearance != null)
    if is_instance_valid(mesh_node):
        mesh_node.queue_free()
    mesh_node = Polygon2D.new()
    mesh_node.name = "CurrentClothedToddler"
    mesh_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    mesh_node.texture = appearance
    var xs = [0.0, 30.0, 36.0, 40.0, 44.0, 48.0, 52.0, 56.0, 60.0, 66.0, 96.0]
    var ys = [0.0, 40.0, 48.0, 55.0, 60.0, 65.0, 69.0, 73.0, 79.0, 96.0]
    var verts = PackedVector2Array()
    var uvs = PackedVector2Array()
    var polys: Array[PackedInt32Array] = []
    for y in ys:
        for x in xs:
            uvs.append(Vector2(x, y))
            verts.append(_seated_point(Vector2(x, y)))
    for yi in range(ys.size() - 1):
        for xi in range(xs.size() - 1):
            var a = yi * xs.size() + xi
            polys.append(PackedInt32Array([a, a + 1, a + 1 + xs.size(), a + xs.size()]))
    mesh_node.polygon = verts
    mesh_node.uv = uvs
    mesh_node.polygons = polys
    add_child(mesh_node)


func _seated_point(p: Vector2) -> Vector2:
    # The same original appearance is mapped as a connected mesh, so no
    # second body can show beneath it. Head, face and torso stay unchanged.
    if p.y <= 55.0:
        return p
    var result = p
    var right_weight = clampf((p.x - 48.0) / 3.0, 0.0, 1.0)
    var left_y: float
    var right_y: float
    if p.y <= 63.0:
        left_y = 55.0 + (p.y - 55.0) * 0.5
        right_y = left_y
    else:
        left_y = 59.0 + (p.y - 63.0) * 0.6666667 if p.y <= 69.0 else 63.0 + (p.y - 69.0) * 0.875
        right_y = 59.0 + (p.y - 63.0) * 1.3333333 if p.y <= 66.0 else 63.0 + (p.y - 66.0) * 1.4
    result.y = lerpf(left_y, right_y, right_weight)
    # Thighs project towards the viewer; knees spread before the lower
    # legs turn downward. This is one pose for both furniture anchors.
    var knee_y = lerpf(68.0, 66.0, right_weight)
    var foot_y = lerpf(77.0, 71.0, right_weight)
    var spread = 6.0 * clampf((p.y - 57.0) / (knee_y - 57.0), 0.0, 1.0)
    if p.y > knee_y:
        spread = lerpf(6.0, 3.0, clampf((p.y - knee_y) / (foot_y - knee_y), 0.0, 1.0))
    var side_weight = clampf(absf(p.x - 48.0) / 7.0, 0.0, 1.0)
    result.x += signf(p.x - 48.0) * spread * side_weight
    return result.round()
