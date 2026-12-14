extends "res://scripts/characters/foundation/sitting_baby.gd"
## Phase 5B staging actor. CharacterData, palettes and clothing API come from v32.
const FRAME_PATH := "res://assets/characters/crawling_baby/frames.json"
const PIXELS_PER_CYCLE := 8.0
@export_range(0.1, 69.0, 0.1) var crawl_speed := 40.0
@export_range(0.05, 0.4, 0.01) var transition_step := 0.12
var clips: Dictionary
var pose := "sit"
var progress := 0.0
var transitioning := false
var toward_crawl := false
var distance := 0.0
var _last_pose := ""

func _ready() -> void:
    clips = JSON.parse_string(FileAccess.get_file_as_string(FRAME_PATH))
    super._ready()
    for part in ["forearm_l", "forearm_r"]:
        var sprite := Sprite2D.new()
        sprite.name = part
        sprite.centered = false
        sprite.position = -Vector2(_fit.origin[0], _fit.origin[1])
        add_child(sprite)
        _sprites[part] = sprite
    motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
    var contact := CollisionShape2D.new()
    var footprint := RectangleShape2D.new()
    footprint.size = Vector2(16, 4)
    contact.shape = footprint
    contact.position = Vector2(-2, -2)
    add_child(contact)
    _refresh()

func attachment(id: String) -> Vector2:
    var point: Array = clips.views[facing][pose].anchors[id]
    return Vector2(point[0] - clips.origin[0], point[1] - clips.origin[1])

func skin_colors() -> Dictionary:
    # Snap fractional outline channels to the approved v3 bytes before RGBA8 conversion.
    var colors := super.skin_colors()
    for role in ["outline", "crease"]:
        var c: Color = colors[role]
        colors[role] = Color8(c.r8, c.g8, c.b8)
    return colors

func _refresh() -> void:
    if _sprites.is_empty():
        return
    var frame: Dictionary = clips.views[facing][pose]
    var colors := skin_colors()
    for sprite in _sprites.values():
        sprite.hide()
    var layer := 0
    for key in frame.order:
        var sprite: Sprite2D = _sprites[key]
        if key == "hair" and not has_hair:
            continue
        if _fit.slots.has(key) and not equipped.has(key):
            continue
        var uses_skin: bool = key not in ["eyes", "eyebrows", "hair"] and not _fit.slots.has(key)
        var path := "../" + str(frame.paths[key])
        sprite.texture = _variant(path, uses_skin, colors)
        sprite.z_index = layer
        layer += 1
        sprite.show()
    _last_pose = pose

func show_pose(id: String) -> void:
    if id != _last_pose and clips.views[facing].has(id):
        pose = id
        _refresh()

func change_posture(crawling: bool) -> void:
    if toward_crawl == crawling:
        return
    toward_crawl = crawling
    transitioning = true
    distance = 0.0
    velocity = Vector2.ZERO
    if not crawling and progress == clips.sequences.down.size() - 1:
        show_pose("idle")

func advance_motion(delta: float, direction: Vector2) -> void:
    if transitioning:
        var path: Array = clips.sequences.down
        var last := path.size() - 1
        progress = move_toward(progress, last if toward_crawl else 0, delta / transition_step)
        show_pose(path[roundi(progress)])
        transitioning = progress > 0 and progress < last
        return
    if direction.is_zero_approx():
        velocity = Vector2.ZERO
        distance = 0
        show_pose("idle" if toward_crawl else "sit")
        return
    if not toward_crawl:
        change_posture(true)
        return
    if absf(direction.y) > 0.1:
        var view := "back" if direction.y < 0 else "front"
        if view != facing:
            set_facing(view)
    velocity = direction.limit_length() * crawl_speed
    move_and_slide()
    var travel := get_position_delta().length()
    if travel < 0.0001:
        show_pose("idle")
        return
    distance = fposmod(distance + travel / global_scale.x, PIXELS_PER_CYCLE)
    var frames: Array = clips.sequences.crawl
    show_pose(frames[int(distance * frames.size() / PIXELS_PER_CYCLE)])
