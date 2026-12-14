extends Node
## BATH_CABINET_01 only. Uses the approved closed/open cabinet artwork.
## The fixture keeps its original placement, footprint and interaction anchors.
const ART = preload("res://assets/furniture/bathroom/approved_cabinet_sheet.png")
const CUTOUT = preload("res://scripts/furniture/bathroom/approved_cabinet_cutout.gdshader")
const CLOSED_REGION := Rect2(153, 209, 428, 746)
const OPEN_REGION := Rect2(821, 209, 430, 746)
const NATIVE_SIZE := Vector2(42, 74)
const NATIVE_ORIGIN := Vector2(-21, -72)
var fixture: Node2D
var source: Sprite2D
var target := 0.0
var amount := 0.0
var observed: Array = ["CLOSED"]
var shown_open := false


func setup(item: Node2D) -> void:
    fixture = item
    source = fixture.sprites[0]
    var material := ShaderMaterial.new()
    material.shader = CUTOUT
    material.set_shader_parameter("native_size", NATIVE_SIZE)
    source.material = material
    source.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _show_state(false)


func set_open(value: bool) -> void:
    target = 1.0 if value else 0.0
    observed.append("OPENING" if value else "CLOSING")


func _process(dt: float) -> void:
    if amount == target:
        return
    amount = move_toward(amount, target, dt * 2.0)
    var next_open := amount > 0.5
    if next_open != shown_open:
        _show_state(next_open)
    if amount == target:
        observed.append("OPEN" if target > 0.0 else "CLOSED")


func _show_state(opened: bool) -> void:
    shown_open = opened
    var region := OPEN_REGION if opened else CLOSED_REGION
    var atlas := AtlasTexture.new()
    atlas.atlas = ART
    atlas.region = region
    atlas.filter_clip = true
    source.texture = atlas
    source.position = NATIVE_ORIGIN * fixture.world_factor
    source.scale = NATIVE_SIZE / region.size * fixture.world_factor
    source.material.set_shader_parameter("source_origin", region.position)
    source.material.set_shader_parameter("source_size", region.size)
    fixture.object_state = 1 if opened else 0
