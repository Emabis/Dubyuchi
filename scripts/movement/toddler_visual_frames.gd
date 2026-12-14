extends RefCounted
## Approved modular visual bases. No input, movement, collision or physics code.
## Each currently equipped SpriteFrames is duplicated separately in memory.
## The original equipment sync and original node draw order remain authoritative.
const SkinArt = preload("res://scripts/appearance/skin_art.gd")
const MAP_TEXTURES := {
    "airborne_drape": preload("res://assets/animations/toddler_motion/maps/airborne_drape.png"),
    "airborne_fitted": preload("res://assets/animations/toddler_motion/maps/airborne_fitted.png"),
    "landing_drape": preload("res://assets/animations/toddler_motion/maps/landing_drape.png"),
    "landing_fitted": preload("res://assets/animations/toddler_motion/maps/landing_fitted.png"),
    "prepare_drape": preload("res://assets/animations/toddler_motion/maps/prepare_drape.png"),
    "prepare_fitted": preload("res://assets/animations/toddler_motion/maps/prepare_fitted.png"),
    "recover_drape": preload("res://assets/animations/toddler_motion/maps/recover_drape.png"),
    "recover_fitted": preload("res://assets/animations/toddler_motion/maps/recover_fitted.png"),
    "run_00_drape": preload("res://assets/animations/toddler_motion/maps/run_00_drape.png"),
    "run_00_fitted": preload("res://assets/animations/toddler_motion/maps/run_00_fitted.png"),
    "run_01_drape": preload("res://assets/animations/toddler_motion/maps/run_01_drape.png"),
    "run_01_fitted": preload("res://assets/animations/toddler_motion/maps/run_01_fitted.png"),
    "run_02_drape": preload("res://assets/animations/toddler_motion/maps/run_02_drape.png"),
    "run_02_fitted": preload("res://assets/animations/toddler_motion/maps/run_02_fitted.png"),
    "run_03_drape": preload("res://assets/animations/toddler_motion/maps/run_03_drape.png"),
    "run_03_fitted": preload("res://assets/animations/toddler_motion/maps/run_03_fitted.png"),
    "run_04_drape": preload("res://assets/animations/toddler_motion/maps/run_04_drape.png"),
    "run_04_fitted": preload("res://assets/animations/toddler_motion/maps/run_04_fitted.png"),
    "run_05_drape": preload("res://assets/animations/toddler_motion/maps/run_05_drape.png"),
    "run_05_fitted": preload("res://assets/animations/toddler_motion/maps/run_05_fitted.png"),
    "run_06_drape": preload("res://assets/animations/toddler_motion/maps/run_06_drape.png"),
    "run_06_fitted": preload("res://assets/animations/toddler_motion/maps/run_06_fitted.png"),
    "run_07_drape": preload("res://assets/animations/toddler_motion/maps/run_07_drape.png"),
    "run_07_fitted": preload("res://assets/animations/toddler_motion/maps/run_07_fitted.png"),
    "stand_drape": preload("res://assets/animations/toddler_motion/maps/stand_drape.png"),
    "stand_fitted": preload("res://assets/animations/toddler_motion/maps/stand_fitted.png"),
    "takeoff_drape": preload("res://assets/animations/toddler_motion/maps/takeoff_drape.png"),
    "takeoff_fitted": preload("res://assets/animations/toddler_motion/maps/takeoff_fitted.png"),
}

static var maps: Dictionary = {}
static var cache: Dictionary = {}
const RUN_POSES := ["run_00", "run_01", "run_02", "run_03", "run_04", "run_05", "run_06", "run_07"]
const HOP_POSES := ["prepare", "takeoff", "airborne", "landing", "recover"]
const RUN_DY := [0.0, -1.0, -2.0, -1.0, 0.0, -1.0, -2.0, -1.0]
const HOP_DY := [3.0, -1.0, -4.0, 3.0, 0.0]


static func bake(source: SpriteFrames, profile: String = "fitted") -> SpriteFrames:
    if source == null or not source.has_animation("walk"):
        return source
    if source.has_animation("phase1_run"):
        return source
    var key := str(source.get_instance_id()) + "/" + profile
    if cache.has(key):
        return cache[key]
    var result := source.duplicate() as SpriteFrames
    var images: Array[Image] = []
    for i in range(3):
        var source_image := source.get_frame_texture("walk", i).get_image()
        assert(source_image.get_size() == Vector2i(64, 64))
        images.append(source_image)
    for animation in ["phase1_stand", "phase1_run", "phase1_hop"]:
        if result.has_animation(animation):
            continue
        result.add_animation(animation)
        result.set_animation_loop(animation, animation != "phase1_hop")
        result.set_animation_speed(animation, 14.0 if animation == "phase1_run" else 10.0)
        var names: Array = (
            ["stand"]
            if animation == "phase1_stand"
            else (RUN_POSES if animation == "phase1_run" else HOP_POSES)
        )
        for name in names:
            var map_key: String = name + "_" + profile
            if not maps.has(map_key):
                maps[map_key] = MAP_TEXTURES[map_key].get_image()
            var mapping: Image = maps[map_key]
            var output := Image.create(64, 64, false, Image.FORMAT_RGBA8)
            for y in range(64):
                for x in range(64):
                    var lookup := mapping.get_pixel(x, y)
                    if lookup.a8 == 0:
                        continue
                    output.set_pixel(x, y, images[lookup.b8].get_pixel(lookup.r8, lookup.g8))
            result.add_frame(animation, ImageTexture.create_from_image(output))
    cache[key] = result
    return result


static func prepare_actor(actor: Node) -> void:
    var body: AnimatedSprite2D = actor.toddler_body_animation
    var source := SkinArt.original_frames(body.sprite_frames)
    SkinArt.animation(body, actor.skin_tone, "ToddlerBody", bake(source))
    var profiles := {}
    for item in actor.get_equipped_clothing_items():
        var kind := str(item.get("garment_type", item.get("kind", "")))
        var drape: bool = "skirt" in kind or "dress" in kind or "coat" in kind
        profiles[str(item.slot)] = "drape" if drape else "fitted"
    for node in actor.clothing_equipment.find_children("*", "AnimatedSprite2D", true, false):
        var layer: String = node.get_parent().name
        var profile := "fitted"
        for slot in actor.clothing_equipment._slot_nodes:
            if node.get_parent() == actor.clothing_equipment._slot_nodes[slot]:
                profile = profiles.get(slot, "fitted")
        node.sprite_frames = bake(node.sprite_frames, profile)


static func head_offset(animation: StringName, frame: int) -> float:
    if animation == &"phase1_run":
        return RUN_DY[clampi(frame, 0, 7)]
    if animation == &"phase1_hop":
        return HOP_DY[clampi(frame, 0, 4)]
    return 0.0
