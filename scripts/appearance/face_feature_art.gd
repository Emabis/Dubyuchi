extends RefCounted
## Draws the approved face templates at one pixel per game pixel.
const Catalog = preload("res://scripts/appearance/face_feature_catalog.gd")

var _head: Image
var _result: Image
var _bounds: Rect2i
var _covered: Callable
var _eye_tops := {}
var _eye_y: int


func render(head: Image, stage: String, tone: Color, choices: Dictionary, covered := Callable()) -> Image:
    _head = head
    _bounds = head.get_used_rect()
    _covered = covered
    _eye_tops.clear()
    _result = Image.create(_bounds.end.x, _bounds.end.y, false, Image.FORMAT_RGBA8)
    var profile: Dictionary = Catalog.STAGES[stage]
    var preset: Array = Catalog.EXPRESSIONS[choices.expression]
    var shape: Array = Catalog.SHAPES[choices.shape]
    var mood: Dictionary = Catalog.EYES[preset[0]]
    var iris: Dictionary = Catalog.COLORS[choices.color]
    var pigment := _pigments(tone, profile.age)
    var brow_id: String = choices.brow if not choices.brow.is_empty() else preset[1]
    if brow_id == "Follow eye shape":
        brow_id = Catalog.SHAPE_BROWS[choices.shape]
    var brow: Dictionary = Catalog.BROWS[brow_id]
    var middle := _bounds.position.x + floori(_bounds.size.x * 0.5)
    _eye_y = _bounds.position.y + int(profile.height)
    var left := middle - int(profile.spacing) - 6
    var right := middle + int(profile.spacing) + 5

    if mood.has("closed"):
        _draw_closed_eye(left, 1, mood, pigment, profile.age)
        _draw_closed_eye(right, -1, mood, pigment, profile.age)
    else:
        _draw_open_eye(left, 1, shape, mood, pigment, iris, profile)
        _draw_open_eye(right, -1, shape, mood, pigment, iris, profile)
    _draw_brow(left, 1, brow.left, pigment, profile.age)
    _draw_brow(right, -1, brow.get("right", brow.left), pigment, profile.age)

    var mouth_y := _bounds.end.y - int(profile.mouth)
    _plot(Vector2i(middle, mouth_y - 4), pigment.soft)
    _plot(Vector2i(middle - 1, mouth_y - 3), pigment.soft)
    _plot(Vector2i(middle + 1, mouth_y - 3), pigment.crease)
    if profile.age == 3:
        for side in [-1, 1]:
            _plot(Vector2i(middle + side * 7, mouth_y + 2), pigment.soft)
            _plot(Vector2i(middle + side * 8, mouth_y + 1), pigment.soft)
    var mouth_id: String = choices.mouth if not choices.mouth.is_empty() else preset[2]
    _draw_mouth(middle, mouth_y, Catalog.MOUTHS[mouth_id], pigment)
    return _result


static func hair_coverage(head: Sprite2D, front: Sprite2D) -> Callable:
    if front == null or not front.is_visible_in_tree() or front.texture == null:
        return Callable()
    var image := front.texture.get_image()
    if image == null or image.is_empty():
        return Callable()
    var rect := front.get_rect()
    var head_to_hair := front.global_transform.affine_inverse() * head.global_transform
    var pixel_origin := head.get_rect().position + Vector2(0.5, 0.5)
    var flipped_h := front.flip_h
    var flipped_v := front.flip_v
    var size := Vector2(image.get_size())
    return func(pixel: Vector2i) -> bool:
        var local := head_to_hair * (pixel_origin + Vector2(pixel))
        if not rect.has_point(local):
            return false
        var uv := (local - rect.position) / rect.size
        var at := Vector2i((uv * size).floor())
        if flipped_h:
            at.x = image.get_width() - 1 - at.x
        if flipped_v:
            at.y = image.get_height() - 1 - at.y
        return image.get_pixelv(at).a8 > 0


func _available(pixel: Vector2i) -> bool:
    if not _bounds.has_point(pixel):
        return false
    var sample := _head.get_pixelv(pixel)
    # The Foundation head uses gray skin and a separate, darker outline.
    return sample.a8 == 255 and sample.r8 >= 150 and (not _covered.is_valid() or not _covered.call(pixel))


func _plot(pixel: Vector2i, color: Color, eyelid := false) -> void:
    if not _available(pixel):
        return
    _result.set_pixelv(pixel, color)
    if eyelid and pixel.y >= _eye_y - 3 and pixel.y <= _eye_y + 4:
        _eye_tops[pixel.x] = mini(_eye_top(pixel.x), pixel.y) if _eye_tops.has(pixel.x) else pixel.y


func _eye_top(x: int) -> int:
    return _eye_tops.get(x, _eye_y + 2)


func _draw_mouth(middle: int, top: int, rows: Array, paint: Dictionary) -> void:
    for y in rows.size():
        var line: String = rows[y]
        var left := floori(middle - (line.length() - 1) * 0.5)
        for x in line.length():
            var symbol := line[x]
            if symbol != ".":
                _plot(Vector2i(left + x, top + y), paint[symbol])


