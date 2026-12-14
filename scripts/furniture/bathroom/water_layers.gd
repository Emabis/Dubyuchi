extends Node2D
## Atlas-only animated water and opaque supplied foreground. No asset edits.
var fixture: Node2D
var running := false
var covered := false
var elapsed := 0.0
var age := "child"
var foreground: Sprite2D
var screen: Sprite2D
var last_frame := -1


func setup(item: Node2D):
    fixture = item
    foreground = Sprite2D.new()
    foreground.centered = false
    foreground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    add_child(foreground)
    foreground.hide()
    z_index = 48
    if fixture.definition.kind == "shower":
        screen = Sprite2D.new()
        screen.centered = false
        screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
        var data = fixture.definition.screen
        var atlas = AtlasTexture.new()
        atlas.atlas = load(fixture.ROOT + data.sheet)
        atlas.region = Rect2(data.rect[0], data.rect[1], data.rect[2], data.rect[3])
        screen.texture = atlas
        screen.position = Vector2(data.at[0], data.at[1]) * fixture.world_factor
        screen.scale = Vector2.ONE * fixture.world_factor
        add_child(screen)
    update_frame()


func set_running(value: bool):
    running = value
    last_frame = -1
    update_frame()


func set_covered(value: bool, life_stage: String):
    covered = value
    age = life_stage
    last_frame = -1
    update_frame()


func _process(dt: float):
    elapsed += dt
    if running:
        update_frame()


func update_frame():
    var index = int(elapsed * 5) % 3 if running else 0
    if index == last_frame:
        return
    last_frame = index
    var kind: String = fixture.definition.kind
    var cell = Vector2(96, 96 if kind == "sink" else (144 if kind == "bath" else 192))
    var row = 0 if running else (2 if kind == "sink" else 3)
    var tex = fixture.sprites[0].texture.duplicate()
    tex.region = Rect2(Vector2(index * cell.x, row * cell.y), cell)
    if kind == "shower" and not running:
        tex.atlas = load(fixture.ROOT + "Theme_Sorter_MV/Bathroom_02.png")
        tex.region = Rect2(96, 0, 96, 192)
    elif kind == "shower":
        tex.atlas = load(fixture.ROOT + "Animated_Objects/!$Bathtub2.png")
    fixture.sprites[0].texture = tex
    foreground.visible = covered and kind == "bath"
    if kind == "bath":
        var line = 69.0
        var front = tex.duplicate()
        front.region.position.y += line
        front.region.size.y -= line
        foreground.texture = front
        foreground.position = fixture.sprites[0].position + Vector2(0, line * fixture.world_factor)
        foreground.scale = Vector2.ONE * fixture.world_factor
