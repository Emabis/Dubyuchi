extends RefCounted
## Individual front/back Updo mounts, measured on the locked 54 x 42 Child skull.
## Source textures remain whole and unchanged; uniform scale preserves each silhouette.
const FIT := {
    "CH_UPDO_STRAIGHT_BOY_01":
    {"front": [Vector2(-58, -39), 0.9], "back": [Vector2(-59, -41), 0.925]},
    "CH_UPDO_STRAIGHT_BOY_02":
    {"front": [Vector2(-58, -39), 0.9], "back": [Vector2(-61, -38), 0.95]},
    "CH_UPDO_STRAIGHT_BOY_03":
    {"front": [Vector2(-56, -39), 0.875], "back": [Vector2(-55, -35), 0.85]},
    "CH_UPDO_STRAIGHT_GIRL_01":
    {"front": [Vector2(-58, -37), 0.9], "back": [Vector2(-56, -39), 0.875]},
    "CH_UPDO_STRAIGHT_GIRL_02":
    {"front": [Vector2(-58, -38), 0.9], "back": [Vector2(-58, -37), 0.925]},
    "CH_UPDO_STRAIGHT_GIRL_03":
    {"front": [Vector2(-53, -37), 0.825], "back": [Vector2(-55, -33), 0.875]},
    "CH_UPDO_STRAIGHT_GIRL_04":
    {"front": [Vector2(-54, -36), 0.85], "back": [Vector2(-51, -30), 0.8]},
    "CH_UPDO_STRAIGHT_GIRL_05":
    {"front": [Vector2(-55, -36), 0.85], "back": [Vector2(-54, -34), 0.85]},
    "CH_UPDO_STRAIGHT_GIRL_06":
    {"front": [Vector2(-56, -33), 0.875], "back": [Vector2(-54, -35), 0.85]},
    "CH_UPDO_STRAIGHT_GIRL_07":
    {"front": [Vector2(-58, -43), 0.9], "back": [Vector2(-59, -36), 0.925]},
    "CH_UPDO_STRAIGHT_GIRL_08":
    {"front": [Vector2(-53, -36), 0.825], "back": [Vector2(-53, -40), 0.825]},
    "CH_UPDO_STRAIGHT_GIRL_09":
    {"front": [Vector2(-59, -42), 0.925], "back": [Vector2(-56, -36), 0.875]},
    "CH_UPDO_STRAIGHT_GIRL_10":
    {"front": [Vector2(-56, -39), 0.875], "back": [Vector2(-55, -35), 0.85]},
    "CH_UPDO_WAVY_BOY_01":
    {"front": [Vector2(-59, -47), 0.925], "back": [Vector2(-56, -37), 0.875]},
    "CH_UPDO_WAVY_BOY_02": {"front": [Vector2(-54, -36), 0.85], "back": [Vector2(-59, -36), 0.925]},
    "CH_UPDO_WAVY_BOY_03":
    {"front": [Vector2(-52, -32), 0.825], "back": [Vector2(-57, -37), 0.875]},
    "CH_UPDO_WAVY_GIRL_01":
    {"front": [Vector2(-56, -40), 0.875], "back": [Vector2(-60, -41), 0.95]},
    "CH_UPDO_WAVY_GIRL_02": {"front": [Vector2(-57, -39), 0.9], "back": [Vector2(-61, -37), 0.95]},
    "CH_UPDO_WAVY_GIRL_03":
    {"front": [Vector2(-56, -41), 0.875], "back": [Vector2(-56, -33), 0.875]},
    "CH_UPDO_WAVY_GIRL_04":
    {"front": [Vector2(-59, -43), 0.925], "back": [Vector2(-56, -36), 0.875]},
    "CH_UPDO_WAVY_GIRL_05": {"front": [Vector2(-57, -38), 0.875], "back": [Vector2(-58, -36), 0.9]},
    "CH_UPDO_WAVY_GIRL_06":
    {"front": [Vector2(-54, -32), 0.825], "back": [Vector2(-53, -29), 0.825]},
    "CH_UPDO_WAVY_GIRL_07": {"front": [Vector2(-61, -41), 0.925], "back": [Vector2(-58, -32), 0.9]},
    "CH_UPDO_WAVY_GIRL_08": {"front": [Vector2(-59, -46), 0.925], "back": [Vector2(-51, -38), 0.8]},
    "CH_UPDO_WAVY_GIRL_09":
    {"front": [Vector2(-59, -47), 0.925], "back": [Vector2(-53, -38), 0.825]},
    "CH_UPDO_WAVY_GIRL_10":
    {"front": [Vector2(-54, -32), 0.825], "back": [Vector2(-55, -31), 0.85]},
    "CH_UPDO_CURLY_BOY_01": {"front": [Vector2(-54, -35), 0.85], "back": [Vector2(-58, -40), 0.9]},
    "CH_UPDO_CURLY_BOY_02": {"front": [Vector2(-53, -33), 0.825], "back": [Vector2(-58, -34), 0.9]},
    "CH_UPDO_CURLY_BOY_03":
    {"front": [Vector2(-53, -33), 0.825], "back": [Vector2(-55, -36), 0.85]},
    "CH_UPDO_CURLY_GIRL_01":
    {"front": [Vector2(-52, -35), 0.825], "back": [Vector2(-54, -37), 0.825]},
    "CH_UPDO_CURLY_GIRL_02": {"front": [Vector2(-61, -46), 0.95], "back": [Vector2(-58, -35), 0.9]},
    "CH_UPDO_CURLY_GIRL_03":
    {"front": [Vector2(-54, -36), 0.85], "back": [Vector2(-54, -31), 0.85]},
    "CH_UPDO_CURLY_GIRL_04":
    {"front": [Vector2(-53, -34), 0.825], "back": [Vector2(-58, -38), 0.9]},
    "CH_UPDO_CURLY_GIRL_05":
    {"front": [Vector2(-55, -36), 0.85], "back": [Vector2(-53, -33), 0.825]},
    "CH_UPDO_CURLY_GIRL_06":
    {"front": [Vector2(-53, -34), 0.825], "back": [Vector2(-58, -42), 0.9]},
    "CH_UPDO_CURLY_GIRL_07":
    {"front": [Vector2(-53, -31), 0.825], "back": [Vector2(-54, -31), 0.85]},
    "CH_UPDO_CURLY_GIRL_08": {"front": [Vector2(-51, -36), 0.8], "back": [Vector2(-51, -32), 0.8]},
    "CH_UPDO_CURLY_GIRL_09":
    {"front": [Vector2(-55, -37), 0.85], "back": [Vector2(-54, -35), 0.85]},
    "CH_UPDO_CURLY_GIRL_10":
    {"front": [Vector2(-53, -36), 0.825], "back": [Vector2(-54, -32), 0.85]},
    "CH_UPDO_AFRO_BOY_01": {"front": [Vector2(-51, -34), 0.8], "back": [Vector2(-58, -40), 0.9]},
    "CH_UPDO_AFRO_BOY_02": {"front": [Vector2(-52, -35), 0.825], "back": [Vector2(-58, -35), 0.9]},
    "CH_UPDO_AFRO_BOY_03": {"front": [Vector2(-51, -34), 0.8], "back": [Vector2(-53, -36), 0.825]},
    "CH_UPDO_AFRO_GIRL_01": {"front": [Vector2(-51, -32), 0.8], "back": [Vector2(-55, -36), 0.85]},
    "CH_UPDO_AFRO_GIRL_02":
    {"front": [Vector2(-59, -39), 0.875], "back": [Vector2(-54, -34), 0.85]},
    "CH_UPDO_AFRO_GIRL_03": {"front": [Vector2(-59, -41), 0.925], "back": [Vector2(-58, -40), 0.9]},
    "CH_UPDO_AFRO_GIRL_04":
    {"front": [Vector2(-60, -43), 0.95], "back": [Vector2(-59, -42), 0.925]},
    "CH_UPDO_AFRO_GIRL_05":
    {"front": [Vector2(-58, -40), 0.875], "back": [Vector2(-56, -35), 0.875]},
    "CH_UPDO_AFRO_GIRL_06": {"front": [Vector2(-54, -38), 0.85], "back": [Vector2(-54, -38), 0.85]},
    "CH_UPDO_AFRO_GIRL_07": {"front": [Vector2(-51, -33), 0.8], "back": [Vector2(-59, -32), 0.925]},
    "CH_UPDO_AFRO_GIRL_08": {"front": [Vector2(-50, -35), 0.8], "back": [Vector2(-54, -37), 0.825]},
    "CH_UPDO_AFRO_GIRL_09": {"front": [Vector2(-51, -36), 0.8], "back": [Vector2(-56, -44), 0.875]},
    "CH_UPDO_AFRO_GIRL_10":
    {"front": [Vector2(-51, -38), 0.825], "back": [Vector2(-54, -36), 0.825]},
}


static func apply(sprite: Sprite2D, id: String, view: String) -> void:
    if not FIT.has(id):
        return
    var data: Array = FIT[id][view]
    sprite.position = data[0]
    sprite.scale = Vector2.ONE * float(data[1])
    sprite.centered = false
    sprite.region_enabled = false
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
