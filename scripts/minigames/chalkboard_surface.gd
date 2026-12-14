extends Control
class_name ChalkboardSurface
signal paint_applied(distance: float)

# The drawing model belongs to this persistent minigame instance, not an open/close
# session. A transparent ink image is masked to the board's actual quadrilateral.
const BOARD := preload("res://assets/toys/chalkboard/chalkboard.png")
const CANVAS_SIZE := Vector2i(540, 597)
var aperture := PackedVector2Array(
    [Vector2(120, 54), Vector2(402, 90), Vector2(348, 414), Vector2(72, 363)]
)
var ink: Image = Image.create(540, 597, false, Image.FORMAT_RGBA8)
var ink_texture: ImageTexture
var chalk_color := Color.WHITE
var erasing := false
var _drawing := false
var _previous := Vector2.ZERO
var _history: Array[Image] = []
var _mask := PackedByteArray()


func _ready() -> void:
    ink.fill(Color.TRANSPARENT)
    size = Vector2(CANVAS_SIZE)
    mouse_filter = Control.MOUSE_FILTER_STOP
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _mask.resize(CANVAS_SIZE.x * CANVAS_SIZE.y)
    for y in range(CANVAS_SIZE.y):
        for x in range(CANVAS_SIZE.x):
            _mask[y * CANVAS_SIZE.x + x] = int(
                Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), aperture)
            )
    ink_texture = ImageTexture.create_from_image(ink)


func _draw() -> void:
    draw_texture_rect(BOARD, Rect2(Vector2.ZERO, Vector2(CANVAS_SIZE)), false)
    draw_colored_polygon(aperture, Color("20251f"))
    if ink_texture != null:
        draw_texture(ink_texture, Vector2.ZERO)


func contains_board(point: Vector2) -> bool:
    return Geometry2D.is_point_in_polygon(point, aperture)


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and contains_board(event.position):
            remember()
            _drawing = true
            _previous = event.position
            paint_segment(_previous, _previous)
        elif not event.pressed:
            end_stroke()
        accept_event()
    elif event is InputEventMouseMotion and _drawing:
        # GUI mouse capture keeps the stroke connected even outside the Control.
        # Every stamp is masked; the frame and UI can never receive ink.
        paint_segment(_previous, event.position)
        _previous = event.position
        accept_event()


func end_stroke() -> void:
    _drawing = false


func remember() -> void:
    _history.append(ink.duplicate())
    if _history.size() > 20:
        _history.pop_front()


func paint_segment(from: Vector2, to: Vector2) -> void:
    var changed := false
    var radius := 15.0 if erasing else 4.0
    var steps := maxi(1, ceili(from.distance_to(to) / (radius * 0.45)))
    for step in range(steps + 1):
        var point := from.lerp(to, float(step) / steps)
        for y in range(
            maxi(0, floori(point.y - radius)), mini(CANVAS_SIZE.y, ceili(point.y + radius + 1))
        ):
            for x in range(
                maxi(0, floori(point.x - radius)), mini(CANVAS_SIZE.x, ceili(point.x + radius + 1))
            ):
                if (
                    _mask[y * CANVAS_SIZE.x + x] == 1
                    and Vector2(x + 0.5, y + 0.5).distance_squared_to(point) <= radius * radius
                ):
                    var next := Color.TRANSPARENT if erasing else chalk_color
                    if ink.get_pixel(x, y) != next:
                        ink.set_pixel(x, y, next)
                        changed = true
    _refresh()
    if changed:
        paint_applied.emit(from.distance_to(to))


func clear_board() -> void:
    end_stroke()
    remember()
    ink.fill(Color.TRANSPARENT)
    _refresh()


func undo() -> void:
    end_stroke()
    if not _history.is_empty():
        ink = _history.pop_back()
        _refresh()


func _refresh() -> void:
    ink_texture.update(ink)
    queue_redraw()


# Versioned save/load boundary, independent of CharacterData. Call from a future
# room save manager. Closing the minigame never calls clear_board or import_state.
func export_state() -> Dictionary:
    return {"version": 1, "png_base64": Marshalls.raw_to_base64(ink.save_png_to_buffer())}


func import_state(state: Dictionary) -> bool:
    if state.get("version", 0) != 1 or not state.get("png_base64", "") is String:
        return false
    var encoded: String = state.get("png_base64", "")
    if encoded.length() > 2000000:
        return false
    var restored := Image.new()
    if restored.load_png_from_buffer(Marshalls.base64_to_raw(encoded)) != OK:
        return false
    if restored.get_size() != CANVAS_SIZE:
        return false
    restored.convert(Image.FORMAT_RGBA8)
    for y in range(CANVAS_SIZE.y):
        for x in range(CANVAS_SIZE.x):
            if _mask[y * CANVAS_SIZE.x + x] == 0:
                restored.set_pixel(x, y, Color.TRANSPARENT)
    end_stroke()
    _history.clear()
    ink = restored
    _refresh()
    return true
