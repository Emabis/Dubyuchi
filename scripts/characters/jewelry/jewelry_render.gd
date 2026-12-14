extends RefCounted

const Catalog = preload("./jewelry_catalog.gd")
const Artwork = preload("./jewelry_art.gd")
const Fit = preload("./jewelry_fit.gd")
const KidArt = preload("./kid_jewelry_art.gd")
const GRID := Rect2i(-92, -182, 184, 246)
const WRIST_SLOTS := ["bracelet", "watch"]
static var _face_images := {}


func texture_for(sprite: Node2D) -> Texture2D:
    return Fit.frame(sprite) if sprite is AnimatedSprite2D else sprite.texture


func empty_image() -> Image:
    return Image.create(GRID.size.x, GRID.size.y, false, Image.FORMAT_RGBA8)


func project(actor: Node2D, sprite: Node2D, result: Image, silhouette := true, include_hidden := false) -> void:
    if not is_instance_valid(sprite) or (not include_hidden and not sprite.is_visible_in_tree()):
        return
    var texture := texture_for(sprite)
    if texture == null:
        return
    var source := Fit.image(texture)
    var size := Vector2(source.get_size())
    var rect := Rect2(sprite.offset - (size * 0.5 if sprite.centered else Vector2.ZERO), size)
    if sprite is Sprite2D:
        rect = sprite.get_rect()
    var transform := actor.global_transform.affine_inverse() * sprite.global_transform
    var inverse := transform.affine_inverse()
    var area := (transform * rect).grow(1.0)
    var start := Vector2i(area.position.floor())
    var end := Vector2i(area.end.ceil())
    var pixels := Rect2i(start, end - start).intersection(GRID)
    for y in range(pixels.position.y, pixels.end.y):
        for x in range(pixels.position.x, pixels.end.x):
            var uv := (inverse * Vector2(x + 0.5, y + 0.5) - rect.position) / rect.size
            if uv.x < 0.0 or uv.x >= 1.0 or uv.y < 0.0 or uv.y >= 1.0:
                continue
            var at := Vector2i(uv * size)
            if sprite.flip_h:
                at.x = source.get_width() - 1 - at.x
            if sprite.flip_v:
                at.y = source.get_height() - 1 - at.y
            var pixel := source.get_pixelv(at)
            if pixel.a8 > 0:
                result.set_pixelv(Vector2i(x, y) - GRID.position, Color(1, 1, 1, pixel.a) if silhouette else pixel)


func hair_mask(actor: Node2D, stage: String) -> Image:
    var result := empty_image()
    if stage == "swaddle":
        return result
    var foreground: Array = []
    if stage == "toddler":
        foreground = [actor.human_hair_front, actor.elf_hair_front, actor.human_hair_back_view, actor.elf_hair_back_view,
            actor.human_hair_tie_front, actor.elf_hair_tie_front, actor.human_hair_tie_back_view, actor.elf_hair_tie_back_view]
    else:
        var hair := actor.get_node("ChildHair" if stage == "child" else "AgeHair")
        foreground = [hair.front, hair.back]
        foreground.append_array(actor.horns)
        foreground.append_array(actor.find_children("UpdoFastening_*", "Sprite2D", true, false))
    var hats := actor.get_node("ApprovedHats")
    foreground.append_array([hats.hat_sprite, hats.foreground_sprite, hats.back_sprite])
    for sprite: Node2D in foreground:
        project(actor, sprite, result)
    if stage == "toddler" and actor.is_hood_up():
        project(actor, actor.hood_front, result)
        project(actor, actor.hood_back, result)
    return result


