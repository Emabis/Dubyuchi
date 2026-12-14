extends Node2D
## Pop-up artwork only. The complete world toy keeps xylophone_art.gd.
const NAMES := ["RedBar", "OrangeBar", "YellowBar", "GreenBar", "BlueBar", "PurpleBar"]
const TEXTURES := [
    preload("res://assets/toys/xylophone/bars/RedBar.png"),
    preload("res://assets/toys/xylophone/bars/OrangeBar.png"),
    preload("res://assets/toys/xylophone/bars/YellowBar.png"),
    preload("res://assets/toys/xylophone/bars/GreenBar.png"),
    preload("res://assets/toys/xylophone/bars/BlueBar.png"),
    preload("res://assets/toys/xylophone/bars/PurpleBar.png"),
]
var bars: Array[Sprite2D] = []
var _images: Array[Image] = []
var _tweens: Array[Tween] = []


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    for i in range(6):
        var bar := Sprite2D.new()
        bar.name = NAMES[i]
        bar.texture = TEXTURES[i]
        bar.position = Vector2(i * 124, 0)
        bar.scale = Vector2(4, 4)
        add_child(bar)
        bars.append(bar)
        _images.append(TEXTURES[i].get_image())
        _tweens.append(null)


func bar_at(local_point: Vector2) -> int:
    for i in range(6):
        var bar := bars[i]
        var pixel := (
            (local_point - bar.position) / bar.scale
            - bar.offset
            + Vector2(_images[i].get_size()) / 2
        )
        var point := Vector2i(floori(pixel.x), floori(pixel.y))
        if (
            Rect2i(Vector2i.ZERO, _images[i].get_size()).has_point(point)
            and _images[i].get_pixelv(point).a > 0.5
        ):
            return i
    return -1


func strike(index: int) -> void:
    if is_instance_valid(_tweens[index]):
        _tweens[index].kill()
    bars[index].offset = Vector2(0, 1.0)
    _tweens[index] = create_tween()
    (
        _tweens[index]
        . tween_property(bars[index], "offset", Vector2.ZERO, 0.16)
        . set_trans(Tween.TRANS_QUAD)
        . set_ease(Tween.EASE_OUT)
    )
