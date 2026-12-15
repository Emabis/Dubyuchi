extends RefCounted
## Read only named pixel layers. Every row is [x, y, sequence] with "." for transparency.
const ROOT := "res://resources/baby_carry/public/"
var sheets := {}

func layer(key: String) -> Image:
    var tokens := key.split("/")
    var name := "shared_" + tokens[1]
    if tokens[0] == "resting_baby":
        name = "rest_" + tokens[1]
    elif tokens[1] == "motion":
        name = "motion_" + tokens[2] + "_" + tokens[3]
    if not sheets.has(name):
        sheets[name] = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"pixels_"+name+".json"))
    var sprite: Dictionary = sheets[name][key]
    var image := Image.create(int(sprite.size[0]), int(sprite.size[1]), false, Image.FORMAT_RGBA8)
    var colors: Array[Color] = []
    for rgba in sprite.palette:
        colors.append(Color(rgba))
    for row in sprite.rows:
        var codes: String = row[2]
        for i in codes.length():
            var index := codes.unicode_at(i) - 65
            if index >= 0:
                image.set_pixel(int(row[0])+i,int(row[1]),colors[index])
    return image
