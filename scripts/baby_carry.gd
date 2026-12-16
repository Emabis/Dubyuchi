extends Node2D
## Phase 5B.4. Frame times are milliseconds. Positions are native pixels
## relative to carrier feet, except baby layers relative to the baby image.
const DATA = "res://resources/baby_carry/"
const PICK = {"sit":"pickup", "idle":"crawl", "supine":"back", "prone":"tummy"}
const DROP = {"place":"sit", "lay":"supine", "prone":"prone"}
const LOW = Vector2(124, 312)
const HIGH = Vector2(1156, 564)
const PAN_TIME = 0.28
var manifest: Dictionary
var art := {}
var pixels := preload("res://scripts/characters/foundation/baby_pixels.gd").new()
var active_fit := ""
var options: Dictionary
var textures := {}
var sprites: Array[Sprite2D] = []
var actor: CharacterBody2D
var character_data: CharacterData
var _watching: Array[Resource] = []
var anchor := Marker2D.new()
var is_attached := false
var anchor_history: Array[String] = []
var clip := ""
var lying := ""
var elapsed := 0.0
var index := 0
var zoom := 0.0
var last := ""
var drop := "place"
var camera_offset := Vector2.ZERO
var walk_position := Vector2.ZERO

func setup(baby: CharacterBody2D) -> void:
    actor = baby
    anchor.name = "CarryAnchor"
    add_child(anchor)
    manifest = JSON.parse_string(FileAccess.get_file_as_string(DATA + "manifest.json"))
    options = manifest.defaults.duplicate()
    options.babyTone = actor.skin_id
    hide()

func held() -> bool:
    return clip in ["rest", "walk"]

func locked() -> bool:
    return (clip != "" and not held()) or actor.transitioning or actor.rest_busy()

func play(id: String) -> void:
    clip = id
    index = 0
    elapsed = 0
    last = ""

func seated() -> void:
    actor.toward_crawl = false
    actor.transitioning = false
    actor.progress = 0
    actor.distance = 0
    actor.velocity = Vector2.ZERO
    actor.show_pose("sit")

func reset() -> void:
    interrupt()
    actor.clear_rest()
    play("")
    zoom = 0
    lying = ""
    camera_offset = Vector2.ZERO
    hide()
    seated()
    actor.show()

func interact() -> void:
    if locked() or actor.rest_clip == "breathe":
        return
    if held():
        if drop == "lay":
            actor.set_facing("front")
        play(drop)
        return
    if not actor.claim(self):
        return
    # A reserved carrier or Baby must release before either foundation swaps.
    for record in [actor.character_data,character_data]:
        if record and not record.stage_will_change.is_connected(_before_growth):
            record.stage_will_change.connect(_before_growth)
            _watching.append(record)
    var pose: String = lying if lying != "" else ("idle" if actor.toward_crawl else "sit")
    actor.clear_rest()
    actor.velocity = Vector2.ZERO
    walk_position = actor.position
    play(PICK[pose])
    lying = ""
    actor.hide()
    show()

func ground_offset(view: String) -> Vector2:
    return Vector2(20 if view == "front" else -18, 0)

func turn() -> void:
    if locked() or lying == "supine":
        return
    actor.set_facing("back" if actor.facing == "front" else "front")
    last = ""

func view_data() -> Dictionary:
    if active_fit != options.fit:
        active_fit = options.fit
        textures.clear()
        art.clear()
    if not art.has(actor.facing):
        var path: String = DATA + "public/" + active_fit + "_" + actor.facing + ".json"
        art[actor.facing] = JSON.parse_string(FileAccess.get_file_as_string(path))
    return art[actor.facing]

func _texture(part: Dictionary) -> Texture2D:
    var key: String = part.get("src", actor.facing + str(int(part.image)))
    if textures.has(key):
        return textures[key]
    var image := pixels.layer(part.src)
    if part.palette != "":
        var suffix := "Color" if part.palette == "hair" else "Tone"
        var palette: Dictionary = manifest.palettes[part.palette][options[part.actor + suffix]]
        var lut := {}
        for source in palette:
            lut[Color(source).to_rgba32()] = Color(palette[source])
        var bounds := image.get_used_rect()
        for y in range(bounds.position.y, bounds.end.y):
            for x in range(bounds.position.x, bounds.end.x):
                var pixel := image.get_pixel(x, y)
                if pixel.a8 and lut.has(pixel.to_rgba32()):
                    image.set_pixel(x, y, lut[pixel.to_rgba32()])
    textures[key] = ImageTexture.create_from_image(image)
    return textures[key]

func _active(p: Dictionary) -> bool:
    if p.get("style","") != "" and p.style != options.adultHair:
        return false
    if p.actor == "baby":
        if p.id == "hair" and not actor.has_hair:
            return false
        if p.id == "diaper" and not actor.equipped.has("diaper"):
            return false
        if (p.id == "one_piece" or p.id.begins_with("sleeve_")) and not actor.equipped.has("one_piece"):
            return false
    return true

