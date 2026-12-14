extends "res://scripts/furniture/bedroom/bedroom_pose.gd"


## Bathroom-only use of the approved seated contour; no body or gait edits.
func pose(value: String, t: float, dt: float = 0):
    if value == "toilet_sit":
        super.pose("bedroom_sit", t, dt)
    elif value in ["wash", "mirror", "inspect"]:
        super.pose("idle", 0, dt)
        motor._hair.set_back_view(true)
        if value == "wash":
            # Hands are in front of a back-facing body. Occlude them deliberately,
            # instead of rotating sliced forearms into disconnected side fingers.
            for side in ["L", "R"]:
                _hide_part("Hand" + side)
                _hide_part("LowerArm" + side)
                actor.joints["Shoulder" + side].position.y -= roundf((sin(elapsed * 5) + 1) * 0.5)
    else:
        super.pose(value, t, dt)
