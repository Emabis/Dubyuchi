extends RefCounted
## Front necklines and charms are drawn on the native pixel grid. Each row
## contains ID, name, strand, charm palette, front contour and charm pixels.

const CHILD := [
    ["kite_string", "Kite String Necklace", "braid", "kite",
        [0,1,2,3,3,4,4,5,5,5,5,5,4,4,3,2,1],
        ["...k...", "..br...", ".brrk..", "krrrck.", ".rkcc..", "..kc...", "...ks..", "....k..", "...sk.."]],
    ["sailboat", "Sailboat Necklace", "silver", "sail",
        [1,2,3,4,5,6,6,6,6,5,5,4,3,2,1],
        ["...s...", "..bs...", "..wsw..", ".wwssb.", ".wbsbb.", "sssssss", ".krrrk.", "..kkk.."]],
    ["ladybug", "Ladybug Token", "dotted", "bug",
        [0,1,2,3,4,4,4,4,4,4,4,4,4,3,2,1,0],
        ["..k.k..", "..kkk..", ".rckrr.", "rkckrkr", "rrrkkrc", "rkrkrrr", ".crkrc.", "..kkk.."]],
    ["paper_plane", "Paper Plane Pendant", "ribbon", "paper",
        [0,1,2,3,3,4,4,4,4,4,4,4,3,3,2,1,0],
        [".....bk", "...bwwk", ".bwwwbk", "kwwbks.", ".kbsks.", "..ksk..", "...k..."]],
    ["fossil", "Fossil Spiral Pendant", "thong", "fossil",
        [0,1,2,3,4,5,5,6,6,6,6,6,5,5,4,3,2],
        ["..kkk..", ".kbbbr.", "kbsssck", "ksrrrsk", "ksrsrsk", "ksbssck", ".kbbbck", "..kkk.."]],
    ["rain_drop", "Rain Cloud Necklace", "silver", "cloud",
        [0,1,2,3,4,4,4,4,4,4,4,3,2,1,0],
        ["..kk...", ".kwwkk.", "kwbwwwk", "kwwbwwk", ".kkbk..", "...r...", "..rrr..", "...c..."]],
    ["sherbet_shell", "Sherbet Shell Necklace", "pearl", "shell",
        [0,1,2,3,4,5,5,5,5,5,5,5,5,5,4,3,2,1,0],
        ["..ksk..", ".kbrbk.", "kwbrbwk", "kwbrbck", ".kbrck.", "..kck..", "...k..."]],
    ["dandelion", "Dandelion Pendant", "gold", "flower",
        [0,1,2,3,4,5,5,5,5,5,5,4,3,2,1],
        ["..wrw..", ".rwrwr.", "wwrrrww", "rrrcrrr", ".rrcrr.", "..ksk..", "...s...", "...ss.."]],
    ["river_pebble", "River Pebble Locket", "link", "pebble",
        [0,1,2,3,4,4,5,5,5,5,5,4,4,3,2,1,0],
        ["..kbk..", ".kbscr.", "kbssscr", "ksssrck", ".kscck.", "..kkk.."]],
    ["tulip", "Tulip Necklace", "braid", "tulip",
        [0,1,2,3,3,4,4,4,4,4,4,4,4,3,3,2,1,0,0],
        [".k.k.k.", ".rkrkr.", ".brrrr.", ".kbcck.", "..kck..", "...s...", ".sssss.", "..s.s.."]],
    ["space_patch", "Rocket Patch Necklace", "oxford", "rocket",
        [0,1,2,3,4,4,5,5,5,5,5,4,4,3,2,1,0],
        ["...k...", "..krk..", "..kck..", "..bsk..", ".kbsrk.", ".kbwrk.", "krrcrrk", "k..r..k", "...s..."]],
    ["pencil", "Pencil Charm Necklace", "gold", "pencil",
        [0,1,2,3,4,4,4,4,4,4,5,5,5,4,3,2,1],
        [".....kk", "....kck", "...kbrk", "..kbrk.", ".kbrk..", ".kbk...", "kkk....", "k......"]],
]

