extends RefCounted
## Front offsets retained from round 1. Back caps fit the actual Child skull.
## back_size/top normalize existing back pixels; no source artwork is replaced.
const OFFSETS := {
    "CH_SHORT_STRAIGHT_01":
    {
        "front_offset": Vector2(8, 0),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(57, 51),
        "back_top": -6
    },
    "CH_SHORT_STRAIGHT_02":
    {
        "front_offset": Vector2(-7, 1),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(58, 51),
        "back_top": -6
    },
    "CH_SHORT_STRAIGHT_03":
    {
        "front_offset": Vector2(-2, 2),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(59, 51),
        "back_top": -6
    },
    "CH_SHORT_STRAIGHT_04":
    {
        "front_offset": Vector2(-10, 5),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(61, 52),
        "back_top": -7
    },
    "CH_SHORT_STRAIGHT_05":
    {
        "front_offset": Vector2(6, 6),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(59, 52),
        "back_top": -7
    },
    "CH_SHORT_STRAIGHT_06":
    {
        "front_offset": Vector2(10, 4),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(66, 54),
        "back_top": -9
    },
    "CH_SHORT_STRAIGHT_07":
    {
        "front_offset": Vector2(0, 4),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(60, 53),
        "back_top": -8
    },
    "CH_SHORT_STRAIGHT_08":
    {
        "front_offset": Vector2(0, -4),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(59, 52),
        "back_top": -7
    },
    "CH_SHORT_STRAIGHT_09":
    {
        "front_offset": Vector2(0, -8),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(59, 52),
        "back_top": -7
    },
    "CH_SHORT_STRAIGHT_10":
    {
        "front_offset": Vector2(0, -1),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(58, 51),
        "back_top": -6
    },
    "CH_SHORT_WAVY_01":
    {
        "front_offset": Vector2(7, 1),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(60, 52),
        "back_top": -7
    },
    "CH_SHORT_WAVY_02":
    {
        "front_offset": Vector2(-7, 2),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(60, 53),
        "back_top": -8
    },
    "CH_SHORT_WAVY_03":
    {
        "front_offset": Vector2(2, 4),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(69, 53),
        "back_top": -8
    },
    "CH_SHORT_WAVY_04":
    {
        "front_offset": Vector2(-2, 8),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(67, 54),
        "back_top": -9
    },
    "CH_SHORT_WAVY_05":
    {
        "front_offset": Vector2(4, 6),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(63, 54),
        "back_top": -9
    },
    "CH_SHORT_WAVY_06":
    {
        "front_offset": Vector2(4, 5),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(67, 54),
        "back_top": -9
    },
    "CH_SHORT_WAVY_07":
    {
        "front_offset": Vector2(-1, 3),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(64, 54),
        "back_top": -9
    },
    "CH_SHORT_WAVY_08":
    {
        "front_offset": Vector2(-1, -4),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(66, 53),
        "back_top": -8
    },
    "CH_SHORT_WAVY_09":
    {
        "front_offset": Vector2(1, -7),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(64, 53),
        "back_top": -8
    },
    "CH_SHORT_WAVY_10":
    {
        "front_offset": Vector2(-1, -2),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(68, 53),
        "back_top": -8
    },
    "CH_SHORT_AFRO_01":
    {
        "front_offset": Vector2(0, 0),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(63, 55),
        "back_top": -10
    },
    "CH_SHORT_AFRO_02":
    {
        "front_offset": Vector2(0, 3),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(64, 55),
        "back_top": -10
    },
    "CH_SHORT_AFRO_03":
    {
        "front_offset": Vector2(-1, 1),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(65, 57),
        "back_top": -12
    },
    "CH_SHORT_AFRO_04":
    {
        "front_offset": Vector2(11, 7),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(63, 54),
        "back_top": -9
    },
    "CH_SHORT_AFRO_05":
    {
        "front_offset": Vector2(6, 1),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(67, 56),
        "back_top": -11
    },
    "CH_SHORT_AFRO_06":
    {
        "front_offset": Vector2(0, 4),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(74, 58),
        "back_top": -13
    },
    "CH_SHORT_AFRO_07":
    {
        "front_offset": Vector2(0, 3),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(64, 56),
        "back_top": -11
    },
    "CH_SHORT_AFRO_08":
    {
        "front_offset": Vector2(0, -5),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(65, 55),
        "back_top": -10
    },
    "CH_SHORT_AFRO_09":
    {
        "front_offset": Vector2(0, -7),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(66, 55),
        "back_top": -10
    },
    "CH_SHORT_AFRO_10":
    {
        "front_offset": Vector2(0, -1),
        "back_offset": Vector2.ZERO,
        "back_size": Vector2i(64, 56),
        "back_top": -11
    },
}
