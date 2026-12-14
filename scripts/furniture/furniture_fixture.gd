extends Node2D
## Atlas references only: licensed pixels are never redrawn or resized in files.
const ROOT := "res://assets/modern_interiors/licensed/"
const PROFILE = preload("res://scripts/furniture/furniture_profile.gd")
var definition: Dictionary
var footprint: Rect2
var collision: CollisionShape2D
var sprites: Array[Sprite2D] = []
var markers: Dictionary = {}
var debug_visible := false
var object_state := 0
var world_factor := 4.0


func setup(spec: Dictionary, common_scale: float) -> void:
    definition = spec
    name = spec.id
    position = Vector2(spec.world_position[0], spec.world_position[1])
    world_factor = common_scale * float(spec.pixel_scale)
    var fp: Array = spec.footprint
    footprint = Rect2(
        float(fp[0]) * world_factor,
        float(fp[1]) * world_factor,
        float(fp[2]) * world_factor,
        float(fp[3]) * world_factor
    )
    var origin := Vector2(spec.origin[0], spec.origin[1])
    for layer in spec.layers:
        var sprite := Sprite2D.new()
        sprite.name = "SuppliedArt%02d" % sprites.size()
        sprite.centered = false
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        var atlas := AtlasTexture.new()
        atlas.atlas = load(ROOT + str(layer.sheet))
        atlas.region = Rect2(layer.rect[0], layer.rect[1], layer.rect[2], layer.rect[3])
        atlas.filter_clip = true
        sprite.texture = atlas
        sprite.position = (origin + Vector2(layer.at[0], layer.at[1])) * world_factor
        sprite.scale = Vector2.ONE * world_factor
        add_child(sprite)
        sprites.append(sprite)
    var solid := StaticBody2D.new()
    solid.name = "SolidFootprint"
    solid.collision_layer = 1
    solid.collision_mask = 1
    add_child(solid)
    collision = CollisionShape2D.new()
    collision.name = "Footprint"
    var shape := RectangleShape2D.new()
    shape.size = footprint.size
    collision.shape = shape
    collision.position = footprint.get_center()
    solid.add_child(collision)
    var stand := Vector2(spec.use[0], spec.use[1])
    var points: Dictionary = {
        "InteractionPoint": stand,
        "StandPoint": stand,
        "UsePoint": Vector2.ZERO,
        "ExitPoint": stand + Vector2(0, 14)
    }
    for key in spec.anchors:
        points[key] = Vector2(spec.anchors[key][0], spec.anchors[key][1])
    # Standard double bed: distinct pillow-side sleep anchors. These do not
    # move or resize any supplied furniture layer or the original SleepPoint.
    if str(spec.id) == "BED_01":
        points["SleepLeftPoint"] = Vector2(-24, points["SleepPoint"].y)
        points["SleepRightPoint"] = Vector2(24, points["SleepPoint"].y)
    for key in points:
        var marker := Marker2D.new()
        marker.name = key
        marker.position = points[key] * world_factor
        add_child(marker)
        markers[key] = marker
    set_meta("interactive", true)
    set_meta("source_credit", spec.source_credit)
    set_meta("scale_locked_per_object", true)


func interaction_profile(age: String) -> Dictionary:
    return PROFILE.for_age(age, str(definition.kind))


func anchor_position(anchor: String, age: String = "child") -> Vector2:
    var profile := interaction_profile(age)
    var offset: Vector2 = profile.get("offset", Vector2.ZERO)
    return (
        markers[anchor].global_position + offset * 4.0 if markers.has(anchor) else global_position
    )


func set_object_state(index: int) -> void:
    # Exposed for the later interaction stage; stage-1 runtime does not call it.
    if not definition.has("animation"):
        return
    var anim: Dictionary = definition.animation
    object_state = clampi(index, 0, anim.frames.size() - 1)
    var cell: Array = anim.cell
    var frame: Array = anim.frames[object_state]
    var atlas := AtlasTexture.new()
    atlas.atlas = load(ROOT + str(anim.sheet))
    atlas.region = Rect2(frame[0] * cell[0], frame[1] * cell[1], cell[0], cell[1])
    atlas.filter_clip = true
    sprites[0].texture = atlas
    if definition.kind == "door":
        collision.set_deferred("disabled", object_state == anim.frames.size() - 1)


func set_debug_visible(value: bool) -> void:
    debug_visible = value
    queue_redraw()


func _draw() -> void:
    if not debug_visible:
        return
    draw_rect(footprint, Color(0.22, 0.46, 0.40, 0.20))
    draw_rect(footprint, Color("326e5b"), false, 3.0)
    for key in markers:
        var p: Vector2 = markers[key].position
        draw_circle(p, 6.0, Color("b65737"))
        draw_line(p - Vector2(10, 0), p + Vector2(10, 0), Color("f3dfb6"), 2.0)
