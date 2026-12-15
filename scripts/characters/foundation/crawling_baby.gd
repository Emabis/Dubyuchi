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
    rest_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/resting_baby/frames.json"))
    for side in rest_data.views:
        for id in rest_data.views[side]:
            if id not in ["sit", "crawl"]:
                clips.views[side][id] = rest_data.views[side][id]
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
    if floor_rest or is_reserved():
        return
    if toward_crawl == crawling:
        return
    toward_crawl = crawling
    transitioning = true
    distance = 0.0
    velocity = Vector2.ZERO
    if not crawling and progress == clips.sequences.down.size() - 1:
        show_pose("idle")

func advance_motion(delta: float, direction: Vector2) -> void:
    if floor_rest or is_reserved():
        velocity = Vector2.ZERO
        return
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

var hair_palette: Dictionary = {}

func apply_hair_palette(palette: Dictionary) -> void:
    hair_palette = palette
    _textures.clear()
    _refresh()

func _variant(filename: String, uses_skin: bool, colors: Dictionary) -> Texture2D:
    var cached := _textures.has(filename)
    var original := super._variant(filename, uses_skin, colors)
    if cached or hair_palette.is_empty() or not filename.ends_with("/hair.png"):
        return original
    var image := original.get_image()
    image.convert(Image.FORMAT_RGBA8)
    var bounds := image.get_used_rect()
    for y in range(bounds.position.y, bounds.end.y):
        for x in range(bounds.position.x, bounds.end.x):
            var pixel := image.get_pixel(x, y)
            var source := pixel.to_html(false)
            if pixel.a8 and hair_palette.has(source):
                image.set_pixel(x, y, Color(hair_palette[source]))
    _textures[filename] = ImageTexture.create_from_image(image)
    return _textures[filename]

# A weak, per-character reservation covers the approach as well as the lift.
var character_data: CharacterData
var interaction_owner: WeakRef
var supported_by: Node2D
var floor_rest := false
var saved_layer := 0
var saved_mask := 0

func bind_character(data: Resource) -> void:
    character_data = data as CharacterData
    super.bind_character(data)

func claim(person: Node2D) -> bool:
    if interaction_owner != null and interaction_owner.get_ref() != null:
        return false
    interaction_owner = weakref(person)
    velocity = Vector2.ZERO
    return true

func support(person: Node2D, enabled: bool) -> void:
    if interaction_owner == null or interaction_owner.get_ref() != person:
        return
    if enabled and supported_by == null:
        saved_layer = collision_layer
        saved_mask = collision_mask
        collision_layer = 0
        collision_mask = 0
        supported_by = person
    elif not enabled and supported_by == person:
        collision_layer = saved_layer
        collision_mask = saved_mask
        supported_by = null

func relinquish(person: Node2D) -> void:
    if interaction_owner != null and interaction_owner.get_ref() == person:
        support(person, false)
        interaction_owner = null


var rest_data: Dictionary
var rest_clip := ""
var rest_index := 0
var rest_clock := 0.0

func is_reserved() -> bool:
    return interaction_owner != null and interaction_owner.get_ref() != null

func set_facing(side: String) -> bool:
    if not clips.views.is_empty() and not clips.views.get(side, {}).has(pose):
        return false
    return super.set_facing(side)

func rest_busy() -> bool:
    return rest_clip not in ["", "supine", "prone", "breathe"]

func begin_rest(which: String) -> bool:
    if is_reserved() or transitioning or not rest_data.clips.has(which):
        return false
    var spec: Dictionary = rest_data.clips[which]
    if not facing in spec.get("facings", ["front","back"]):
        set_facing("front")
    floor_rest = true
    velocity = Vector2.ZERO
    rest_clip = which
    rest_clock = 0
    rest_index = 0
    show_pose(spec.frames[0])
    return true

func clear_rest(crawl := false) -> void:
    rest_clip = ""
    floor_rest = false
    transitioning = false
    toward_crawl = crawl
    progress = float(clips.sequences.down.size() - 1) if crawl else 0.0
    distance = 0
    show_pose("idle" if crawl else "sit")

func step_rest(delta: float) -> void:
    if not floor_rest or rest_clip in ["", "prone", "supine"]:
        return
    var spec: Dictionary = rest_data.clips[rest_clip]
    rest_clock += delta * 1000.0
    while rest_clock >= spec.time[rest_index]:
        rest_clock -= spec.time[rest_index]
        rest_index += 1
        if rest_index >= spec.frames.size():
            if spec.get("loop", false):
                rest_index = 0
            else:
                var end: String = spec.frames[-1]
                if end == "sit" or end == "crawl":
                    clear_rest(end == "crawl")
                else:
                    begin_rest(spec.get("next", end))
                return
        show_pose(spec.frames[rest_index])

func toggle_rest() -> void:
    if is_reserved() or transitioning:
        return
    match rest_clip:
        "supine": begin_rest("sit_up")
        "prone": begin_rest("crawl_up")
        "": begin_rest("crawl_down" if toward_crawl else "sit_down")

func toggle_sleep() -> void:
    if rest_clip == "supine":
        begin_rest("fall")
    elif rest_clip == "breathe":
        begin_rest("wake")

var resting_pixels := preload("res://scripts/characters/foundation/baby_pixels.gd").new()

func rest_png(key: String) -> Image:
    return resting_pixels.layer(key)