func display_frame(id: String, alone := false) -> void:
    var signature := str(options.fit, actor.facing, id, alone)
    if signature == last:
        return
    last = signature
    var sheet := view_data()
    var frame: Dictionary = sheet.frames[id]
    var offset := point(frame.carrier.carry) - point(frame.baby.carry)
    anchor.position = point(frame.carrier.carry)
    var count := 0
    for item in frame.order:
        var part: Dictionary = sheet.parts[int(item[0])]
        if (alone and part.actor != "baby") or not _active(part):
            continue
        if count == sprites.size():
            var node := Sprite2D.new()
            node.centered = false
            sprites.append(node)
            add_child(node)
        var sprite := sprites[count]
        sprite.texture = _texture(part)
        sprite.position = Vector2(item[1], item[2])
        if part.actor == "baby":
            sprite.position += offset
        sprite.show()
        count += 1
    for i in range(count, sprites.size()):
        sprites[i].hide()

func _finish_drop() -> void:
    _stop_watching()
    actor.relinquish(self)
    actor.position = walk_position.round()
    lying = "" if drop == "place" else DROP[drop]
    play("")
    seated()
    if lying != "":
        actor.begin_rest(lying)
    actor.show()
    hide()
    camera_offset = Vector2.ZERO

func _walk(delta: float, direction: Vector2) -> void:
    var previous := walk_position
    walk_position = (previous + direction * 145.0 * delta).clamp(LOW, HIGH)
    var next := "rest" if walk_position == previous else "walk"
    if next != clip:
        play(next)
    if direction.y != 0:
        var view := "back" if direction.y < 0 else "front"
        if actor.facing != view:
            actor.set_facing(view)

func advance(delta: float, direction: Vector2) -> void:
    if clip == "":
        actor.step_rest(delta)
        lying = actor.rest_clip if actor.rest_clip in ["supine", "prone"] else ""
        return
    if held():
        _walk(delta, direction)
    var seq: Dictionary = manifest.clips[clip]
    var ending: bool = DROP.has(clip) and index == seq.frames.size() - 1 and elapsed >= seq.time[index]
    if ending:
        zoom = maxf(0, zoom - delta / PAN_TIME)
        if zoom == 0:
            _finish_drop()
            return
    elif zoom < 1:
        zoom = minf(1, zoom + delta / PAN_TIME)
    elif DROP.has(clip) and index == seq.frames.size() - 1:
        elapsed += delta * 1000.0
    else:
        elapsed += delta * 1000.0
        if elapsed >= seq.time[index]:
            elapsed -= seq.time[index]
            index += 1
            if index >= seq.frames.size():
                if seq.loop:
                    index = 0
                else:
                    play("rest")
                    seq = manifest.clips.rest
    var blend := smoothstep(0.0, 1.0, zoom)
    scale = Vector2.ONE * (4.0 - blend)
    var ratio := (walk_position - LOW) / (HIGH - LOW)
    var target := Vector2(224, 488) + ratio * Vector2(832, 80)
    camera_offset = ((target - walk_position) * blend).round()
    var floor_anchor := ground_offset(actor.facing)
    position = (walk_position + camera_offset - floor_anchor * scale * (1.0 - blend)).round()
    display_frame(seq.frames[index], zoom < 1.0)
    var frame: Dictionary = view_data().frames[seq.frames[index]]
    if is_attached != frame.supported:
        is_attached = frame.supported
        actor.support(self, is_attached)
        anchor_history.append(seq.frames[index])
    # Physics lives in room space. Camera pan and preview zoom affect only drawing.
    if is_attached:
        actor.position = walk_position + (point(frame.carrier.carry) - point(frame.baby.carry) + Vector2(32,56)) * actor.scale
    else:
        actor.position = walk_position.round()

static func point(pair: Array) -> Vector2:
    return Vector2(pair[0], pair[1])

func _before_growth(_from: String, _to: String) -> void:
    if is_instance_valid(actor) and actor.is_reserved() and actor.interaction_owner.get_ref() == self:
        interrupt()

func _stop_watching() -> void:
    for record in _watching:
        if record.stage_will_change.is_connected(_before_growth):
            record.stage_will_change.disconnect(_before_growth)
    _watching.clear()

func interrupt() -> void:
    _stop_watching()
    if not is_instance_valid(actor):
        return
    if actor.interaction_owner != null and actor.interaction_owner.get_ref() == self:
        actor.relinquish(self)
        actor.position = walk_position.round()
        actor.floor_rest = false
        seated()
        actor.show()
    is_attached = false
    play("")
    lying = ""
    camera_offset = Vector2.ZERO
    zoom = 0.0
    hide()

func _exit_tree() -> void:
    interrupt()
