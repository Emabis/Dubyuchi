extends RefCounted
class_name BlockContactProfiles

# Measured front-face support geometry in native sprite pixels. The shallow
# projected top/right faces are art depth, not extra physical height/width.
# [front face width, distance between matching top and bottom face edges]
const CLASSIC := [[55, 53], [55, 53], [57, 54], [78, 50], [78, 70], [56, 69]]
const BRIGHT := [[57, 55], [57, 54], [57, 54], [80, 51], [80, 71], [58, 68]]
const WOOD := [[59, 56], [59, 56], [61, 56], [81, 53], [76, 68], [96, 39]]
const ABC := [[63, 61], [63, 61], [63, 60], [65, 61], [63, 60], [63, 60]]


static func get_profile(texture: Texture2D) -> Dictionary:
    if texture.has_meta("block_profile"):
        return texture.get_meta("block_profile").duplicate()
    var path := texture.resource_path
    var index := int(path.get_file().get_basename().trim_prefix("piece_")) - 1
    var size := texture.get_size()
    var spec: Array
    var kind := "cube"
    if "/abc/" in path:
        spec = ABC[index] if index < 6 else [roundf(size.x * 0.69), 58]
    elif "/classic/" in path:
        spec = CLASSIC[index]
    elif "/bright/" in path:
        spec = BRIGHT[index]
    else:
        spec = WOOD[index]
    if not "/abc/" in path:
        if index == 3:
            kind = "arch"
        elif index == 4:
            kind = "triangle"
        elif index == 5:
            kind = "beam" if "/wood/" in path else "cylinder"
    return {"width": float(spec[0]), "top": size.y - float(spec[1]), "bottom": size.y, "kind": kind}