func _draw_brow(start: int, direction: int, heights: Array, paint: Dictionary, age: int) -> void:
    var baseline := _eye_y - (2 if age == 3 else 3)
    var fitted: Array[int] = []
    for i in heights.size():
        var x := start + direction * (i + 1)
        var lid := _eye_top(x)
        var y := mini(baseline + int(heights[i]), lid - 2)
        for candidate in range(y, y + 3):
            if candidate < lid - 1 and _available(Vector2i(x, candidate)):
                y = candidate
                break
        fitted.append(y)

    for i in fitted.size():
        var x := start + direction * (i + 1)
        var y := fitted[i]
        _plot(Vector2i(x, y), paint.edge if i == 0 or i == 8 else paint.brow)
        if age < 3 and i > 1 and i < 5 and y + 1 < _eye_top(x) - 1 and y == fitted[i - 1]:
            _plot(Vector2i(x, y + 1), paint.brow)
        if age == 3 and i > 2 and i < 5:
            _plot(Vector2i(x, y - 1), paint.soft)


func _draw_closed_eye(start: int, direction: int, mood: Dictionary, paint: Dictionary, age: int) -> void:
    var rows: Array = mood.closed
    var pinch := 1 if mood.get("tense", false) else 0
    for column in rows.size():
        var x := start + direction * column
        var y := _eye_y + int(rows[column]) + pinch
        _plot(Vector2i(x, y), paint.lash, true)
        if column > 1 and column < 8:
            _plot(Vector2i(x, y + 1), paint.rim)
        if age >= 2 and column >= 1 and column <= 3:
            _plot(Vector2i(x, y + 3), paint.crease)


func _draw_open_eye(
    start: int, direction: int, shape: Array, mood: Dictionary, paint: Dictionary, iris: Dictionary, profile: Dictionary
) -> void:
    var age: int = profile.age
    var pupil_x := 5 + int(mood.get("gaze", 0)) * direction
    var small := mood.has("iris")
    var iris_width := float(mood.get("iris", 2.65))
    var somber: bool = mood.get("somber", false)
    var catchlight := Vector2i(-1, -1)
    var raise: Array = mood.get("upper", [])
    var lower: Array = mood.get("lower", [])
    for column in 11:
        var x := start + direction * column
        var bottom := int(shape[1][column]) + (0 if lower.is_empty() else int(lower[column]))
        var crown := int(shape[0][column]) + (0 if raise.is_empty() else int(raise[column]))
        if direction == -1 and column > 0 and column < 10:
            crown += int(mood.get("asymmetry", 0))
        var top := mini(crown + (int(profile.lid) if bottom - crown >= 4 else 0),
            bottom - (2 if column > 1 and column < 9 else 0))
        if age >= 2 and column >= 1 and column <= (4 if age == 3 else 2):
            _plot(Vector2i(x, _eye_y + top - 2), paint.crease)
        var pupil_distance := absi(column - pupil_x)
        for row in range(top, bottom + 1):
            var shade: Color = paint.lash
            var ink := Vector2i(x, _eye_y + row)
            if row > top:
                var inside_iris := pupil_distance <= iris_width and (not small or (row >= 1 and row <= 5))
                if inside_iris and (row != bottom or pupil_distance < 2):
                    shade = _iris_shade(iris, pupil_distance, row, top, bottom)
                    if somber:
                        shade = _blend(shade, Color(iris.dark), 0.32)
                    if column == pupil_x - direction and row == maxi(top + 1, 1 if small else 0):
                        catchlight = ink
                elif row == top + 1:
                    shade = Color("c7bdc5")
                elif row == bottom and (column < 2 or column > 8):
                    shade = paint.rim
                else:
                    shade = Color("f4ebe1")
            _plot(ink, shade, true)
        if column > 0 and column < 10:
            _plot(Vector2i(x, _eye_y + bottom + 1), paint.rim if column < 3 or column > 7 else paint.soft)
        if age == 3 and column >= 1 and column <= 4:
            _plot(Vector2i(x, _eye_y + bottom + 3), paint.crease)
    if catchlight.x >= 0:
        _plot(catchlight, Color("e7dfdc") if somber else Color("fffcf2"), true)


static func _iris_shade(iris: Dictionary, distance: int, row: int, top: int, bottom: int) -> Color:
    if distance == 0 and row <= 4 and row != bottom:
        return Color(iris.dark)
    if row == top + 1 or row < 2:
        return Color(iris.upper)
    if row >= bottom - 1:
        return Color(iris.fleck if distance == 1 else iris.lower)
    return Color(iris.mid)


static func _blend(base: Color, tint: Color, amount: float) -> Color:
    return Color8(
        roundi(lerpf(base.r8, tint.r8, amount)),
        roundi(lerpf(base.g8, tint.g8, amount)),
        roundi(lerpf(base.b8, tint.b8, amount))
    )


static func _pigments(skin: Color, age: int) -> Dictionary:
    var dark := skin.r8 * 0.299 + skin.g8 * 0.587 + skin.b8 * 0.114 < 105
    var crease := _blend(skin, Color("261720" if dark else "654848"), 0.36 if dark else 0.31)
    var soft := _blend(skin, Color("a28575" if dark else "8c6256"), 0.18 if dark else 0.22)
    var brow: Color
    if dark:
        brow = _blend(Color("241820"), Color("58464a"), 0.35 if age == 3 else 0.12)
    else:
        var maturity := 0.44 if age == 3 else (0.22 if age == 2 else 0.0)
        brow = _blend(Color("493033"), Color("694f45"), maturity)
    return {
        "crease": crease, "soft": soft, "brow": brow,
        "lash": Color("1f171f" if dark else "39262d"),
        "rim": _blend(skin, Color("70464b"), 0.35 if dark else 0.46),
        "edge": _blend(brow, skin, 0.31),
        "i": Color("24151d" if dark else "4c2b32"), "d": Color("321c29"),
        "l": _blend(skin, Color("803c4d"), 0.45), "s": soft,
        "t": Color("f4e3d7"), "u": Color("bb6d7a"),
    }
