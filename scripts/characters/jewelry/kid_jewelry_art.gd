extends RefCounted

const Necklaces = preload("./necklace_patterns.gd")
## Age-exclusive jewelry. Native pixel rows use shadow, main, highlight, accent and accent highlight.
const COLORS := {
    "pond": ["315758", "4e8886", "a9ccc1", "639a68", "cad9a2"],
    "petal": ["714453", "ad6a80", "eeb0a8", "d88978", "f5d3a2"],
    "poppy": ["6e3d43", "b45c55", "ea8f78", "755747", "efd3a8"],
    "cream": ["755850", "b69b7b", "f6e3bd", "d6a75a", "ffe9a8"],
    "sun": ["815b39", "be864b", "f6ca76", "d99a57", "ffe8af"],
    "sky": ["3c5269", "638bb0", "b7d6e0", "74adc6", "dcecf3"],
    "peach": ["7d554b", "d58b70", "f4b38d", "f3c476", "ffe0ac"],
    "violet": ["584460", "937aa5", "d8bdd8", "bf84a5", "edccd2"],
    "leaf": ["4b593e", "7e9357", "c3cf8d", "a5bb68", "e3dba1"],
    "slate": ["3e485b", "617483", "b5c8cf", "e39072", "f0c793"],
    "berry": ["614258", "9a688b", "d69cb2", "bd617b", "f3bcc1"],
    "linen": ["645743", "a38b62", "e0c994", "9a9471", "eee1b6"],
}

# Identifier, displayed name, and finish.
const CHILD := {
    "necklace": Necklaces.CHILD,
    "choker": [
        ["daisy_ribbon", "Daisy Ribbon Choker", "cream"],
        ["denim_tab", "Denim Tab Choker", "sky"],
        ["berry_stitch", "Berry Stitch Choker", "berry"],
        ["leaf_stitch", "Leaf Stitch Ribbon", "leaf"],
        ["sunset_braid", "Sunset Braid Choker", "peach"],
        ["sentinel_cord", "Two-color Play Cord", "slate"],
    ],
    "earring": [
        ["daisy_studs", "Daisy Studs", "cream"],
        ["bumblebee_studs", "Bumblebee Studs", "sun"],
        ["bluebird_studs", "Bluebird Studs", "sky"],
        ["sprout_studs", "Sprout Studs", "leaf"],
        ["scallop_studs", "Scallop Shell Studs", "peach"],
        ["puddle_studs", "Puddle Studs", "pond"],
        ["paper_plane_studs", "Paper Plane Studs", "slate"],
        ["berry_bow", "Berry Bow Studs", "berry"],
        ["lantern_studs", "Little Lantern Studs", "violet"],
        ["clay_tile", "Clay Tile Studs", "poppy"],
        ["tulip_studs", "Tulip Studs", "petal"],
        ["orange_slice", "Orange Slice Studs", "sun"],
    ],
    "bracelet": [
        ["daisy_loop", "Daisy Loop Bracelet", "cream"],
        ["friendship_braid", "Friendship Braid", "violet"],
        ["regatta_band", "Regatta Stripe Bracelet", "sky"],
        ["camp_beads", "Camp Bead Bracelet", "leaf"],
        ["chalk_patch", "Chalk Patch Bracelet", "slate"],
        ["shell_loop", "Shell Bead Bracelet", "peach"],
        ["red_stitch", "Red Stitch Bracelet", "poppy"],
        ["pond_beads", "Pond Bead Bracelet", "pond"],
    ],
    "watch": [
        ["playground_timer", "Playground Timer", "sun"],
        ["pool_clock", "Pool Clock", "pond"],
        ["cloud_dial", "Cloud Dial Watch", "sky"],
        ["berry_timer", "Berry Digital Watch", "berry"],
        ["orange_compass", "Orange Compass Watch", "peach"],
        ["patchwork_watch", "Patchwork Watch", "violet"],
    ],
    "ring": [
        ["petal_band", "Petal Band Ring", "petal"],
        ["shell_ring", "Shell Ring", "cream"],
        ["primary_band", "Primary Bead Ring", "poppy"],
        ["kite_ring", "Kite Ring", "sky"],
        ["fern_ring", "Fern Band Ring", "leaf"],
        ["trail_ring", "Trail Stripe Ring", "slate"],
    ],
}

