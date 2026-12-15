extends Marker2D
## Optional socket on an existing scene. Supply the local contact point and art offsets.
@export_enum("Crib", "Bed", "Blanket", "High chair", "Changing table", "Stroller", "Playpen") var kind := "Crib"
@export var pose := "supine"
@export var facing := "front"
@export var pixel_offset := Vector2.ZERO
@export var foreground_z := 1

func origin_for(contact_from_origin: Vector2, pixel_scale: Vector2) -> Vector2:
    return to_global((pixel_offset - contact_from_origin) * pixel_scale)