const TODDLER := [
    ["yellow_duck", "Duckling Cord", "ribbon", "duck",
        [0,1,2,2,3,3,3,3,3,2,2,1,0],
        ["...kk..", "...bwk.", ".k.brck", "krrrk..", ".kbrrk.", "..kkk.."]],
    ["teddy_tag", "Teddy Tag Necklace", "thong", "bear",
        [0,1,2,3,3,4,4,4,3,3,2,1,0],
        ["kk...kk", "kbkkkbk", ".krrrk.", ".kkrkk.", ".krbck.", "..kkk.."]],
    ["first_train", "Train Tag Necklace", "oxford", "train",
        [0,1,2,3,4,4,4,4,4,3,2,1,0],
        [".s.....", ".k..kkk", ".k..kbk", "ksbbkck", "krrrcck", ".k.k.k."]],
    ["snail_cord", "Snail Bead Cord", "braid", "snail",
        [1,2,3,3,3,3,3,3,3,2,1],
        ["..kk...", ".kbck.k", "kbrrks.", "kcbrkk.", ".kkkkcs", "..ssss."]],
    ["apple_bead", "Apple Bead Necklace", "dotted", "apple",
        [0,1,2,2,3,3,3,3,3,2,2,1,0],
        ["..sk.", "...k.", ".kckk", "krrrk", "kbrck", ".kck.", "..k.."]],
    ["pear_bead", "Pear Bead Necklace", "cotton", "pear",
        [0,1,2,3,3,3,4,4,4,3,3,2,1],
        ["..sk.", "..k..", "..bk.", ".brk.", "brrck", ".kck.", "..k.."]],
    ["peach_bead", "Peach Bead Necklace", "pearl", "peach",
        [0,1,2,3,3,4,4,4,3,3,2,1,0],
        ["..s..", ".ksk.", "kbrck", "krwck", ".kck.", "..k.."]],
    ["blueberry_loop", "Blueberry Cord", "dotted", "berry",
        [0,1,2,3,4,4,4,4,4,3,2,1,0],
        ["..sk...", ".kbck..", "kbcrkr.", "krrskr.", ".kkrcck", "...kkk."]],
    ["cloud_cord", "Little Cloud Cord", "cotton", "cloud",
        [0,1,2,2,3,3,3,3,3,2,2,1,0],
        ["..kkk..", ".kwwwk.", "kwwwbkk", "kwwbbbk", ".kkkkk."]],
    ["puddle_beads", "Puddle Bead Necklace", "pearl", "puddle",
        [0,1,2,3,4,4,4,4,4,4,4,3,2,1,0],
        ["...k...", "..kbk..", ".kbrrk.", "kbbrrck", ".kcrck.", "..kkk.."]],
    ["toy_bucket", "Little Bucket Tag", "ribbon", "bucket",
        [0,1,2,3,3,3,4,4,4,3,3,3,2,1,0],
        ["...kk..", "..k..k.", ".kkkkkk", ".kbrrck", "..kcck.", "..kkkk."]],
    ["rainbow_cord", "Rainbow Bead Cord", "cotton", "rainbow",
        [0,1,2,3,4,4,4,4,4,3,2,1,0],
        ["..kkk..", ".krrrk.", "krsbwrk", "krs.srk", "krk.krk", ".k...k."]],
]

# Contour, main enamel, light, shade, accent and pale detail.
const CHARMS := {
    "kite": ["4f2637","b74652","f9bf88","e07770","c39752","ffe6a7"],
    "sail": ["233d59","b45b3b","c5e2dc","863d2e","527a93","fff3d4"],
    "bug": ["43282f","bd393d","fa9172","902c39","543138","ffe6c2"],
    "paper": ["354668","90a9c8","d4e3e4","85a1ac","647d9e","fff4d4"],
    "fossil": ["553728","a87949","dfb47b","e5c291","795037","ffe5a2"],
    "cloud": ["3d5469","4899bc","c0d4d9","5d6ab0","859caf","edf0df"],
    "shell": ["77504a","e68b85","ecc5ab","c27985","a65562","fff4d8"],
    "flower": ["694635","eeb850","f6d672","c58033","527454","ffeeb1"],
    "pebble": ["304d4a","5f938f","a8cfb1","507674","7cae9c","e6eabb"],
    "tulip": ["5b384e","ce617b","f3a3a0","a44568","42765b","ffd49d"],
    "rocket": ["362b4b","be5851","e2dfd4","54758c","efa84f","fff7c9"],
    "pencil": ["594038","da9d49","f6ca69","d38a91","8e6748","f9e4c1"],
    "duck": ["614534","ebbc68","ffda84","df8952","a56337","fff1b1"],
    "bear": ["533d35","bb8a5c","eed3ae","9b674c","8e5d43","f4d8ac"],
    "train": ["304856","c76a57","8db9b9","6493ad","638677","e8d897"],
    "snail": ["563d55","b17b9f","e8bbc3","86577d","679071","f0deb0"],
    "apple": ["5b3b3d","bf5760","ed998a","963e4d","659060","fbe2b5"],
    "pear": ["46543d","9cab52","e3d790","798648","587b50","f8e8bc"],
    "peach": ["724d45","e39676","f9c791","c0675f","6e9064","f7b2a1"],
    "berry": ["423c59","756995","bca1c6","5e527a","668374","e4c7d8"],
    "puddle": ["375e65","65a8a8","b4d9cb","437b88","5f81a2","dfe3c9"],
    "bucket": ["674052","d98a91","f4baa9","b46b89","9d6b87","f8ddad"],
    "rainbow": ["644953","d67a72","e6b15f","729ea5","a991ae","a7b879"],
}

