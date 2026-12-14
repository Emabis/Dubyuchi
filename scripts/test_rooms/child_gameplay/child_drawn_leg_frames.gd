extends RefCounted
## Native pixel drawings. Each row gives the inclusive left/right silhouette.
## These contours are authored poses, not rotated or sheared standing sprites.
## The approved six-pixel hip-to-ankle height is the maximum in every pose.
const CONTOURS = [
    [[14, 25], [14, 25], [15, 25], [15, 24], [15, 24], [15, 24]],  # planted / full length
    [[14, 25], [14, 25], [15, 25], [15, 24], [15, 24]],  # loaded / knee softens
    [[14, 25], [15, 25], [15, 24], [16, 24]],  # support recedes
    [[14, 25], [15, 25], [16, 24]],  # tucked passing
    [[14, 25], [14, 25], [15, 25], [16, 25]],  # passing, knee forward
    [[14, 25], [15, 25], [15, 24], [15, 24]],  # heel leaving
    [[14, 25], [15, 25], [16, 25], [16, 24], [16, 24]],  # reaching
    [[14, 25], [14, 25], [15, 25], [16, 25], [16, 24], [16, 24]],  # receiving weight
    [[14, 25], [15, 25], [15, 24]],  # run knee raised
    [[14, 25], [14, 25], [15, 24], [16, 24]],  # run flight
    [[14, 25], [14, 25], [15, 25], [15, 24], [16, 24]],  # landing/recovery
    [[14, 25], [15, 25], [16, 25]],  # airborne tuck
    [[14, 25], [15, 25]],  # compact run recovery
    [[14, 25], [14, 25], [15, 25], [15, 24]],  # compressed supporting knee
    [[14, 25], [15, 25], [16, 25], [16, 24]],  # support turning into passing
]
const WALK_L = [0, 13, 2, 14, 5, 3, 6, 7]
const WALK_R = [5, 3, 6, 7, 0, 13, 2, 14]
const RUN_L = [0, 1, 9, 14, 3, 8, 6, 7]
const RUN_R = [3, 8, 6, 7, 0, 1, 9, 14]
const WALK_BOB = [0, 1, 0, -1, 0, 1, 0, -1]
const RUN_BOB = [1, 0, -1, -2, 1, 0, -1, -2]
const NAMES = [
    "LEFT CONTACT",
    "LEFT LOAD",
    "PASSING",
    "TRANSFER",
    "RIGHT CONTACT",
    "RIGHT LOAD",
    "PASSING",
    "TRANSFER"
]
var actor: Node2D
var cache: Dictionary = {}


func _init(base: Node2D) -> void:
    actor = base


func get_frame(state: String, index: int, stage: String = "") -> Dictionary:
    var key: String = state + "_" + str(index) + "_" + stage
    if cache.has(key):
        return cache[key]
    var image: Image = Image.create(actor.art.width, actor.art.height, false, Image.FORMAT_RGBA8)
    var ids: Array = []
    if state == "WALK":
        ids = [WALK_L[index], WALK_R[index]]
    elif state == "RUN":
        ids = [RUN_L[index], RUN_R[index]]
    elif state == "JUMP":
        ids = [11, 11] if stage == "AIR" else [10, 10]
    var offsets: Dictionary = {}
    for side in ["L", "R"]:
        if ids.is_empty():
            offsets[side] = Vector2.ZERO
            for part in ["Thigh", "Calf", "Foot"]:
                var source: Image = actor.art.images[part + side]
                image.blend_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), Vector2i.ZERO)
            continue
        var shape: Array = CONTOURS[ids[0 if side == "L" else 1]]
        var offset = Vector2i(-1 if side == "L" else 1, shape.size() - 6)
        offsets[side] = Vector2(offset)
        for y in shape.size():
            var span: Array = shape[y]
            for x in range(span[0], span[1] + 1):
                var outline: bool = x == span[0] or x == span[1]
                var shade: float = 0.78 if x == span[1] - 1 else 1.0
                var color = Color(0.12, 0.10, 0.09, 1) if outline else Color(shade, shade, shade, 1)
                var px: int = x if side == "L" else 53 - x
                image.set_pixel(px, 68 + y, color)
        # The bare foot and equipped shoe both use this same integer ankle socket.
        # Existing foot artwork is kept rigid; all thigh/knee/calf pixels above it
        # are the new frame drawing.
        var foot: Image = actor.art.images["Foot" + side]
        var bounds: Rect2i = foot.get_used_rect()
        image.blend_rect(foot, bounds, bounds.position + offset)
    var result = {
        "texture": ImageTexture.create_from_image(image),
        "image": image,
        "offsets": offsets,
        "ids": ids
    }
    cache[key] = result
    return result
