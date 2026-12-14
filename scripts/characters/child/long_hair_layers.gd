extends RefCounted


## Restore the approved continuous Long texture above the room, behind the body.
static func mount(actor: Node2D, front: Sprite2D) -> Sprite2D:
    var under: Sprite2D = actor.get_node_or_null("LongHairBehindBody")
    if under == null:
        under = Sprite2D.new()
        under.name = "LongHairBehindBody"
        under.centered = false
        under.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        actor.add_child(under)
        actor.move_child(under, 0)
    under.z_index = 0
    under.texture = front.texture
    under.transform = actor.global_transform.affine_inverse() * front.global_transform
    under.visible = front.visible
    var head: Sprite2D = actor.get("parts")["Head"]
    var skull: Rect2i = head.texture.get_image().get_used_rect()
    var neck_at: Vector2 = head.to_global(Vector2(skull.position.x, skull.end.y))
    var split: int = roundi(front.to_local(neck_at).y)
    front.region_enabled = true
    front.region_rect = Rect2(0, 0, front.texture.get_width(), split)
    return under