# Band shadows, body color and light are independent of the charms.
const STRANDS := {
    "braid": ["633f47", "b36761", "ecc09d"],
    "silver": ["414b60", "8797ad", "e6e6d4"],
    "gold": ["744e33", "bb8a48", "fae0a1"],
    "dotted": ["6b424b", "ad6677", "f1b3a2", "9ab4a9", "e0c287"],
    "ribbon": ["574766", "9b7495", "d5a6ae"],
    "thong": ["503d38", "876348", "b99474"],
    "pearl": ["8c7969", "d7bd9e", "fef0d0"],
    "link": ["3d5251", "74908c", "c5d5aa"],
    "oxford": ["304d5e", "60848c", "a3b6bd"],
    "cotton": ["666052", "c19d84", "f3c6a7"],
}

static func band(image: Image, center: int, contour: Array, style: String) -> void:
    var shades: Array = STRANDS[style]
    var start := center - (contour.size() >> 1)
    for i in contour.size():
        var x := start + i
        var y: int = contour[i]
        var color_index := 1
        if style in ["silver", "gold", "link"]:
            color_index = 2 if i % 3 == 1 else (0 if i % 3 == 0 else 1)
        elif style in ["braid", "oxford"]:
            color_index = 2 if i % 4 == 1 else (0 if i % 4 == 3 else 1)
        var body := Color(shades[color_index])
        image.set_pixel(x, y, body)
        match style:
            "ribbon", "cotton":
                image.set_pixel(x, y + 1, Color(shades[0]))
                if i % 4 == 1:
                    image.set_pixel(x, y, Color(shades[2]))
            "thong":
                if i % 4 == 1:
                    image.set_pixel(x, y, Color(shades[0]))
            "pearl":
                if i % 2 == 1:
                    image.set_pixel(x, y, Color(shades[2]))
                    image.set_pixel(x, y + 1, Color(shades[0]))
            "dotted":
                if i % 2 == 1:
                    var bead := 2 + (i >> 1) % (shades.size() - 2)
                    image.set_pixel(x, y, Color(shades[bead]))
                    image.set_pixel(x, y + 1, Color(shades[0]))
            "link":
                if i % 3 == 1:
                    image.set_pixel(x, y + 1, Color(shades[0]))


static func draw(item: Array, width: int, back: bool) -> Image:
    var image := Image.create(width, 19, false, Image.FORMAT_RGBA8)
    var center := width >> 1
    var strand: String = item[2]
    var contour: Array = item[4]
    if back:
        contour = [0, 1, 2, 2, 2, 2, 2, 1, 0] if contour.size() <= 15 else [0, 1, 2, 2, 2, 3, 3, 2, 2, 2, 1, 0]
    band(image, center, contour, strand)
    var shades: Array = STRANDS[strand]
    var m := contour.size() >> 1
    var y: int = contour[m] + 1
    image.set_pixel(center, y, Color(shades[2]))
    if back:
        image.set_pixel(center + 1, y - 1, Color(shades[0]))
        return image
    var charm: Array = item[5]
    var tint: Array = CHARMS[item[3]]
    for row in charm.size():
        var ink: String = charm[row]
        for i in ink.length():
            var tone := "krbcsw".find(ink[i])
            if tone >= 0:
                image.set_pixel(center - (ink.length() >> 1) + i, y + 1 + row, Color(tint[tone]))
    return image

