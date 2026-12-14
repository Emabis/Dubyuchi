extends RefCounted


## Future ages resolve the same local points, but have no unapproved poses.
static func get_profile(item: Node2D, age: String) -> Dictionary:
    var available = (
        age in item.definition.test_ages
        and item.definition.bathroom_action not in ["static", "stool"]
    )
    return {
        "available": available,
        "entry": "StandPoint",
        "exit": "ExitPoint",
        "use": "ToddlerUsePoint" if age == "toddler" else "ChildUsePoint",
        "pose_age": age,
        "world_scale": item.world_factor,
        "status": "preview" if available else "unsupported_age_or_static"
    }
