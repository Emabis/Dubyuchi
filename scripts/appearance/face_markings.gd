extends RefCounted
## Optional native-pixel layers painted over the current head's skin shades.
const Patterns = preload("res://scripts/appearance/face_marking_patterns.gd")
const Palettes = preload("res://scripts/appearance/skin_palettes.gd")
const META := "face_markings"
const LAYER := "FacialMarkings"
const TODDLER_SIZE := Vector2i(32, 12)
const TODDLER_ORIGIN := Vector2(-16.5, -12.0)
const LUMINANCE := Vector3(0.2126, 0.7152, 0.0722)
const PIGMENT_DROPS := {
    "freckles": Vector4(20, 25, 33, 36),
    "dimples": Vector4(15, 19, 21, 23),
    "beauty": Vector4(25, 30, 36, 41),
    "mole": Vector4(30, 35, 42, 48),
    "birthmark": Vector4(17, 22, 27, 32),
}
const PIGMENT_WARMTH := {
    "freckles": Vector3(9, -2, 0), "dimples": Vector3(3, -1, 0),
    "beauty": Vector3(6, -1, 0), "mole": Vector3(8, -3, -1), "birthmark": Vector3(23, -6, 1),
}
# Fair, medium and deep skin anchors from the original facial markings sheet.
const DETAIL_PIGMENTS := {
    "freckle": [Vector3(128, 76, 53), Vector3(94, 47, 33), Vector3(34, 19, 19), Vector3(.27, .40, .53)],
    "rose": [Vector3(218, 108, 111), Vector3(220, 110, 107), Vector3(164, 77, 83), Vector3(.13, .22, .34)],
    "apricot": [Vector3(230, 147, 113), Vector3(244, 134, 89), Vector3(167, 103, 71), Vector3(.11, .18, .27)],
    "shadow": [Vector3(133, 92, 92), Vector3(114, 71, 71), Vector3(33, 24, 33), Vector3(.12, .24, .35)],
    "tired": [Vector3(116, 94, 118), Vector3(113, 76, 92), Vector3(35, 22, 44), Vector3(.13, .23, .36)],
    "crease": [Vector3(142, 97, 76), Vector3(108, 65, 47), Vector3(33, 19, 20), Vector3(.20, .32, .46)],
    "highlight": [Vector3(255, 255, 249), Vector3(246, 194, 143), Vector3(136, 88, 69), Vector3(.17, .24, .35)],
    "blemish": [Vector3(187, 98, 97), Vector3(177, 74, 64), Vector3(151, 62, 62), Vector3(.16, .27, .40)],
    "spot": [Vector3(178, 131, 98), Vector3(120, 76, 58), Vector3(93, 55, 46), Vector3(.19, .31, .42)],
}


static func clean(value: Variant) -> Dictionary:
    var result := {}
    if value is Dictionary:
        for group: String in Patterns.LAYER_ORDER:
            var choice: Variant = value.get(group)
            if choice is String and Patterns.OPTIONS[group].has(choice):
                result[group] = choice
    return result


static func from_character(data: Resource) -> Dictionary:
    return clean(data.metadata.get(META, {})) if data != null else {}


static func store_for_character(data: Resource, selections: Dictionary) -> void:
    if data == null or from_character(data) == selections:
        return
    if selections.is_empty():
        data.metadata.erase(META)
    else:
        data.metadata[META] = selections.duplicate()
    data.emit_changed()


static func apply_swaddle(head: Sprite2D, data: Resource, legacy_skin: String) -> void:
    head.texture = Palettes.baby_head(data, legacy_skin)
    apply(head, "baby", from_character(data), Palettes.baby_color(data, legacy_skin))