func ear_mounts(actor: Node2D, stage: String, hair: Image, head: Image) -> Array:
    var result: Array = []
    if stage == "toddler" and actor.is_hood_up():
        return [{"point":null, "visible":{}}, {"point":null, "visible":{}}]
    var toddler := stage == "toddler"
    var integrated: bool = toddler and actor.elf_head.visible
    var separate_elf: bool = toddler and actor.independent_ears and actor.ear_type == "ELF"
    for i in 2:
        var ear := empty_image()
        var nominal: Vector2
        if integrated:
            var sprite: Sprite2D = actor.elf_head
            var top_left := sprite.get_rect().position + Vector2(0 if i == 0 else 34, 27)
            var first := actor.to_local(sprite.to_global(top_left)) - Vector2(GRID.position)
            var end := actor.to_local(sprite.to_global(top_left + Vector2(9, 11))) - Vector2(GRID.position)
            var box := Rect2i(Vector2i(first.round()), Vector2i((end - first).round()))
            ear.blit_rect(head, box, box.position)
            var pixel := Vector2(5, 34) if i == 0 else Vector2(37, 34)
            nominal = actor.to_local(sprite.to_global(sprite.get_rect().position + pixel)) - Vector2(GRID.position)
        else:
            var sprite: Sprite2D
            if separate_elf:
                sprite = actor.ear_appearance.ears[i]
            elif toddler:
                sprite = [actor.ear_left, actor.ear_right][i]
            else:
                sprite = actor.ears[i]
            if not sprite.is_visible_in_tree() or sprite.texture == null:
                result.append({"point":null, "visible":{}})
                continue
            project(actor, sprite, ear)
            nominal = actor.to_local(Fit.lobe(sprite)) - Vector2(GRID.position)
        var extent := ear.get_used_rect()
        var visible := {}
        for y in range(extent.position.y, extent.end.y):
            for x in range(extent.position.x, extent.end.x):
                var pixel := Vector2i(x, y)
                if ear.get_pixelv(pixel).a8 < 180 or hair.get_pixelv(pixel).a8 > 0:
                    continue
                if not integrated and head.get_pixelv(pixel).a8 > 0:
                    continue
                visible[pixel] = true
        var picked: Variant = null
        var distance := INF
        for pixel: Vector2i in visible:
            var delta := (Vector2(pixel) - nominal).abs()
            if delta.x > (1.75 if toddler else 2.5) or delta.y > (1.5 if toddler else 2.5):
                continue
            var touches := 0
            for near: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
                if visible.has(pixel + near):
                    touches += 1
            if touches == 0:
                continue
            var score := delta.x * delta.x + delta.y * delta.y * 1.2
            if score < distance:
                distance = score
                picked = pixel
        result.append({"point": picked, "visible": visible})
    return result


func earring_layer(ink: Image, i: int, mount: Dictionary, hair: Image, small: bool) -> Image:
    var overlay := empty_image()
    if mount.point == null:
        return overlay
    var picture := ink.duplicate() as Image
    if i == 1:
        picture.flip_x()
    var point: Vector2i = mount.point
    var origin := point - Vector2i(picture.get_width() >> 1, 0 if small else 1)
    var unblocked := {}
    var frontier: Array[Vector2i] = []
    var painted := 0
    for y in picture.get_height():
        for x in picture.get_width():
            var at := origin + Vector2i(x, y)
            var pixel := picture.get_pixel(x, y)
            if pixel.a8 == 0:
                continue
            painted += 1
            if not Rect2i(Vector2i.ZERO, GRID.size).has_point(at) or hair.get_pixelv(at).a8 > 0:
                continue
            unblocked[at] = pixel
            # A visible fastener at the real lobe is required for any lower decoration.
            if y <= 1 and mount.visible.has(at):
                frontier.append(at)
    var exposed := 0
    while not frontier.is_empty():
        var at: Vector2i = frontier.pop_back()
        if not unblocked.has(at):
            continue
        overlay.set_pixelv(at, unblocked[at])
        unblocked.erase(at)
        exposed += 1
        for dy in range(-1, 2):
            for dx in range(-1, 2):
                var neighbor := at + Vector2i(dx, dy)
                if unblocked.has(neighbor):
                    frontier.append(neighbor)
    # Dark hooks or isolated highlights should never read as a loose pixel in the hair.
    if exposed < mini(2, painted) or exposed * 2 < painted:
        overlay.fill(Color.TRANSPARENT)
    return overlay


