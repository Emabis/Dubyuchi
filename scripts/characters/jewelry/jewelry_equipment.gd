extends Node2D
## Stores independent equipment choices and refreshes their native-pixel overlays.
signal changed

const Catalog = preload("./jewelry_catalog.gd")
const Renderer = preload("./jewelry_render.gd")

var actor: Node2D
var profile: String
var layers := {}
var _data: Resource
var _selections := {}
var _queued := false
var _hair: Node
var _renderer := Renderer.new()
var _mounts: Array[Node2D] = []
var _pose: Array[Transform2D] = []


static func attach(body: Node2D, kind: String) -> Node:
    var existing := body.get_node_or_null("Jewelry")
    if existing != null:
        return existing
    var gear = load("res://scripts/characters/jewelry/jewelry_equipment.gd").new()
    gear.name = "Jewelry"
    gear.actor = body
    gear.profile = kind
    body.add_child(gear)
    return gear


func stage() -> String:
    return profile if profile in ["swaddle", "toddler"] else actor.life_stage


func _ready() -> void:
    set_process(false)
    if profile == "swaddle":
        return
    for slot: String in Catalog.SLOTS + ["face"]:
        var layer := Sprite2D.new()
        layer.name = "Accessory_" + slot
        layer.centered = false
        layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        layer.z_index = 25
        layer.hide()
        layers[slot] = [layer]
        add_child(layer)
    if profile == "toddler":
        _mounts.assign([actor.head_joint, actor.toddler_body_animation])
        _watch_signal(actor.toddler_body_animation, "frame_changed")
        _watch_signal(actor.toddler_body_animation, "animation_changed")
        _watch_signal(actor.toddler_body_animation, "visibility_changed")
        actor.clothing_equipment.equipment_changed.connect(func(_items): request_refresh())
        actor.hood_state_changed.connect(func(_up): request_refresh())
    else:
        for part: String in ["Head", "Neck", "HandL", "HandR"]:
            _mounts.append(actor.parts[part])
        _hair = actor.get_node_or_null("ChildHair" if stage() == "child" else "AgeHair")
        _watch_signal(actor, "appearance_changed")
        _watch_signal(_hair, "changed")
    _listen_to_clothing.call_deferred()


func _listen_to_clothing() -> void:
    for child_name in ["ApprovedHats", "ChildClothing", "ChildOuterwear", "TeenClothing", "FemaleClothing", "MaleClothing"]:
        _watch_signal(actor.get_node_or_null(child_name), "changed")


func _watch_signal(source: Node, event: String) -> void:
    if source != null and source.has_signal(event) and not source.is_connected(event, request_refresh):
        source.connect(event, request_refresh)


func selections() -> Dictionary:
    return _selections.duplicate()


func bind_character(data: Resource) -> void:
    _data = data
    var saved: Variant = data.metadata.get(Catalog.META, {}) if data != null else {}
    _selections = Catalog.clean(saved, stage())
    refresh()
    changed.emit()


func equip(id: String) -> bool:
    var item := Catalog.item(id)
    if item.get("collection") != Catalog.collection(stage()):
        return false
    var next := selections()
    next[item.slot] = id
    return apply_selection(Catalog.clean(next, stage()))


func unequip(slot: String) -> bool:
    if slot not in Catalog.SLOTS + ["face"]:
        return false
    var next := selections()
    next.erase(slot)
    return apply_selection(Catalog.clean(next, stage()))


func set_eye(side: String) -> bool:
    var next := selections()
    if side == "right":
        next.eye = "right"
    else:
        next.erase("eye")
    return apply_selection(next)


func set_mask(enabled: bool) -> bool:
    var next := selections()
    if enabled:
        next.mask = true
    else:
        next.erase("mask")
    return apply_selection(next)


func apply_selection(choices: Dictionary, persist := true) -> bool:
    if Catalog.clean(choices, stage()) != choices:
        return false
    if _selections == choices:
        return true
    _selections = choices.duplicate()
    if persist and _data != null:
        if _selections.is_empty():
            _data.metadata.erase(Catalog.META)
        else:
            _data.metadata[Catalog.META] = selections()
        _data.emit_changed()
    refresh()
    changed.emit()
    return true


func is_visible_slot(slot: String) -> bool:
    return layers.has(slot) and layers[slot][0].is_visible_in_tree()


func request_refresh() -> void:
    if _queued or _selections.is_empty():
        return
    _queued = true
    refresh.call_deferred()


func _update_pose() -> bool:
    var moved := _pose.is_empty()
    _pose.resize(_mounts.size())
    var inverse := actor.global_transform.affine_inverse()
    for i in _mounts.size():
        var at := inverse * _mounts[i].global_transform
        moved = moved or not _pose[i].is_equal_approx(at)
        _pose[i] = at
    return moved


func _process(_delta: float) -> void:
    if _update_pose():
        request_refresh()


func refresh() -> void:
    _queued = false
    if profile == "swaddle":
        return
    set_process(not _selections.is_empty())
    if not _selections.is_empty():
        _update_pose()
    var back: bool
    if profile == "toddler":
        back = actor._elf_hair_back_view_enabled if actor.species == "Elf" else actor._human_hair_back_view_enabled
    elif is_instance_valid(_hair):
        back = _hair.back_view
    var images := _renderer.render(actor, stage(), _selections, back)
    for slot: String in layers:
        var layer: Sprite2D = layers[slot][0]
        var pixels: Image = images.get(slot)
        var used := pixels.get_used_rect() if pixels != null else Rect2i()
        layer.visible = used.has_area()
        if not layer.visible:
            continue
        layer.position = Vector2(Renderer.GRID.position + used.position)
        var cropped := pixels.get_region(used)
        var current := layer.texture as ImageTexture
        if current != null and current.get_size() == Vector2(used.size):
            current.update(cropped)
        else:
            layer.texture = ImageTexture.create_from_image(cropped)