static func apply(head: Sprite2D, stage: String, selections: Dictionary, tone: Color, back := false) -> void:
    var overlay := head.get_node_or_null(LAYER) as Sprite2D
    var choices: Dictionary = Patterns.STAGES.get(stage, {})
    if head.texture == null or back or selections.is_empty() or choices.is_empty():
        if overlay != null:
            overlay.hide()
        return

    var toddler := stage == "toddler"
    var hood := toddler and float(head.get_instance_shader_parameter(&"hood_face_mask")) > 0.5
    var key := [head.texture, tone, selections.duplicate(), hood]
    if overlay != null and overlay.get_meta(&"marking_inputs", []) == key:
        overlay.visible = overlay.texture != null
        return

    var source := head.texture.get_image()
    var canvas := Image.create(TODDLER_SIZE.x, TODDLER_SIZE.y, false, Image.FORMAT_RGBA8) if toddler else Image.create(
        source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8
    )
    var applied := false
    var ramp := Palettes.ramp_for(Palettes.palette_id(tone), stage)
    var samples: Array[Color] = []
    if not ramp.is_empty():
        samples.assign([ramp.base, ramp.highlight, ramp.shadow])
    var rect := head.get_rect()
    var inverse := head.transform.affine_inverse()

    for group: String in Patterns.LAYER_ORDER:
        var pattern: Dictionary = choices.get(group, {})
        var option: String = selections.get(group, "")
        for point: Array in pattern.get(option, []):
            var pixel := Vector2i(point[0], point[1])
            var at := pixel
            if toddler:
                var sample_at := inverse * (TODDLER_ORIGIN + Vector2(pixel) + Vector2(0.5, 0.5))
                var uv := (sample_at - rect.position) / rect.size
                if hood and not _inside_hood(uv):
                    continue
                at = Vector2i((uv * Vector2(source.get_size())).floor())
            if not Rect2i(Vector2i.ZERO, source.get_size()).has_point(at):
                continue
            var original := source.get_pixelv(at)
            if original.a8 != 255 or not _skin_pixel(original, samples):
                continue
            var ink := canvas.get_pixelv(pixel)
            var color := original * head.self_modulate if ink.a8 == 0 else ink
            var pigment: String = Patterns.PIGMENTS[point[2]]
            canvas.set_pixelv(pixel, _shade(color, pigment, point[3], stage))
            applied = true

    if overlay == null:
        overlay = Sprite2D.new()
        overlay.name = LAYER
        overlay.centered = false
        overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        head.add_child(overlay)
    overlay.position = inverse * TODDLER_ORIGIN if toddler else rect.position
    overlay.scale = Vector2.ONE / head.scale if toddler else Vector2.ONE
    overlay.texture = ImageTexture.create_from_image(canvas) if applied else null
    overlay.visible = applied
    overlay.set_meta(&"marking_inputs", key)


static func _skin_pixel(pixel: Color, samples: Array[Color]) -> bool:
    if samples.is_empty():
        return pixel.r8 > 112 and pixel.g8 > 112 and pixel.b8 > 112
    for shade: Color in samples:
        if shade.to_rgba32() == pixel.to_rgba32():
            return true
    return false


static func _inside_hood(uv: Vector2) -> bool:
    var oval := (uv - Vector2(0.5, 0.53)) / Vector2(0.34, 0.36)
    return uv.y >= 0.42 and oval.length_squared() <= 1.0


static func _curve(value: float, stops: Vector4, levels: Vector4) -> float:
    if value < stops.y:
        return lerpf(levels.x, levels.y, smooth_fraction(value, stops.x, stops.y))
    if value < stops.z:
        return lerpf(levels.y, levels.z, smooth_fraction(value, stops.y, stops.z))
    return lerpf(levels.z, levels.w, smooth_fraction(value, stops.z, stops.w))


static func smooth_fraction(value: float, lower: float, upper: float) -> float:
    return clampf(inverse_lerp(lower, upper, value), 0.0, 1.0)


static func _shade(color: Color, pigment: String, strength: int, stage: String) -> Color:
    var rgb := Vector3(color.r8, color.g8, color.b8)
    var light := rgb.dot(LUMINANCE)
    var result: Vector3
    var weight := (0.84 if strength < 3 else 1.0) * (0.94 if Palettes.SOFTNESS.has(stage) else 1.0)
    if pigment == "blush" or pigment == "nose_tint":
        var amount := smooth_fraction(light, 34, 214)
        var warmth := Vector3(31 - 17 * amount, -8 - 10 * amount, 7 - 8 * amount)
        var lift := _curve(light, Vector4(34, 65, 145, 214), Vector4(11, 9, -4, -12))
        var delta := warmth + Vector3.ONE * (lift - warmth.dot(LUMINANCE))
        result = rgb + delta * weight * (0.70 if pigment == "nose_tint" else 1.0)
    elif PIGMENT_DROPS.has(pigment):
        var drop := _curve(light, Vector4(34, 70, 150, 214), PIGMENT_DROPS[pigment])
        var floor := 0.39 if pigment in ["mole", "beauty"] else 0.44
        var warmth: Vector3 = PIGMENT_WARMTH[pigment]
        var tinted := (rgb + warmth).clamp(Vector3.ZERO, Vector3.ONE * 255)
        result = tinted * (maxf(light * floor, light - drop * weight) / maxf(tinted.dot(LUMINANCE), 1))
    else:
        var shades: Array = DETAIL_PIGMENTS[pigment]
        var target: Vector3 = shades[2].lerp(shades[1], smooth_fraction(light, 54, 148)) if light < 148 else (
            shades[1].lerp(shades[0], smooth_fraction(light, 148, 202))
        )
        var amount: float = shades[3][strength - 1]
        if stage == "teen" and pigment in ["freckle", "rose", "apricot"]:
            amount *= 0.92
        result = rgb.lerp(target, amount)
    result = result.clamp(Vector3.ZERO, Vector3.ONE * 255)
    return Color8(roundi(result.x), roundi(result.y), roundi(result.z))
