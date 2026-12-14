extends RefCounted
## Updo-only draw-order correction. Never moves or edits the ears or hair.
## Call with false when leaving an Updo to restore the prior style's order.
const PREVIOUS_Z: StringName = &"updo_previous_ear_z"


static func apply(actor: Node2D, enabled: bool) -> void:
    if actor.life_stage != "child":
        return
    for ear: Sprite2D in actor.ears:
        if enabled:
            if not ear.has_meta(PREVIOUS_Z):
                ear.set_meta(PREVIOUS_Z, ear.z_index)
            # The approved base places ears at z=0 behind Head z=1. ChildHair
            # overrides them to z=2 for earlier styles; Updos restore the base order.
            # Opaque side hair occludes roots, while exposed ear tips still draw.
            ear.z_index = actor.parts.Head.z_index - 1
        elif ear.has_meta(PREVIOUS_Z):
            ear.z_index = int(ear.get_meta(PREVIOUS_Z))
            ear.remove_meta(PREVIOUS_Z)