func wrist_geometry(actor: Node2D, stage: String) -> Dictionary:
    if stage == "toddler":
        # The toddler's idle art has a single body sheet. Both forearms turn
        # into the palm one pixel below their old hand sockets.
        var body: AnimatedSprite2D = actor.toddler_body_animation
        var anchors := Fit.toddler_points(actor)
        var left := Vector2i((actor.to_local(body.to_global(anchors.watch)) - Vector2(GRID.position)).round())
        var right := Vector2i((actor.to_local(body.to_global(anchors.bracelet)) - Vector2(GRID.position)).round())
        return {"L": [left.x - 1, left.y + 1, 4, 17], "R": [right.x - 2, right.y + 1, 4, 17]}
    var fitted := {}
    for side: String in ["L", "R"]:
        var arm := empty_image()
        var hand := empty_image()
        project(actor, actor.parts["LowerArm" + side], arm, true, true)
        project(actor, actor.parts["Hand" + side], hand, true, true)
        var forearm := arm.get_used_rect()
        var seam := mini(forearm.end.y, hand.get_used_rect().position.y)
        var left := forearm.end.x
        var right := forearm.position.x
        for x in range(forearm.position.x, forearm.end.x):
            if arm.get_pixel(x, seam - 1).a8 > 0:
                left = mini(left, x)
                right = maxi(right, x + 1)
        if right <= left:
            continue
        fitted[side] = [left, seam, right - left, 7 if side == "L" else 8]
    return fitted


func wrist_ink(stage: String, slot: String, item: Array, width: int, back: bool) -> Image:
    var small := stage in ["toddler", "child"]
    var art := KidArt.draw(slot, item, stage == "toddler", width, back) if small else Artwork.draw(Catalog.item(item[0]), width, 0, back)
    var paint := KidArt.palette(item[2]) if small else Artwork.palette(item[2])
    var row := 1 if slot == "watch" or small else 0
    if slot == "watch" and stage == "toddler" and not back:
        row = 2
    for x in width:
        if art.get_pixel(x, row).a8 == 0:
            art.set_pixel(x, row, paint.d if x == 0 or x == width - 1 else paint.m)
    var used := art.get_used_rect()
    return art.get_region(Rect2i(0, used.position.y, width, used.size.y))

func face_layer(stage: String, race: String, selected: Dictionary, hair: Image, head: Image) -> Image:
    var result := empty_image()
    var records: Dictionary = Catalog.face_data().poses[stage][race]
    var origin := head.get_used_rect().position
    var id: String = selected.face
    if selected.get("mask", false):
        var mask_id: String = Catalog.face_data().masks[Catalog.collection(stage)]
        result.blend_rect(_face_piece(records, mask_id, origin, hair, head, false), Rect2i(Vector2i.ZERO, GRID.size), Vector2i.ZERO)
    var front := _face_piece(records, id, origin, hair, head, selected.get("eye", "") == "right")
    result.blend_rect(front, Rect2i(Vector2i.ZERO, GRID.size), Vector2i.ZERO)
    return result