const TODDLER := {
    "necklace": Necklaces.TODDLER,
    "choker": [
        ["mint_band", "Soft Mint Band", "pond"],
        ["peach_dot", "Peach Dot Band", "peach"],
    ],
    "earring": [
        ["button_studs", "Butter Button Studs", "cream"],
        ["teddy_studs", "Teddy Studs", "linen"],
        ["duck_studs", "Duckling Studs", "sun"],
        ["blueberry_studs", "Blueberry Studs", "berry"],
        ["soft_berry", "Soft Berry Studs", "petal"],
        ["water_drop", "Water Bead Studs", "sky"],
        ["tiny_leaf", "Little Leaf Studs", "leaf"],
        ["apple_button", "Apple Button Studs", "poppy"],
        ["toy_brick", "Toy Block Studs", "slate"],
        ["peach_button", "Peach Button Studs", "peach"],
        ["soap_bubble", "Soap Bubble Studs", "pond"],
        ["lavender_button", "Lavender Button Studs", "violet"],
    ],
    "bracelet": [
        ["rubber_duck_band", "Duckling Bracelet", "sun"],
        ["milk_glass_beads", "Milk Bead Bracelet", "cream"],
        ["bubble_band", "Bubble Bracelet", "pond"],
        ["rain_boot_band", "Rain Boot Bracelet", "peach"],
        ["twinkle_ribbon", "Twinkle Ribbon", "sky"],
        ["sprout_loop", "Sprout Loop Bracelet", "leaf"],
        ["berry_beads", "Berry Bead Bracelet", "berry"],
        ["teddy_fabric", "Teddy Fabric Bracelet", "linen"],
    ],
    "watch": [
        ["bear_clock", "Teddy Watch", "linen"],
        ["leaf_clock", "Sprout Watch", "leaf"],
        ["night_clock", "Moon Dial Watch", "violet"],
        ["rail_clock", "Train Clock Watch", "sky"],
        ["button_clock", "Yellow Button Watch", "sun"],
        ["berry_clock", "Berry Dot Watch", "berry"],
    ],
    "ring": [
        ["tiny_button_ring", "Button Ring", "cream"],
        ["tiny_sprout_ring", "Sprout Ring", "leaf"],
        ["blueberry_ring", "Blueberry Ring", "berry"],
        ["little_bubble_ring", "Bubble Ring", "pond"],
        ["teddy_ring", "Teddy Ring", "linen"],
        ["apricot_ring", "Apricot Ring", "peach"],
    ],
}


