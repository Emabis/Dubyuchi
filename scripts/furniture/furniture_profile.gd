extends RefCounted
## Fixed furniture geometry; each age owns contact offsets and motion timing.
const AGES = ["toddler", "child", "teen", "adult", "middle_aged", "elder"]


static func for_age(age: String, kind: String) -> Dictionary:
    var canonical = "adult" if age == "young_adult" else age
    if canonical not in AGES:
        return {"available": false, "reason": "Unknown age"}
    var anchor = str(
        (
            {
                "bed": "SleepPoint",
                "chair": "SitPoint",
                "couch": "SitPoint",
                "desk": "DeskPoint",
                "toilet": "ToiletPoint",
                "sink": "SinkPoint",
                "bath": "BathPoint"
            }
            . get(kind, "UsePoint")
        )
    )
    var result = {
        "age": canonical,
        "available": false,
        "status": "not_in_first_interaction_test",
        "anchor": anchor,
        "offset": Vector2.ZERO,
        "entry_anchor": "StandPoint",
        "exit_anchor": "ExitPoint",
        "timing_scale": 1.0,
        "pose": "",
        "requires_climb": false,
        "requires_stool": false,
        "use_offset": Vector2.ZERO
    }
    if canonical == "child" and kind in ["chair", "bed", "sink", "fridge", "bath"]:
        result.available = true
        result.status = "preview_pending_approval"
        result.pose = "child_" + kind
        result.requires_stool = kind == "sink"
        result.use_offset = {
            "chair": Vector2(0, 13),
            "bed": Vector2(-10, 16),
            "sink": Vector2(0, 14),
            "fridge": Vector2(-20, 53),
            "bath": Vector2(0, 36)
        }[kind]
    if canonical == "toddler":
        result.requires_climb = kind in ["chair", "couch", "bed", "bath"]
        result.requires_stool = kind == "sink"
        result.timing_scale = 1.35
        if kind in ["chair", "bed", "sink", "bath"]:
            result.available = true
            result.status = "preview_pending_approval"
            result.pose = "toddler_" + kind
            result.use_offset = {
                "chair": Vector2(0, 19),
                "bed": Vector2(0, 16),
                "sink": Vector2(0, 14),
                "bath": Vector2(0, 36)
            }[kind]
        if kind == "toilet":
            result.status = "use_existing_approved_potty_architecture"
        if kind in ["fridge", "oven", "treadmill"]:
            result.status = "restricted_pending_gameplay_rules"
    if canonical == "child" and kind == "oven":
        result.status = "restricted_pending_gameplay_rules"
    return result