func _face_piece(records: Dictionary, id: String, head_origin: Vector2i, hair: Image, head: Image, flip: bool) -> Image:
    var output := empty_image()
    var variants: Array = records.items[id]
    var choice: Array = variants[1 if flip and variants.size() > 1 else 0]
    var sheet_id: String = choice[0]
    if not _face_images.has(sheet_id):
        var image := Image.new()
        image.load_png_from_buffer(Marshalls.base64_to_raw(Catalog.face_data().images[sheet_id]))
        _face_images[sheet_id] = image
    var source: Image = _face_images[sheet_id]
    var at := head_origin + Vector2i(int(choice[1]), int(choice[2]))
    var patch: bool = Catalog.item(id).kind == "patch"
    var candidate := {}
    for y in source.get_height():
        for x in source.get_width():
            var point := at + Vector2i(x, y)
            if not Rect2i(Vector2i.ZERO, GRID.size).has_point(point):
                continue
            var color := source.get_pixel(x, y)
            if color.a8 == 0:
                continue
            color.a *= 1.0 - hair.get_pixelv(point).a
            if patch and (hair.get_pixelv(point).a8 > 0 or head.get_pixelv(point).a8 == 0):
                continue
            if color.a8 > 0:
                if patch:
                    candidate[point] = color
                else:
                    output.set_pixelv(point, color)
    if patch:
        var eye: Array = records.eyes[0 if flip else 1]
        var run: Array[Vector2i] = [head_origin + Vector2i(int(eye[0]), int(eye[1]))]
        while not run.is_empty():
            var pixel: Vector2i = run.pop_back()
            if not candidate.has(pixel):
                continue
            output.set_pixelv(pixel, candidate[pixel])
            candidate.erase(pixel)
            for y in range(-1, 2):
                for x in range(-1, 2):
                    var nearby := pixel + Vector2i(x, y)
                    if candidate.has(nearby):
                        run.append(nearby)
    return output


func _youth_row(stage: String, slot: String, id: String) -> Array:
    for row: Array in KidArt.catalog(stage, slot):
        if KidArt.key(stage, row[0]) == id:
            return row
    return []


func _draw(stage: String, slot: String, id: String, width: int, drop: int, back: bool) -> Image:
    if stage in ["toddler", "child"]:
        return KidArt.draw(slot, _youth_row(stage, slot, id), stage == "toddler", width, back)
    return Artwork.draw(Catalog.item(id), width, drop, back)


func _wrist(actor: Node2D, stage: String, slot: String, id: String, back: bool,
        fit: Array, sleeves: Array[Dictionary]) -> Image:
    var output := empty_image()
    if fit.is_empty():
        return output
    var side := "R" if (slot == "bracelet") != back else "L"
    var limb := empty_image()
    project(actor, actor.toddler_body_animation if stage == "toddler" else actor.parts["LowerArm" + side], limb)
    var item: Array = _youth_row(stage, slot, id) if stage in ["toddler", "child"] else [id, "", Catalog.item(id).finish]
    var ink := wrist_ink(stage, slot, item, fit[2], back)
    var origin := Vector2i(fit[0], fit[1] - maxi(2, ink.get_height()))
    var shown := 0
    var painted := 0
    var cross_section := 0
    for y in ink.get_height():
        var across := 0
        for x in ink.get_width():
            var color := ink.get_pixel(x, y)
            if color.a8 == 0:
                continue
            painted += 1
            var pixel := origin + Vector2i(x,y)
            if not Rect2i(Vector2i.ZERO, GRID.size).has_point(pixel) or limb.get_pixelv(pixel).a8 == 0:
                continue
            var point := actor.to_global(Vector2(pixel + GRID.position) + Vector2(0.5, 0.5))
            if not _covered(sleeves, point):
                output.set_pixelv(pixel, color)
                shown += 1
                across += 1
        cross_section = maxi(cross_section, across)
    if cross_section < 2 or shown * 2 < painted:
        output.fill(Color.TRANSPARENT)
    return output


func _covered(sources: Array[Dictionary], at: Vector2) -> bool:
    for layer: Dictionary in sources:
        if Fit._opaque(layer, at):
            return true
    return false


