extends RefCounted
## Apply the approved pixel ranks to the existing sprite. Original textures and
## frame timings stay available for motion, clothing and interaction poses.
const Palettes = preload("res://scripts/appearance/skin_palettes.gd")
const SOURCE := &"skin_palette_source"
const MAX_TEXTURES := 1024
const MAX_ANIMATIONS := 64

const LIGHT_AREAS := {
    "Head": [Vector4(0.30, 0.38, 0.23, 0.14)],
    "Neck": [Vector4(0.29, 0.67, 0.27, 0.20)],
    "Torso": [Vector4(0.29, 0.30, 0.21, 0.25)],
    "UpperArmL": [Vector4(0.33, 0.35, 0.29, 0.30)],
    "UpperArmR": [Vector4(0.34, 0.34, 0.19, 0.23)],
    "LowerArmL": [Vector4(0.30, 0.45, 0.29, 0.33)],
    "LowerArmR": [Vector4(0.30, 0.44, 0.20, 0.29)],
    "HandL": [Vector4(0.37, 0.34, 0.29, 0.23)],
    "HandR": [Vector4(0.32, 0.36, 0.24, 0.26)],
    "ThighL": [Vector4(0.37, 0.45, 0.29, 0.31)],
    "ThighR": [Vector4(0.34, 0.48, 0.21, 0.27)],
    "CalfL": [Vector4(0.31, 0.40, 0.26, 0.33)],
    "CalfR": [Vector4(0.35, 0.43, 0.21, 0.29)],
    "FootL": [Vector4(0.32, 0.34, 0.30, 0.27)],
    "FootR": [Vector4(0.31, 0.37, 0.23, 0.23)],
    "ChildLegs": [Vector4(0.24, 0.45, 0.16, 0.32), Vector4(0.74, 0.45, 0.14, 0.28)],
    "ToddlerBody": [
        Vector4(0.13, 0.36, 0.085, 0.15), Vector4(0.86, 0.35, 0.064, 0.14),
        Vector4(0.34, 0.78, 0.11, 0.15), Vector4(0.66, 0.69, 0.09, 0.11),
    ],
}
static var _textures := {}
static var _animations := {}


static func original_texture(texture: Texture2D) -> Texture2D:
    return texture.get_meta(SOURCE) as Texture2D if texture != null and texture.has_meta(SOURCE) else texture


static func original_frames(frames: SpriteFrames) -> SpriteFrames:
    return frames.get_meta(SOURCE) as SpriteFrames if frames != null and frames.has_meta(SOURCE) else frames


static func _cache(cache: Dictionary, key: Array, value: Resource, limit: int) -> void:
    if cache.size() >= limit:
        cache.erase(cache.keys()[0])
    cache[key] = value


static func tint_image(
    source: Image, ramp: Dictionary, part: String, toddler: bool = false,
    mirror: bool = false, hood_head: bool = false
) -> Image:
    var result := source.duplicate() as Image
    result.convert(Image.FORMAT_RGBA8)
    var bounds := result.get_used_rect()
    var regions: Array = LIGHT_AREAS.get(part, [])
    var step := 1 if toddler or part == "Ear" else 2
    var threshold := 100 if toddler else 150
    var highlight: Color = ramp.highlight
    var base: Color = ramp.base
    var shadow: Color = ramp.shadow
    var outline_base: Color = ramp.get("outline_base", base)
    for y in range(bounds.position.y, bounds.end.y):
        var dy := (floorf(float(y - bounds.position.y) / step) * step + step * 0.5) / bounds.size.y
        for x in range(bounds.position.x, bounds.end.x):
            var pixel := result.get_pixel(x, y)
            if pixel.a8 == 0:
                continue
            var brightness := roundi(255 * Vector3(pixel.r, pixel.g, pixel.b).dot(Vector3(0.299, 0.587, 0.114)))
            var shaded := pixel * outline_base
            if hood_head:
                shaded *= pixel
            if pixel.a8 == 255 and brightness >= threshold:
                var ox := bounds.end.x - 1 - x if mirror else x - bounds.position.x
                var dx := (floorf(float(ox) / step) * step + step * 0.5) / bounds.size.x
                shaded = base if brightness >= 230 else shadow
                if part == "Ear" and dy < 0.63:
                    shaded = base
                if part == "Neck" and (dy < 0.36 or (dx > 0.72 and dy < 0.76)):
                    shaded = shadow
                if shaded == base and (part != "Head" or not toddler or dy < 0.50):
                    for area: Vector4 in regions:
                        var relative := Vector2((dx - area.x) / area.z, (dy - area.y) / area.w)
                        if relative.length_squared() <= 1.0:
                            shaded = highlight
                            break
            shaded.a = pixel.a
            result.set_pixel(x, y, shaded)
    return result


static func _texture(
    source: Texture2D, id: String, part: String, toddler: bool, mirror: bool, hood_head: bool, stage: String
) -> Texture2D:
    if source == null or id.is_empty():
        return source
    var key := [source.get_instance_id(), id, part, toddler, mirror, hood_head, stage]
    if _textures.has(key):
        return _textures[key]
    var image := source.get_image()
    if image == null or image.is_empty():
        return source
    var graded := tint_image(image, Palettes.ramp_for(id, stage), part, toddler, mirror, hood_head)
    var result := ImageTexture.create_from_image(graded)
    result.set_meta(SOURCE, source)
    _cache(_textures, key, result, MAX_TEXTURES)
    return result


static func sprite(
    node: Sprite2D, tone: Color, part: String, toddler: bool = false,
    source: Texture2D = null, hood_head: bool = false, stage: String = ""
) -> void:
    var id := Palettes.palette_id(tone)
    var original := original_texture(node.texture if source == null else source)
    node.texture = _texture(original, id, part, toddler, node.flip_h, hood_head, "toddler" if toddler else stage)
    var graded := not id.is_empty() and node.texture != original
    node.self_modulate = Color.WHITE if graded else tone
    if hood_head:
        node.set_instance_shader_parameter(&"shaded_skin", graded)


static func _frames(source: SpriteFrames, id: String, part: String) -> SpriteFrames:
    if source == null or id.is_empty():
        return source
    var key := [source.get_instance_id(), id, part]
    if _animations.has(key):
        return _animations[key]
    var result := source.duplicate() as SpriteFrames
    for clip: StringName in source.get_animation_names():
        for index in source.get_frame_count(clip):
            var original := source.get_frame_texture(clip, index)
            result.set_frame(clip, index, _texture(original, id, part, true, false, false, "toddler"),
                source.get_frame_duration(clip, index))
    result.set_meta(SOURCE, source)
    _cache(_animations, key, result, MAX_ANIMATIONS)
    return result


static func animation(
    node: AnimatedSprite2D, tone: Color, part: String, supplied_frames: SpriteFrames = null
) -> void:
    var source := original_frames(node.sprite_frames if supplied_frames == null else supplied_frames)
    var id := Palettes.palette_id(tone)
    var revised := _frames(source, id, part)
    node.self_modulate = tone if id.is_empty() else Color.WHITE
    if revised == node.sprite_frames or revised == null:
        return
    var clip := node.animation
    var frame := node.frame
    var progress := node.frame_progress
    var playing := node.is_playing()
    var speed := node.get_playing_speed() / node.speed_scale if playing and not is_zero_approx(node.speed_scale) else 1.0
    node.sprite_frames = revised
    if revised.has_animation(clip):
        if playing:
            node.play(clip, speed)
        else:
            node.animation = clip
            node.pause()
        node.set_frame_and_progress(frame, progress)
