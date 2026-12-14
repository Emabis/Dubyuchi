extends Node2D
## Reusable body selection. Original base remains the default until selected.
signal changed
const Art = preload("res://scripts/characters/body_variants/body_variant_art.gd")
const SkinArt = preload("res://scripts/appearance/skin_art.gd")
@export_enum("Flat", "A", "B", "C", "D", "DD", "F+") var body_size: String = "Flat"
@export var enabled: bool = false
var actor: CharacterBody2D
var back_view := false
var bra: Sprite2D
var shorts: Sprite2D
var fit_anchors: Node2D
var _bound_data: Resource
var _upper_clothing_covers := false
var _lower_clothing_covers := false
var _male_upper_clothing_covers := false
var _male_lower_clothing_covers := false


func _ready() -> void:
    actor = get_parent() as CharacterBody2D
    assert(actor != null and actor.life_stage in Art.STAGES)
    if actor.is_node_ready():
        _bind()
    else:
        actor.ready.connect(_bind, CONNECT_ONE_SHOT)


func _bind() -> void:
    for title in ["BodyBaseBra", "BodyBaseShorts"]:
        var layer = Sprite2D.new()
        layer.name = title
        layer.centered = false
        layer.texture_filter = TEXTURE_FILTER_NEAREST
        actor.rig.add_child(layer)
        layer.position = actor.parts.Torso.position
        layer.z_index = 1
        if title == "BodyBaseBra":
            bra = layer
        else:
            shorts = layer
    fit_anchors = Node2D.new()
    fit_anchors.name = "BodyFitAnchors"
    actor.rig.add_child(fit_anchors)
    actor.appearance_changed.connect(_on_actor_changed)
    var hair = actor.get_node_or_null("AgeHair")
    if hair != null:
        hair.changed.connect(_on_hair_changed)
    _on_actor_changed()


func set_body_size(value: String) -> bool:
    if value not in Art.SIZES:
        return false
    body_size = value
    enabled = true
    _store()
    _refresh()
    return true


func set_enabled(value: bool) -> void:
    enabled = value
    _store()
    _refresh()


func set_back_view(value: bool) -> void:
    back_view = value
    _refresh()


func _on_hair_changed() -> void:
    set_back_view(actor.get_node("AgeHair").back_view)


func get_fit_profile() -> Dictionary:
    if actor == null:
        return {}
    return Art.build(actor.life_stage, body_size).fit.duplicate(true)


func export_body_traits() -> Dictionary:
    return {"body_variant_enabled": enabled, "body_size": body_size}


func import_body_traits(values: Dictionary) -> bool:
    var size_value = str(values.get("body_size", body_size))
    var active = values.get("body_variant_enabled", enabled)
    if size_value not in Art.SIZES or not active is bool:
        return false
    body_size = size_value
    enabled = active
    _store()
    _refresh()
    return true


func set_clothing_coverage(upper: bool, lower: bool) -> void:
    # A later fitted garment can occlude the base bra/shorts independently.
    _upper_clothing_covers = upper
    _lower_clothing_covers = lower
    _refresh()


func set_male_clothing_coverage(upper: bool, lower: bool) -> void:
    _male_upper_clothing_covers = upper
    _male_lower_clothing_covers = lower
    if bra != null:
        bra.visible = enabled and not (_upper_clothing_covers or upper)
        shorts.visible = enabled and actor.life_stage == "teen" and not (_lower_clothing_covers or lower)


func _store() -> void:
    if actor == null or actor.character_data == null:
        return
    var data: Resource = actor.character_data
    for key in export_body_traits():
        data.metadata[key] = export_body_traits()[key]
    data.emit_changed()


func _on_actor_changed() -> void:
    var data: Resource = actor.character_data
    if data != _bound_data:
        _bound_data = data
        enabled = false
        body_size = "Flat"
        if data != null:
            var size_value = str(data.metadata.get("body_size", "Flat"))
            if size_value in Art.SIZES:
                body_size = size_value
            enabled = data.metadata.get("body_variant_enabled", false) == true
    _refresh()


func _refresh() -> void:
    if bra == null:
        return
    var result = Art.build(actor.life_stage, body_size)
    var torso: Texture2D = result.back if back_view or not enabled else result.front
    SkinArt.sprite(actor.parts.Torso, actor.skin_tone, "Torso", false, torso)
    bra.texture = result.bra_back if back_view else result.bra_front
    shorts.texture = result.shorts
    bra.visible = enabled and not (_upper_clothing_covers or _male_upper_clothing_covers)
    shorts.visible = enabled and actor.life_stage == "teen" and not (_lower_clothing_covers or _male_lower_clothing_covers)
    for title in result.fit.anchors:
        var anchor = fit_anchors.get_node_or_null(title)
        if anchor == null:
            anchor = Marker2D.new()
            anchor.name = title
            fit_anchors.add_child(anchor)
        anchor.position = result.fit.anchors[title]
    changed.emit()