func render(actor: Node2D, stage: String, choices: Dictionary, back: bool) -> Dictionary:
    var result := {}
    if choices.is_empty() or stage == "swaddle":
        return result
    var toddler := stage == "toddler"
    var small := stage in ["toddler", "child"]
    var race := ("Elf" if actor.species == "Elf" else "Human") if toddler else (
        "Elf" if actor.ear_type == "ELF" else "Human")
    var need_head := choices.has("earring") or choices.has("necklace") or choices.has("choker") or (choices.has("face") and not back)
    var head: Image
    var hair: Image
    if need_head:
        head = empty_image()
        project(actor, (actor.elf_head if actor.elf_head.visible else actor.human_head) if toddler else actor.parts.Head, head)
        hair = hair_mask(actor, stage)
    if choices.has("face") and not back and head.get_used_rect().has_area():
        result.face = face_layer(stage, race, choices, hair, head)
    if choices.has("earring"):
        var ink := _draw(stage, "earring", choices.earring, 7, 0, back)
        var ears := ear_mounts(actor, stage, hair, head)
        var ears_image := empty_image()
        for i in 2:
            var overlay := earring_layer(ink, i, ears[i], hair, small)
            var used := overlay.get_used_rect()
            if used.has_area():
                ears_image.blend_rect(overlay, used, used.position)
        result.earring = ears_image
    if toddler and not actor.toddler_body_animation.is_visible_in_tree():
        return result
    var garments := Fit.garments(actor, toddler)
    var sleeves: Array[Dictionary] = garments.filter(func(s: Dictionary) -> bool: return s.sleeve)
    if choices.has("watch") or choices.has("bracelet"):
        var widths := wrist_geometry(actor, stage)
        for slot: String in WRIST_SLOTS:
            if not choices.has(slot):
                continue
            var side := "R" if (slot == "bracelet") != back else "L"
            result[slot] = _wrist(actor, stage, slot, choices[slot], back, widths.get(side, []), sleeves)
    var pose := Fit.toddler_points(actor) if toddler else {}
    for slot: String in ["necklace", "choker", "ring"]:
        if not choices.has(slot):
            continue
        var parent: Node2D = actor.toddler_body_animation if toddler else actor.joints.NeckJoint
        var anchor: Vector2
        var width: int
        var drop := 0
        var is_neck := slot != "ring"
        if is_neck:
            anchor = pose.neck if toddler else Fit.foundation_neck(actor)
            width = 15 if toddler else (19 if small else 17)
            drop = 8
            if slot == "choker":
                width = 7 if toddler else (9 if small else 13)
                anchor.y -= 1
                drop = 1
            elif small:
                anchor.y -= 1
        elif toddler:
            anchor = pose.ring
            width = 3
        else:
            parent = actor.joints.WristR
            var wrist := Fit.foundation_wrist(actor, slot)
            anchor = Vector2(wrist.x, wrist.y)
            width = 4 if small else int(wrist.z)
        var origin := Vector2i(actor.to_local(parent.to_global(anchor - Vector2(width >> 1, 0))).floor()) - GRID.position
        var art := _draw(stage, slot, choices[slot], width, drop, back)
        var over := empty_image()
        for y in art.get_height():
            for x in art.get_width():
                var color := art.get_pixel(x, y)
                if color.a8 == 0:
                    continue
                var pixel := origin + Vector2i(x, y)
                if not Rect2i(Vector2i.ZERO, GRID.size).has_point(pixel):
                    continue
                var at := actor.to_global(Vector2(pixel + GRID.position) + Vector2(0.5, 0.5))
                var above := actor.to_global(Vector2(pixel + GRID.position) + Vector2(0.5, -1.5))
                var hidden := false
                for layer in garments:
                    if not (layer.collar if is_neck else layer.sleeve):
                        continue
                    if slot == "necklace" and (layer.mode == "over" or (layer.mode == "split" and (small or Fit._opaque(layer, above)))):
                        continue
                    if Fit._opaque(layer, at):
                        hidden = true
                        break
                if not hidden and (not is_neck or (hair.get_pixelv(pixel).a8 == 0 and head.get_pixelv(pixel).a8 == 0)):
                    over.set_pixelv(pixel, color)
        result[slot] = over
    return result
