extends RefCounted
## Ear-only view of the approved elf atlas. No new body or image copies.
const TYPES := ["HUMAN", "ELF"]
const SkinArt = preload("res://scripts/appearance/skin_art.gd")
var ears: Array[Sprite2D] = []
# Current toddler profile only. Future bases can supply their own regions and
# source transform before first apply; no toddler offsets are assigned to ages.
var atlas_regions: Array[Rect2] = [Rect2(0, 0, 7, 64), Rect2(36, 0, 7, 64)]


func apply(actor: Node, kind: String) -> void:
    if ears.is_empty():
        var source: Sprite2D = actor.elf_head
        var atlas_source := SkinArt.original_texture(source.texture)
        # The existing 43px atlas has 7px ear tips on each side. Keep its
        # exact placement/scale; the shared human head covers their inner joins.
        for index in atlas_regions.size():
            var atlas := AtlasTexture.new()
            atlas.atlas = atlas_source
            atlas.region = atlas_regions[index]
            var ear := Sprite2D.new()
            ear.name = "PointedEarLeft" if index == 0 else "PointedEarRight"
            ear.texture = atlas
            ear.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
            ear.position = (
                source.position
                + (atlas.region.get_center() - source.texture.get_size() / 2.0) * source.scale
            )
            ear.scale = source.scale
            ear.z_index = -1
            source.get_parent().add_child(ear)
            ears.append(ear)
    # Hair still uses its existing family and front/back ordering.
    var head_visible: bool = actor.human_head.visible or actor.elf_head.visible
    actor.human_head.visible = head_visible
    actor.elf_head.visible = false
    actor.ear_left.visible = kind == "HUMAN" and head_visible and not actor._hood_is_up
    actor.ear_right.visible = actor.ear_left.visible
    for ear in ears:
        ear.visible = kind == "ELF" and head_visible and not actor._hood_is_up
        SkinArt.sprite(ear, actor.skin_tone, "Ear", true)


func hide() -> void:
    for ear in ears:
        ear.visible = false
