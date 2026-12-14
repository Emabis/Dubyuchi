extends RefCounted
## Bedroom chair only: native pixel knee, shin and ankle poses; no standing-strip transforms.
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const SkinArt = preload("res://scripts/appearance/skin_art.gd")
var actor: Node2D
var stack: Node2D
var sprite: Sprite2D
var cache: Dictionary = {}
var torso_texture: Texture2D
var torso_upper: Texture2D
var trouser_torso: Sprite2D
var trouser_visible := true


func _init(base: Node2D, legs: Node2D):
    actor = base
    stack = legs
    torso_texture = actor.parts.Torso.texture
    var upper = torso_texture.get_image().duplicate()
    for y in range(64, upper.get_height()):
        for x in upper.get_width():
            upper.set_pixel(x, y, Color.TRANSPARENT)
    torso_upper = ImageTexture.create_from_image(upper)
    trouser_torso = actor.get_node("ChildClothing")._slot_layers.bottoms.Torso
    trouser_visible = trouser_torso.visible
    sprite = Sprite2D.new()
    sprite.centered = false
    sprite.position = actor.art.origin
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    actor.rig.add_child(sprite)
    actor.rig.move_child(sprite, 1)
    sprite.hide()


func show_pose(amount: float):
    if amount < 0.2:
        reset()
        return
    var stage = mini(2, int((amount - 0.2) * 3.75))
    if not cache.has(stage):
        cache[stage] = make_frame(stage)
    stack.hide()
    sprite.texture = cache[stage]
    sprite.show()
    actor.parts.Torso.texture = torso_upper
    trouser_torso.hide()


func reset():
    stack.show()
    sprite.hide()
    actor.parts.Torso.texture = torso_texture
    trouser_torso.visible = trouser_visible


func make_frame(stage: int) -> Texture2D:
    var im = Image.create(54, 87, false, Image.FORMAT_RGBA8)
    var mask = Image.create(54, 87, false, Image.FORMAT_RGBA8)
    var spread = [0, 0, 0][stage]
    var lower = [0, 1, 3][stage]
    var offsets = {"L": Vector2i(-spread, lower), "R": Vector2i(spread, lower)}
    # Thighs project across the seat, round into knees, then narrower shins hang
    # over its front edge. Left/right knees remain visibly separate.
    var spans = [
        [13, 25],
        [12, 25],
        [12, 25],
        [12, 24],
        [13, 24],
        [14, 23],
        [15, 22],
        [15, 22],
        [15, 22],
        [15, 22],
        [16, 22]
    ]
    var skin: Color = actor.skin_tone
    var ramp: Dictionary = SkinPalettes.ramp_for(SkinPalettes.palette_id(skin), "child")
    var shade: Color = ramp.get("shadow", skin.darkened(0.2))
    var high: Color = ramp.get("highlight", skin)
    for side in ["L", "R"]:
        for y in spans.size():
            var row = spans[y]
            for x in range(row[0], row[1] + 1):
                var px = x if side == "L" else 53 - x
                var c = skin
                if x == row[0] or x == row[1]:
                    c = Color("493b30")
                elif x == row[1] - 1:
                    c = shade
                elif y in [2, 3] and x in [row[0] + 2, row[0] + 3]:
                    c = high
                im.set_pixel(px, 65 + y, c)
                mask.set_pixel(px, 65 + y, Color.WHITE)
        var part: String = "Foot" + side
        var foot: Image = actor.art.images[part]
        if not ramp.is_empty():
            foot = SkinArt.tint_image(foot, ramp, part)
        else:
            foot = foot.duplicate()
            for y in foot.get_height():
                for x in foot.get_width():
                    foot.set_pixel(x, y, foot.get_pixel(x, y) * skin)
        var b = foot.get_used_rect()
        im.blend_rect(foot, b, b.position + offsets[side])
    for slot in stack.ORDER:
        for part in stack.PARTS:
            var source = stack.copies[slot][part]
            if source.texture == null:
                continue
            var src: Image = source.texture.get_image()
            var side: String = part.right(1)
            var off: Vector2i = offsets[side]
            if slot in ["bottoms", "dress", "cardigan", "shirt"] and part.begins_with("Thigh"):
                continue
            if slot in ["socks", "tights"]:
                src = src.duplicate()
                for y in src.get_height():
                    for x in src.get_width():
                        var at = Vector2i(x, y) + off
                        if (
                            at.x < 0
                            or at.x >= 54
                            or at.y < 0
                            or at.y >= 87
                            or mask.get_pixelv(at).a < .5
                        ):
                            src.set_pixel(x, y, Color.TRANSPARENT)
            var bounds = src.get_used_rect()
            im.blend_rect(src, bounds, bounds.position + off)
    # Seated shorts are a new foreshortened lap silhouette, sampled from the
    # equipped torso garment; the upright pelvis is hidden only during this pose.
    if trouser_torso.texture:
        var src = trouser_torso.texture.get_image()
        var cloth = src.get_pixel(18, 65)
        var edge = src.get_pixel(14, 65)
        var seam = src.get_pixel(26, 66)
        var lap = [
            [[14, 25], [14, 25], [14, 25], [15, 25], [15, 24]],
            [[14, 25], [13, 25], [12, 25], [13, 25], [14, 24]],
            [[14, 25], [13, 25], [12, 25], [12, 25], [13, 24]]
        ][stage]
        for side in ["L", "R"]:
            for y in lap.size():
                var row = lap[y]
                for x in range(row[0], row[1] + 1):
                    var px = x if side == "L" else 53 - x
                    var color = cloth
                    if x == row[0] or x == row[1]:
                        color = edge
                    if y == 4:
                        color = seam
                    elif y == 2 and x > row[0] and x < row[1]:
                        color = cloth.lightened(.08)
                    im.set_pixel(px, 63 + y, color)
    return ImageTexture.create_from_image(im)


func dispose():
    reset()
    sprite.queue_free()
