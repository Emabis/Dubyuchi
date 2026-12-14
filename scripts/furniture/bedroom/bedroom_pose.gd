extends "res://scripts/furniture/interactions/child_pose_adapter.gd"
## Bedroom interaction poses only; original gait, face, clothing and arm sprites stay intact.
var chair_pose: RefCounted


func pose(name: String, t: float, dt: float = 0.0):
    if chair_pose:
        chair_pose.reset()
    if name == "bedroom_sit":
        super.pose("idle", 0, dt)
        if not chair_pose:
            chair_pose = preload("res://scripts/furniture/bedroom/chair_seated_pose.gd").new(
                actor, motor.leg_stack
            )
        chair_pose.show_pose(t)
    elif name == "desk_sit":
        super.pose("idle", 0, dt)
        if t > 0.33:
            motor.leg_stack.apply("WALK", 1 if t < 0.66 else 2)
        if t > 0.66:
            motor.leg_stack.apply("JUMP", 0, "AIR")
        if name == "desk_sit":
            motor._hair.set_back_view(true)
    # Hands are in front of the back-facing body; their complete silhouettes
    # remain attached and the desk can occlude them naturally.
    else:
        super.pose(name, t, dt)


func finish():
    if chair_pose:
        chair_pose.dispose()
        chair_pose = null
    super.finish()