# One row per native pixel. Rings are settings across the finger, with their
# bands shown separately from the taller shapes of the watches and bracelets.
const SHAPES := {
    "daisy_ribbon": ["md.....dm", ".mdmbdm.", "..mhhh..", "....a...."],
    "denim_tab": ["h.......h", "dhm...mhd", "..mmmmm..", "...bdh..."],
    "berry_stitch": ["md.....dm", ".mdhhhdm.", "..dadad.."],
    "leaf_stitch": ["m.......m", ".ad...da.", "..mmhmm..", "...bc...."],
    "sunset_braid": ["dh.....hd", ".bahmhab.", "..ddmdd.."],
    "sentinel_cord": ["dh.....hd", ".dh...ad.", "..hhmaa.."],
    "mint_band": ["h.....h", ".dmhmd.", "..mmm..", "..ddd.."],
    "peach_dot": ["m.....m", ".dhbhd.", "...b...", "..dad.."],

    "daisy_studs": ["..h..", ".hbh.", "hhahh", ".hdh.", "..d.."],
    "bumblebee_studs": ["..ad.", ".hbh.", "dhadh", ".hdd.", "..d.."],
    "bluebird_studs": ["..h..", ".hbm.", "mhhha", ".hmd.", "..d.."],
    "sprout_studs": ["..m.h", ".hmb.", "hmab.", ".dmd.", "..d.."],
    "scallop_studs": ["..d..", "bhbhb", "hbhbh", ".mad.", "..d.."],
    "puddle_studs": ["..h..", ".hbh.", "hbmmd", ".mhd.", "..d.."],
    "paper_plane_studs": ["..h..", "hhbmd", ".bmd.", "..d.."],
    "berry_bow": ["..h..", "mmbmm", "hahah", "d.d.d"],
    "lantern_studs": ["..h..", "..d..", ".mbm.", ".dad.", ".mbm.", "..d.."],
    "clay_tile": ["..m..", ".hbm.", ".bad.", ".mmd."],
    "tulip_studs": ["..m..", "h.h.h", ".hah.", ".mmd.", "..c..", "..d.."],
    "orange_slice": ["..h..", ".hb..", "hbamh", ".hdd.", "..d.."],

    "button_studs": ["hh", "bd"],
    "teddy_studs": ["hhh", "bmb", ".d."],
    "duck_studs": [".h.", "mba", ".d."],
    "blueberry_studs": [".d.", "hbm", "ddd"],
    "soft_berry": [".h.", "hb.", ".m."],
    "water_drop": [".h.", "hbh", ".dm"],
    "tiny_leaf": [".h.", ".hb", "ad."],
    "apple_button": [".h.", "mhm", ".dm"],
    "toy_brick": ["hhh", "mad", "ddd"],
    "peach_button": [".m.", "hbh", ".d."],
    "soap_bubble": ["hh.", "ham", ".md"],
    "lavender_button": [".h.", "hbh", ".d.", ".d."],

    "daisy_loop": [".h.h.", "hhabh", ".hdh."],
    "friendship_braid": ["hahbh", "mdmad", ".d.d."],
    "regatta_band": ["hhhhh", "damad", "ddddd"],
    "camp_beads": ["h.h.h", "hbahb", ".d.d."],
    "chalk_patch": ["..hh.", "hmhab", ".mdad", "..dd."],
    "shell_loop": [".hh..", "hbhmh", ".dad."],
    "red_stitch": ["hahah", "ddddd", ".h.h."],
    "pond_beads": ["hh...", "hbamb", ".dd.m"],

    "rubber_duck_band": [".hh.", "hbam", ".dd."],
    "milk_glass_beads": ["hh.h", "hbha", ".d.d"],
    "bubble_band": [".hb.", "hbmh", ".dd."],
    "rain_boot_band": [".h..", "hbhh", ".ddd"],
    "twinkle_ribbon": ["h..h", "hmam", ".d.d"],
    "sprout_loop": ["..h.", "hbah", ".md."],
    "berry_beads": ["h.h.", "hmah", ".d.d"],
    "teddy_fabric": [".hh.", "hbmh", "dddd"],

    "playground_timer": [".hd..", ".hhd.", "hhbad", ".had.", ".ddd."],
    "pool_clock": ["..m..", ".hhh.", "hhabm", ".ddd.", "..m.."],
    "cloud_dial": ["..hm.", ".hha.", "hbbam", ".mhd.", "..d.."],
    "berry_timer": [".mmm.", "hdddm", "hbahm", "mdddm", ".ddd."],
    "orange_compass": [".mhm.", ".hbh.", "hbadm", ".ddd."],
    "patchwork_watch": ["hh...", ".hbb.", "hbadm", ".ddd.", "...dm"],

    "bear_clock": ["h.h.", ".hh.", "hbdm", ".md."],
    "leaf_clock": ["..h.", ".hhd", "hbdm", ".md."],
    "night_clock": [".hh.", "hhad", ".bdd", "..md"],
    "rail_clock": ["hh..", "hbb.", "hbad", "dddd"],
    "button_clock": [".hh.", "hbhm", ".hd.", ".dd."],
    "berry_clock": ["..hh", ".hbd", "hamd", ".md."],

    "petal_band": [".hb.", "hadh", ".dd."],
    "shell_ring": [".h..", "hbhm", "..dd"],
    "primary_band": ["hhhh", "dmdm"],
    "kite_ring": ["..h.", ".hbm", "dmdd"],
    "fern_ring": ["..h.", ".abd", "dhdd"],
    "trail_ring": ["h...", "hhmm", "ddd."],

    "tiny_button_ring": [".h.", "hbd"],
    "tiny_sprout_ring": ["..h", "hbd", ".d."],
    "blueberry_ring": [".h.", "hbm", ".d."],
    "little_bubble_ring": [".h.", "hmh", ".dm"],
    "teddy_ring": ["h.h", "hbd", ".d."],
    "apricot_ring": [".hh", "hbd", "..d"],
}



static func catalog(stage: String, slot: String) -> Array:
    return (TODDLER if stage == "toddler" else CHILD)[slot]


static func key(stage: String, raw: String) -> String:
    return stage + "_" + raw


static func palette(finish: String) -> Dictionary:
    var result := {}
    for i in 5:
        result["dmhab"[i]] = Color(COLORS[finish][i])
    result.c = Color("608260")
    return result


static func put(image: Image, rows: Array, center: int, top: int, paint: Dictionary) -> void:
    for iy in rows.size():
        var row: String = rows[iy]
        for ix in row.length():
            var x := center - (row.length() >> 1) + ix
            if x >= 0 and x < image.get_width() and row[ix] != ".":
                image.set_pixel(x, top + iy, paint[row[ix]])


static func draw(slot: String, item: Array, toddler: bool, width: int, back: bool) -> Image:
    if slot == "necklace":
        return Necklaces.draw(item, width, back)
    var paint := palette(item[2])
    var front: Array = SHAPES[item[0]]
    var rows := front
    if back:
        match slot:
            "earring":
                rows = ["h", "d"]
            "choker":
                rows = [".....", ".mdm.", "mdddm"] if toddler else [".........", ".dhmhmhd.", "..ddddd.."]
            "watch":
                rows = ["....", "mhhm", "ddmd"] if toddler else [".....", "dmhmd", "ddmdd"]
            "ring":
                rows = ["hhm", ".dd"] if toddler else ["hmdh", ".dd."]
            _:
                rows = [front[front.size() - 2], front.back()]
    var size := (3 if toddler else 5) if slot == "earring" else width
    var image := Image.create(size, rows.size(), false, Image.FORMAT_RGBA8)
    put(image, rows, size >> 1, 0, paint)
    return image

