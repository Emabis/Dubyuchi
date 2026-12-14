extends Node2D
## Existing hospital Infant assembly, isolated from birth/save/gameplay logic.
const FaceMarkings = preload("res://scripts/appearance/face_markings.gd")
const SLEEP = "INFANT_CRIB_SLEEP"
const AWAKE = "INFANT_CRIB_AWAKE_LYING"
var state := SLEEP
var baby: Node2D
var fixture: Node2D


func setup(item: Node2D):
    fixture = item
    # Instantiate off-tree: Hospital._ready() must never run or create a life.
    var hospital = load("res://scenes/hospital_scene.tscn").instantiate()
    baby = hospital.get_node("BabyContainer").duplicate()
    hospital.free()
    baby.name = "ExistingInfant"
    add_child(baby)
    # The hospital uses a UI presentation scale. This crib uses a fixed world
    # presentation of the original 160x130 layers, never a scaled Toddler.
    baby.scale = Vector2.ONE * 2
    baby.position = Vector2(0, -62) * fixture.world_factor
    var skin = str(GlobalData.current_baby_skin)
    var blanket = str(GlobalData.current_blanket_color)
    if not ResourceLoader.exists("res://assets/babies/blankets/blanket_" + blanket + ".png"):
        blanket = "blue"
    set_character(GlobalData.get_current_character(), skin)
    baby.get_node("BlanketSprite").texture = load(
        "res://assets/babies/blankets/blanket_" + blanket + ".png"
    )
    var source: Sprite2D = fixture.sprites[0]
    # Exact front rail/post crops, with open gaps so the existing swaddled body
    # remains visible inside. Do not occlude with an opaque half-crib rectangle.
    var rectangles = [
        Rect2(3, 57, 12, 48), Rect2(84, 57, 12, 48), Rect2(12, 57, 72, 12), Rect2(12, 93, 72, 9)
    ]
    for x in [16, 28, 40, 52, 64, 76]:
        rectangles.append(Rect2(x, 69, 4, 24))
    for rect in rectangles:
        var front = Sprite2D.new()
        front.name = "SuppliedFrontRail"
        front.centered = false
        var atlas: AtlasTexture = source.texture.duplicate()
        atlas.region = Rect2(atlas.region.position + rect.position, rect.size)
        front.texture = atlas
        front.position = source.position + rect.position * fixture.world_factor
        front.scale = source.scale
        front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        add_child(front)
    set_state(SLEEP)


func set_character(data: Resource, legacy_skin: String) -> void:
    FaceMarkings.apply_swaddle(baby.get_node("HeadSprite"), data, legacy_skin)


func set_state(value: String):
    assert(value in [SLEEP, AWAKE])
    state = value
    # Both states retain the supplied lying face and swaddle. No invented
    # standing/crawling poses or replacement Infant artwork.
    set_meta("interaction_state", state)
