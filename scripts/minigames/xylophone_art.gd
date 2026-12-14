extends Node2D
## Exact source pixels, masked by hand-defined toy/bar outlines at runtime.
## UV coordinates stay on the unchanged reference sheet; no replacement art.

const SHEET = preload("res://assets/toys/xylophone/toy_reference_sheet.png")
const ORIGIN := Vector2(10, 510)
const BAR_POINTS := [
    [
        Vector2(19, 55),
        Vector2(64, 13),
        Vector2(68, 11),
        Vector2(76, 12),
        Vector2(85, 17),
        Vector2(86, 26),
        Vector2(41, 74),
        Vector2(34, 76),
        Vector2(19, 68)
    ],
    [
        Vector2(42, 64),
        Vector2(86, 20),
        Vector2(94, 19),
        Vector2(104, 24),
        Vector2(108, 30),
        Vector2(108, 35),
        Vector2(65, 81),
        Vector2(56, 83),
        Vector2(42, 75)
    ],
    [
        Vector2(66, 73),
        Vector2(110, 28),
        Vector2(117, 28),
        Vector2(129, 34),
        Vector2(131, 40),
        Vector2(131, 44),
        Vector2(89, 91),
        Vector2(79, 94),
        Vector2(66, 85)
    ],
    [
        Vector2(89, 83),
        Vector2(133, 37),
        Vector2(140, 38),
        Vector2(152, 44),
        Vector2(154, 51),
        Vector2(154, 55),
        Vector2(114, 102),
        Vector2(103, 104),
        Vector2(89, 95)
    ],
    [
        Vector2(114, 92),
        Vector2(156, 47),
        Vector2(162, 45),
        Vector2(175, 50),
        Vector2(178, 56),
        Vector2(177, 63),
        Vector2(137, 110),
        Vector2(131, 114),
        Vector2(114, 105)
    ],
    [
        Vector2(138, 104),
        Vector2(178, 56),
        Vector2(182, 53),
        Vector2(188, 54),
        Vector2(200, 59),
        Vector2(203, 66),
        Vector2(201, 78),
        Vector2(159, 125),
        Vector2(138, 117)
    ],
]
const BODY_POINTS := [
    Vector2(12, 67),
    Vector2(19, 57),
    Vector2(65, 14),
    Vector2(69, 12),
    Vector2(76, 13),
    Vector2(87, 20),
    Vector2(94, 20),
    Vector2(105, 25),
    Vector2(110, 30),
    Vector2(117, 29),
    Vector2(130, 35),
    Vector2(134, 39),
    Vector2(140, 38),
    Vector2(153, 43),
    Vector2(157, 47),
    Vector2(163, 46),
    Vector2(176, 51),
    Vector2(179, 56),
    Vector2(183, 54),
    Vector2(188, 55),
    Vector2(201, 61),
    Vector2(203, 68),
    Vector2(202, 78),
    Vector2(204, 84),
    Vector2(202, 102),
    Vector2(159, 144),
    Vector2(152, 146),
    Vector2(146, 146),
    Vector2(14, 97),
    Vector2(11, 91),
    Vector2(11, 75)
]
const MALLET_POINTS := [
    Vector2(5, 90),
    Vector2(7, 88),
    Vector2(11, 89),
    Vector2(50, 124),
    Vector2(54, 123),
    Vector2(61, 124),
    Vector2(67, 129),
    Vector2(70, 137),
    Vector2(68, 145),
    Vector2(63, 150),
    Vector2(54, 153),
    Vector2(48, 151),
    Vector2(43, 146),
    Vector2(40, 137),
    Vector2(40, 132),
    Vector2(6, 97),
    Vector2(4, 94)
]
var bars: Array[Polygon2D] = []
var _tweens: Array[Tween] = []


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var body := _piece(PackedVector2Array(BODY_POINTS))
    # The original dark shadow is exposed briefly as a struck bar moves.
    var code := "shader_type canvas_item;\n"
    code += "bool inside(vec2 p, vec2 v[9]) { bool c=false; for(int i=0;i<9;i++){int j=(i+8)%9; if((v[i].y>p.y)!=(v[j].y>p.y)){ if(p.x<(v[j].x-v[i].x)*(p.y-v[i].y)/(v[j].y-v[i].y)+v[i].x)c=!c; }} return c;}\n"
    for i in range(6):
        var coords: PackedStringArray = []
        for point in BAR_POINTS[i]:
            coords.append("vec2(%.1f,%.1f)" % [point.x, point.y])
        code += "const vec2 bar%d[9]=vec2[9](%s);\n" % [i, ",".join(coords)]
    code += "void fragment(){ vec4 pixel=texture(TEXTURE,UV); vec2 p=UV/ TEXTURE_PIXEL_SIZE-vec2(10.0,510.0); if("
    var terms: PackedStringArray = []
    for i in range(6):
        terms.append("inside(p,bar%d)" % i)
    code += "||".join(terms) + ") pixel.rgb=vec3(0.15,0.10,0.065); COLOR=pixel;}"
    var shader := Shader.new()
    shader.code = code
    var material := ShaderMaterial.new()
    material.shader = shader
    body.material = material
    _piece(PackedVector2Array(MALLET_POINTS))
    for i in range(6):
        bars.append(_piece(PackedVector2Array(BAR_POINTS[i])))
        _tweens.append(null)


func _piece(points: PackedVector2Array) -> Polygon2D:
    var piece := Polygon2D.new()
    piece.polygon = points
    var uv := PackedVector2Array()
    for point in points:
        uv.append(point + ORIGIN)
    piece.uv = uv
    piece.texture = SHEET
    add_child(piece)
    return piece


func bar_at(local_point: Vector2) -> int:
    for i in range(5, -1, -1):
        if Geometry2D.is_point_in_polygon(local_point, PackedVector2Array(BAR_POINTS[i])):
            return i
    return -1


func strike(index: int) -> void:
    if is_instance_valid(_tweens[index]):
        _tweens[index].kill()
    bars[index].position = Vector2(0, 0.85)
    _tweens[index] = create_tween()
    (
        _tweens[index]
        . tween_property(bars[index], "position", Vector2.ZERO, 0.16)
        . set_trans(Tween.TRANS_QUAD)
        . set_ease(Tween.EASE_OUT)
    )
