extends RefCounted
## Each record maps one separately approved drawing, never a resized toddler.
const STAGES := ["child", "teen", "adult", "middle_aged", "elder"]
const SOURCE_STEP := 4
const FLOOR_Y := 594
const DATA := {
    "child":
    {
        "center": 254,
        "left": 148,
        "right": 364,
        "top": 272,
        "head_end": 443,
        "hip": 542,
        "knee": 555,
        "foot": 568,
        "arm_end": 527,
        "elbow": 488,
        "wrist": 511,
        "arm_inner": 210,
        "horn_center": 254,
        "horn_left": Rect2i(132, 225, 72, 86),
        "horn_right": Rect2i(307, 225, 70, 86)
    },
    "teen":
    {
        "center": 650,
        "left": 538,
        "right": 762,
        "top": 170,
        "head_end": 352,
        "hip": 508,
        "knee": 535,
        "foot": 566,
        "arm_end": 486,
        "elbow": 417,
        "wrist": 460,
        "arm_inner": 602,
        "horn_center": 650,
        "horn_left": Rect2i(508, 136, 77, 107),
        "horn_right": Rect2i(722, 136, 73, 107)
    },
    "adult":
    {
        "center": 1048,
        "left": 934,
        "right": 1162,
        "top": 120,
        "head_end": 313,
        "hip": 476,
        "knee": 517,
        "foot": 565,
        "arm_end": 456,
        "elbow": 384,
        "wrist": 430,
        "arm_inner": 994,
        "horn_center": 1048,
        "horn_left": Rect2i(899, 97, 75, 118),
        "horn_right": Rect2i(1136, 97, 64, 118)
    },
    "middle_aged":
    {
        "center": 1454,
        "left": 1342,
        "right": 1566,
        "top": 130,
        "head_end": 314,
        "hip": 494,
        "knee": 529,
        "foot": 566,
        "arm_end": 466,
        "elbow": 391,
        "wrist": 439,
        "arm_inner": 1390,
        "horn_center": 1454,
        "horn_left": Rect2i(1307, 97, 78, 123),
        "horn_right": Rect2i(1545, 97, 66, 123)
    },
    "elder":
    {
        "center": 1864,
        "left": 1752,
        "right": 1976,
        "top": 170,
        "head_end": 353,
        "hip": 513,
        "knee": 538,
        "foot": 566,
        "arm_end": 486,
        "elbow": 420,
        "wrist": 460,
        "arm_inner": 1810,
        "horn_center": 1884,
        "horn_left": Rect2i(1726, 130, 82, 117),
        "horn_right": Rect2i(1967, 131, 75, 116)
    }
}


static func profile(stage: String) -> Dictionary:
    return DATA.get(stage, {}).duplicate(true)
