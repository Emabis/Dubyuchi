extends "res://scripts/furniture/furniture_fixture.gd"


## Switch only the supplied television layer; stand and collision stay fixed.
func set_object_state(index: int) -> void:
    object_state = clampi(index, 0, 1)
    var cell = definition.tv_frames[object_state]
    var texture = sprites[1].texture.duplicate() as AtlasTexture
    texture.region = Rect2(cell[0], cell[1], cell[2], cell[3])
    sprites[1].texture = texture
