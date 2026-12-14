extends RefCounted
## Tiny palette-indexed pixels. The same design follows the fitted jewelry socket.
const FINISHES := {
    "gold": ["805022", "c98d42", "ffe4a3", "fff3bd", "fff8dd"],
    "silver": ["4c526b", "9ba9ba", "e6ecf5", "cfd7e8", "fbfaff"],
    "rose": ["844653", "c88077", "ffc3a1", "d86f82", "ffb7ae"],
    "teal": ["27515a", "76acb0", "d1ead8", "258881", "8ef5ce"],
    "pearl": ["8a6d7d", "d0bdba", "fff4e7", "fff8ed", "ffffff"],
    "bronze": ["613922", "b77540", "ecc078", "a07053", "f1b67d"],
    "garnet": ["591f43", "a04a63", "efad97", "b42956", "ff8c91"],
    "jade": ["28534a", "629175", "dbe2aa", "55976f", "b8e5a3"],
    "jet": ["282331", "54586b", "adb0bf", "717b9c", "d9e1e7"],
}
# d shadow, m finish, h highlight, a inset, b inset highlight.
const SHAPES := {
    "stud": [".h.", "hmd", ".d."],
    "round": [".h.", "hba", ".d."],
    "moon": [".hd", "hm.", "hma", ".md"],
    "heart": ["h.h", "baa", ".d."],
    "drop": [".h.", ".m.", "baa", ".d."],
    "star": ["..h..", ".hmh.", "hhmmd", ".mdm.", ".d.d."],
    "key": [".hm", ".hd", ".m.", ".md", ".m."],
    "diamond": [".h.", "bad", ".d."],
    "bar": [".h.", ".m.", ".m.", ".d."],
    "leaf": ["..h", ".hb", "mad", "dd."],
    "coin": [".hm.", "hbmd", "mmad", ".dd."],
    "hoop": [".hm.", "h..d", "m..d", ".md."],
    "huggie": ["hm.", "h.d", ".md"],
    "thread": [".h.", ".m.", ".h.", ".m.", ".a.", ".d."],
    "dial": [".hm.", "hbam", "mbad", ".md."],
    "field": [".hm.", "hdad", "mbad", ".md."],
    "digital": ["hmmm", "maab", "dddd"],
    "square": ["hmmd", "hbbd", "maad", "dddd"],
    "sport": [".hm.", "hbad", "aabd", ".md."],
    "oval": [".hm", "hba", "mba", ".md"],
    "signet": [".hm.", "hbbd", ".dd."],
}


static func palette(finish: String) -> Dictionary:
    var colors: Array = FINISHES[finish]
    var result := {}
    for i in 5:
        result["dmhab"[i]] = Color(colors[i])
    return result


static func stamp(image: Image, at: Vector2i, design: String, paint: Dictionary) -> void:
    var rows: Array = SHAPES[design]
    var bounds := Rect2i(Vector2i.ZERO, image.get_size())
    for y in rows.size():
        var row: String = rows[y]
        var start := at.x - floori(row.length() * 0.5)
        for x in row.length():
            var pos := Vector2i(start + x, at.y + y)
            if row[x] != "." and bounds.has_point(pos):
                image.set_pixelv(pos, paint[row[x]])


static func draw(item: Dictionary, width: int, drop: int, back := false) -> Image:
    var paint := palette(item.finish)
    var design: String = item.design
    match item.slot:
        "necklace", "choker":
            return _neck(item.slot, design, width, drop, back, paint)
        "earring":
            var picture := Image.create(7, 7, false, Image.FORMAT_RGBA8)
            stamp(picture, Vector2i(3, 0), "stud" if back else design, paint)
            return picture
        _:
            return _wrist(item.slot, design, width, back, paint)


static func _neck(slot: String, design: String, width: int, depth: int, back: bool, paint: Dictionary) -> Image:
    var drop := mini(2, depth) if back else depth
    var picture := Image.create(width, drop + 8, false, Image.FORMAT_RGBA8)
    var middle := width >> 1
    var last_y := 0
    for x in width:
        var distance := absf(x - middle) / maxf(middle, 1)
        var y := roundi(drop * (1.0 - pow(distance, 1.5)))
        if design == "lace":
            y += (x % 3) >> 1
        if x > 0 and absi(y - last_y) > 1:
            for join in range(mini(last_y, y) + 1, maxi(last_y, y)):
                picture.set_pixel(x, join, paint.m)
        last_y = y
        var highlight := x % 3 == 1
        var tone: Color = paint.h if highlight else paint.m
        if design == "pearls":
            tone = paint.h if x % 2 == 0 else paint.d
        if design == "velvet":
            tone = paint.m if highlight else paint.d
        picture.set_pixel(x, y, tone)
        if design in ["velvet", "lace", "double"] or (design == "pearls" and x % 2 == 0):
            picture.set_pixel(x, y + (2 if design == "double" else 1), paint.d)
    if back:
        picture.set_pixel(middle, drop, paint.h)
    elif design in SHAPES:
        stamp(picture, Vector2i(middle, drop + 1), design, paint)
    return picture


static func _wrist(slot: String, design: String, width: int, back: bool, paint: Dictionary) -> Image:
    if slot == "ring":
        return _ring(design, width, back, paint)
    var picture := Image.create(width, 5, false, Image.FORMAT_RGBA8)
    var middle := width >> 1
    var row := 1 if slot == "watch" else 0
    for x in width:
        var color: Color = paint.h if x % 3 == 1 else paint.m
        if design in ["beads", "pearls", "links", "woven"]:
            color = paint.h if x % 2 == 0 else paint.d
        picture.set_pixel(x, row, color)
        if design in ["double", "cuff", "woven"] and (design != "woven" or x % 2 == 1):
            picture.set_pixel(x, row + 1, paint.d)
    if slot == "watch":
        if back:
            picture.set_pixel(middle, row, paint.h)
        else:
            stamp(picture, Vector2i(middle, 0), design, paint)
    elif design == "charm":
        picture.set_pixel(middle, 1, paint.b)
        picture.set_pixel(middle, 2, paint.d)
    return picture


static func _ring(design: String, width: int, back: bool, paint: Dictionary) -> Image:
    # Keep the stone on the band and within the small hand silhouette.
    var picture := Image.create(width, 2, false, Image.FORMAT_RGBA8)
    var center := width >> 1
    for x in width:
        picture.set_pixel(x, 0, paint.h if x == center else paint.m)
        if design == "double":
            picture.set_pixel(x, 1, paint.d if x % 2 == 0 else paint.h)
    if back:
        return picture
    match design:
        "signet":
            picture.set_pixel(center, 0, paint.b)
            picture.set_pixel(center - 1, 0, paint.h)
        "diamond", "round":
            picture.set_pixel(center, 0, paint.b)
            picture.set_pixel(center, 1, paint.a)
        "leaf":
            picture.set_pixel(center, 0, paint.b)
            picture.set_pixel(center - 1, 1, paint.a)
    return picture
