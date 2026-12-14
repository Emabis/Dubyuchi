#!/usr/bin/env python3
"""Build exact pixel-aligned modular pants, socks, and footwear layers.

The uploaded catalog boards are design references. This builder recreates the
design language on the project's eight real toddler poses. Every output is a
64x64 transparent Godot layer constrained to the centered 43-pixel source area.
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
OUT_ROOT = ROOT / "assets" / "clothing" / "modular"
POSES = [
    "00_walk_left",
    "01_walk_center",
    "02_walk_right",
    "03_overstep",
    "04_stumble",
    "05_kneel",
    "06_catch",
    "07_fallen",
]
BLACK = "#000000"
WHITE = "#FFFFFF"


PANTS = [
    ("gp01_navy_drawstring", "Navy Drawstring Joggers", "#233C72", "#14264F", "#F5E7C8", "drawstring", "pants"),
    ("gp02_charcoal_pink_trim", "Charcoal Pink-Trim Joggers", "#4B4B55", "#303039", "#EF75A7", "drawstring", "pants"),
    ("gp03_olive_cargo", "Olive Cargo Pants", "#74764D", "#515437", "#E8D9B6", "cargo", "cargo_pants"),
    ("gp04_lavender_joggers", "Lavender Joggers", "#B7A0DD", "#806BB1", "#F1DDBD", "drawstring", "pants"),
    ("gp05_tan_pocket", "Tan Pocket Pants", "#D7B77A", "#A1804C", "#6F4A27", "pockets", "pants"),
    ("gp06_pink_drawstring", "Pink Drawstring Pants", "#E895B7", "#C65F8C", "#FFF2DB", "drawstring", "pants"),
    ("gp07_dark_denim_cuff", "Dark Denim Cuff Pants", "#294B7E", "#162E55", "#C9DAF0", "denim", "pants"),
    ("gp08_brown_pinstripe", "Brown Pinstripe Pants", "#8A5A31", "#5B371D", "#C9975E", "pinstripe", "pants"),
    ("gp09_charcoal_pink_tie", "Charcoal Pink-Tie Pants", "#53525B", "#34333A", "#EF75A7", "drawstring", "pants"),
    ("gp10_cream_button", "Cream Button Pants", "#F1E1C4", "#C9AE82", "#8A5A31", "button", "pants"),
    ("gp11_pink_daisy", "Pink Daisy Pants", "#E99BB9", "#C96B91", "#FFF4C7", "daisy", "pants"),
    ("gp12_olive_ribbed", "Olive Ribbed Pants", "#6D7048", "#484B31", "#D6CC9B", "ribbed", "pants"),
]

SOCKS = [
    ("gs01_white", "White Ribbed Socks", "#F7F7F7", "#C8CAD5", "#AEB1C2", "plain"),
    ("gs02_pink", "Pink Ribbed Socks", "#F0A0C1", "#CD6E98", "#F8C2D7", "plain"),
    ("gs03_blue", "Blue Ribbed Socks", "#9CC6F0", "#638FC8", "#D6E9FF", "plain"),
    ("gs04_mint", "Mint Ribbed Socks", "#9DE0C7", "#5CAF95", "#D9F7EA", "plain"),
    ("gs05_lavender", "Lavender Ribbed Socks", "#C2A2E7", "#8969BC", "#E8D8FF", "plain"),
    ("gs06_yellow_stripe", "Yellow Stripe Socks", "#FFF8DF", "#E0A82D", "#FFD54F", "stripe"),
    ("gs07_red_stripe", "Red Stripe Socks", "#E94343", "#A9212A", "#FFFFFF", "stripe"),
    ("gs08_blue_stripe", "Blue Stripe Socks", "#77A8E7", "#366DAE", "#FFFFFF", "stripe"),
    ("gs09_pink_ruffle", "Pink Ruffle Socks", "#FFF8F8", "#D68CAC", "#F2A0C0", "ruffle"),
    ("gs10_pink_heart", "Pink Heart Socks", "#FFF7F1", "#D67A9B", "#EC5D91", "heart"),
    ("gs11_pink_daisy", "Pink Daisy Socks", "#EE99B6", "#C85A87", "#FFF3B0", "daisy"),
    ("gs12_lavender_star", "Lavender Star Socks", "#B89AE1", "#7D61B0", "#FFFFFF", "star"),
    ("gs13_cream_polka", "Cream Polka Socks", "#FFF0D2", "#D68D9F", "#EF7597", "polka"),
    ("gs14_blue_snowflake", "Blue Snowflake Socks", "#78A9DF", "#3E73B3", "#FFFFFF", "snowflake"),
    ("gs15_pink_knit_heart", "Pink Knit Heart Socks", "#E986A0", "#B94D70", "#FFF7F1", "knit_heart"),
]

SNEAKER_COLORS = [
    ("red_canvas", "Red Canvas Sneakers", "#E73535", "#A91520", "#FFFFFF", "laces"),
    ("blue_canvas", "Blue Canvas Sneakers", "#3266B0", "#193C78", "#FFFFFF", "laces"),
    ("green_canvas", "Green Canvas Sneakers", "#49A33F", "#276F2B", "#FFFFFF", "laces"),
    ("yellow_canvas", "Yellow Canvas Sneakers", "#F4C62F", "#D28B19", "#FFFFFF", "laces"),
    ("pink_canvas", "Pink Canvas Sneakers", "#E98AAF", "#B8507D", "#FFFFFF", "laces"),
    ("navy_canvas", "Navy Canvas Sneakers", "#26385D", "#151F3D", "#FFFFFF", "laces"),
    ("black_canvas", "Black Canvas Sneakers", "#34343A", "#17171C", "#FFFFFF", "laces"),
    ("gray_canvas", "Gray Canvas Sneakers", "#777981", "#45474E", "#FFFFFF", "laces"),
    ("white_canvas", "White Canvas Sneakers", "#F6F6F2", "#C8CCD0", "#FFFFFF", "laces"),
    ("blue_red_runner", "Blue-Red Runner Sneakers", "#3A70B9", "#204A84", "#F04B35", "velcro"),
    ("white_green_runner", "White-Green Runner Sneakers", "#F4F4EF", "#BFC7CA", "#7BCB42", "velcro"),
    ("navy_orange_runner", "Navy-Orange Runner Sneakers", "#21395D", "#142541", "#F47A1F", "velcro"),
    ("lavender_runner", "Lavender Runner Sneakers", "#B8A1E3", "#7C62B5", "#F6D4E8", "velcro"),
    ("teal_runner", "Teal Runner Sneakers", "#61D0C6", "#28958E", "#FFFFFF", "velcro"),
    ("beige_runner", "Beige Runner Sneakers", "#D8C5A9", "#9D8063", "#FFFFFF", "velcro"),
    ("red_velcro", "Red Velcro Sneakers", "#E13A3A", "#9D2028", "#FFFFFF", "triple_velcro"),
    ("blue_velcro", "Blue Velcro Sneakers", "#3976C8", "#1F4D94", "#FFFFFF", "triple_velcro"),
    ("green_velcro", "Green Velcro Sneakers", "#55AF43", "#2C782F", "#FFFFFF", "triple_velcro"),
    ("pink_velcro", "Pink Velcro Sneakers", "#ED8DB2", "#B9527E", "#FFFFFF", "triple_velcro"),
    ("yellow_velcro", "Yellow Velcro Sneakers", "#F2C63D", "#CB8E18", "#FFFFFF", "triple_velcro"),
    ("black_velcro", "Black Velcro Sneakers", "#34343B", "#17171D", "#85858D", "triple_velcro"),
]

RAIN_BOOTS = [
    ("yellow_solid", "Yellow Rain Boots", "#FFD62A", "#C89B0C", "#FFF17A", "plain"),
    ("pink_solid", "Pink Rain Boots", "#EF6AA8", "#B73B79", "#FFB1D1", "plain"),
    ("teal_solid", "Teal Rain Boots", "#22B9BA", "#0A7E82", "#75E1DD", "plain"),
    ("red_solid", "Red Rain Boots", "#F04444", "#B21D28", "#FF8A78", "plain"),
    ("blue_solid", "Blue Rain Boots", "#3C7DD0", "#20539B", "#85B8F3", "plain"),
    ("mint_solid", "Mint Rain Boots", "#91DFC4", "#52A98D", "#CCF5E5", "plain"),
    ("lavender_solid", "Lavender Rain Boots", "#B89BE0", "#7A5FAE", "#E5D5FF", "plain"),
    ("yellow_buckle", "Yellow Buckle Rain Boots", "#FFD42E", "#C7950B", "#6C4A22", "buckle"),
    ("pink_buckle", "Pink Buckle Rain Boots", "#EF72AA", "#B93F78", "#5B3740", "buckle"),
    ("navy_buckle", "Navy Buckle Rain Boots", "#355582", "#1A3158", "#B8C1CE", "buckle"),
    ("green_buckle", "Green Buckle Rain Boots", "#71B92E", "#427A16", "#3E4B27", "buckle"),
    ("teal_buckle", "Teal Buckle Rain Boots", "#20AFB2", "#08777D", "#304A52", "buckle"),
    ("red_heart", "Red Heart Rain Boots", "#ED3E43", "#AE1B27", "#FFFFFF", "heart"),
    ("yellow_flower", "Yellow Flower Rain Boots", "#F8D033", "#C29010", "#FFFFFF", "flower"),
    ("pink_daisy", "Pink Daisy Rain Boots", "#ED75A7", "#B63B73", "#FFFFFF", "flower"),
    ("blue_cloud", "Blue Cloud Rain Boots", "#4B86D8", "#285AA1", "#FFFFFF", "cloud"),
    ("mint_star", "Mint Star Rain Boots", "#8DD9BC", "#4EA184", "#FFFFFF", "star"),
    ("lavender_drop", "Lavender Drop Rain Boots", "#B195DB", "#775BAA", "#FFFFFF", "drop"),
    ("navy_stripe", "Navy Stripe Rain Boots", "#294A7A", "#142E55", "#FFFFFF", "stripe"),
    ("pink_stripe", "Pink Stripe Rain Boots", "#EA77A3", "#B54070", "#FFFFFF", "stripe"),
    ("green_frog", "Green Frog Rain Boots", "#73B62E", "#3F7B17", "#E9F6C8", "frog"),
    ("yellow_duck", "Yellow Duck Rain Boots", "#F7CF2F", "#C58D0D", "#F28723", "duck"),
    ("teal_daisy", "Teal Daisy Rain Boots", "#20B0B0", "#08777B", "#FFFFFF", "flower"),
    ("pink_strawberry", "Pink Strawberry Rain Boots", "#E86F9C", "#AB355F", "#E93246", "berry"),
]

WINTER_BOOTS = [
    ("red_fur", "Red Fur Winter Boots", "#C83A3E", "#7E2027", "#F7E7CF", "fur"),
    ("navy_pom", "Navy Pom Winter Boots", "#273D6A", "#152744", "#A6ADB8", "pom"),
    ("blue_snowflake", "Blue Snowflake Winter Boots", "#86B6DD", "#4B7FAE", "#FFFFFF", "snowflake"),
    ("cream_button", "Cream Button Winter Boots", "#EEDFC3", "#B99B70", "#8A5A2A", "button"),
    ("green_buckle", "Green Buckle Winter Boots", "#355B3B", "#1C3826", "#9CA4A4", "buckle"),
    ("pink_bow", "Pink Bow Winter Boots", "#DD799F", "#9E3E6A", "#F5D4E2", "bow"),
    ("purple_puffer", "Purple Puffer Winter Boots", "#7650A7", "#432B70", "#B89AD8", "puffer"),
    ("brown_lace", "Brown Lace Winter Boots", "#986037", "#5F351C", "#F3D5A7", "laces"),
    ("black_strap", "Black Strap Winter Boots", "#48484E", "#222329", "#7D7E84", "strap"),
    ("navy_red_lace", "Navy Red-Lace Winter Boots", "#263C66", "#14243F", "#E84B44", "laces"),
    ("pale_blue_puffer", "Pale Blue Puffer Winter Boots", "#A9CEEB", "#6A9BC3", "#EAF7FF", "puffer"),
    ("brown_buckle", "Brown Buckle Winter Boots", "#A16935", "#65401F", "#D29A55", "buckle"),
    ("pink_heart", "Pink Heart Winter Boots", "#D86291", "#95355F", "#F7D7E4", "heart"),
    ("cream_pink_lace", "Cream Pink-Lace Winter Boots", "#EEE3CF", "#BDA383", "#E878A5", "laces"),
    ("red_double_buckle", "Red Double-Buckle Winter Boots", "#A93438", "#661D23", "#34353A", "double_buckle"),
]

SLIPPERS = [
    ("cream_fur", "Cream Fur Slippers", "#F0E4CB", "#C9AF84", "#FFF7E8", "fur"),
    ("pink_bow", "Pink Bow Slippers", "#ECA0B9", "#C4678A", "#F9D7E4", "bow"),
    ("blue_stars", "Blue Star Slippers", "#89B5DF", "#527FAF", "#FFFFFF", "star"),
    ("tan_bear", "Tan Bear Slippers", "#C7955F", "#875A32", "#3E2C20", "bear"),
    ("pink_bunny", "Pink Bunny Slippers", "#F0B1C5", "#CA748E", "#FFFFFF", "bunny"),
    ("lavender_heart", "Lavender Heart Slippers", "#BCA5DD", "#8067AE", "#FFFFFF", "heart"),
    ("mint_knit", "Mint Knit Slippers", "#A7D8BC", "#6AA181", "#DDF2E6", "knit"),
    ("gray_cat", "Gray Cat Slippers", "#91979E", "#5C6269", "#F09BAD", "cat"),
    ("tan_bow", "Tan Bow Slippers", "#D8B98E", "#9E7951", "#6C492B", "bow"),
    ("coral_daisy", "Coral Daisy Slippers", "#EC9B85", "#C56858", "#FFF4CB", "flower"),
    ("blue_penguin", "Blue Penguin Slippers", "#7891AB", "#455F79", "#F2D15E", "penguin"),
    ("pink_polka", "Pink Polka Slippers", "#EEA0B7", "#C26084", "#FFFFFF", "polka"),
    ("blue_moon", "Blue Moon Slippers", "#7896C4", "#465F91", "#FFD85C", "moon"),
    ("cream_lamb", "Cream Lamb Slippers", "#E9DFC9", "#BDA989", "#F4B3BA", "lamb"),
    ("orange_fox", "Orange Fox Slippers", "#E68645", "#A84D23", "#FFFFFF", "fox"),
    ("purple_star", "Purple Star Slippers", "#A88ACF", "#7157A0", "#F5DB7C", "star"),
    ("brown_bear", "Brown Bear Slippers", "#9F744D", "#67452C", "#35271D", "bear"),
    ("pink_quilted", "Pink Quilted Slippers", "#ECA7BD", "#C66E91", "#F7CAD8", "quilt"),
    ("teal_cloud", "Teal Cloud Slippers", "#89C9C5", "#518F8B", "#FFFFFF", "cloud"),
    ("white_bunny", "White Bunny Slippers", "#F1E7D2", "#C8B38F", "#EF8FA9", "bunny"),
    ("blue_stripe", "Blue Stripe Slippers", "#7897C5", "#49658F", "#FFFFFF", "stripe"),
    ("yellow_duck", "Yellow Duck Slippers", "#F2CB45", "#C49322", "#E46D2D", "duck"),
    ("gray_cross", "Gray Cross-Stitch Slippers", "#8E9399", "#5A6068", "#FFFFFF", "cross"),
    ("teal_star", "Teal Star Slippers", "#83C8C0", "#4B8F89", "#F7D253", "star"),
]

SANDALS = [
    ("coral_daisy", "Coral Daisy Sandals", "#EF765E", "#B6473E", "#FFFFFF", "flower"),
    ("teal_cage", "Teal Cage Sandals", "#52C8C3", "#238A89", "#B6F0E9", "cage"),
    ("yellow_buckle", "Yellow Buckle Sandals", "#F5C93D", "#C18A15", "#6E542C", "buckle"),
    ("pink_bow", "Pink Bow Sandals", "#EC8EB1", "#B9537D", "#F7C8D9", "bow"),
    ("blue_double_strap", "Blue Double-Strap Sandals", "#4A7EC4", "#28548C", "#9AC5F4", "double_strap"),
    ("green_daisy", "Green Daisy Sandals", "#78BF48", "#438229", "#FFFFFF", "flower"),
    ("purple_cage", "Purple Cage Sandals", "#A77ED0", "#6B4A9D", "#D8C3EF", "cage"),
    ("orange_cross", "Orange Cross-Strap Sandals", "#F1953D", "#B95B18", "#FFD29A", "cross"),
    ("yellow_stripe", "Yellow Stripe Sandals", "#F2C73C", "#BC8616", "#FFFFFF", "stripe"),
    ("pink_heart", "Pink Heart Sandals", "#E882A7", "#B14774", "#FFFFFF", "heart"),
    ("blue_star", "Blue Star Sandals", "#4F84C8", "#2B5890", "#FFFFFF", "star"),
    ("teal_flip", "Teal Flower Flip-Flops", "#63CFC7", "#2B9690", "#FFF1B5", "flip"),
    ("white_cage", "White Cage Sandals", "#F2F2EC", "#BFC4C5", "#8A8F94", "cage"),
    ("orange_crab", "Orange Crab Sandals", "#E78935", "#A94D1A", "#FFFFFF", "crab"),
    ("pink_cage", "Pink Cage Sandals", "#ED8EB2", "#B7517E", "#F7C3D8", "cage"),
    ("green_sport", "Green Sport Sandals", "#78A83E", "#435F27", "#273B52", "sport"),
    ("purple_hearts", "Purple Heart Sandals", "#976FC3", "#603F92", "#F1C7DD", "heart"),
    ("blue_stripe", "Blue Stripe Sandals", "#5488C8", "#2E5A92", "#FFFFFF", "stripe"),
    ("yellow_daisy", "Yellow Daisy Sandals", "#F0C43D", "#B98213", "#FFFFFF", "flower"),
    ("coral_holes", "Coral Garden Sandals", "#E77760", "#AA4137", "#642C2A", "holes"),
]


# These shapes follow the real body/diaper silhouettes. The old version used
# broad catalog-shaped rectangles, which made pants float outside the hips and
# turned each shoe pair into one connected bar.
PANTS_POLYGONS = {
    0: [[(22, 40), (47, 40), (46, 49), (23, 49)], [(23, 47), (33, 47), (32, 55), (25, 55)], [(34, 47), (45, 47), (42, 61), (34, 61)]],
    1: [[(20, 40), (46, 40), (45, 49), (21, 49)], [(22, 47), (32, 47), (32, 61), (25, 61)], [(34, 47), (43, 47), (40, 56), (34, 56)]],
    2: [[(20, 40), (46, 40), (45, 49), (21, 49)], [(21, 47), (32, 47), (31, 61), (24, 61)], [(34, 47), (43, 47), (42, 55), (34, 55)]],
    3: [[(16, 41), (41, 41), (40, 51), (16, 51)], [(16, 48), (26, 48), (22, 61), (14, 61)], [(30, 48), (39, 48), (40, 55), (33, 55)]],
    4: [[(17, 44), (41, 44), (39, 54), (16, 54)], [(14, 51), (25, 51), (20, 58), (13, 58)], [(28, 51), (38, 51), (34, 61), (27, 61)]],
    5: [[(16, 49), (39, 49), (38, 58), (15, 58)], [(15, 55), (26, 55), (23, 61), (14, 61)], [(28, 55), (39, 55), (37, 61), (28, 61)]],
    6: [[(12, 49), (38, 49), (37, 58), (12, 58)], [(14, 55), (25, 55), (23, 61), (15, 61)], [(27, 55), (38, 55), (36, 61), (27, 61)]],
    7: [[(18, 51), (44, 51), (45, 59), (17, 59)], [(15, 55), (28, 55), (24, 61), (16, 61)], [(34, 55), (47, 55), (45, 61), (36, 61)]],
}

# Each tuple is one physical foot. Every pair has a transparent center gap,
# and all widths are kept close to the toddler's native 7-9 pixel feet.
FEET = {
    0: [(23, 51, 31, 56, -1), (34, 56, 42, 62, 1)],
    1: [(23, 55, 31, 62, -1), (34, 52, 42, 58, 1)],
    2: [(23, 56, 31, 62, -1), (34, 51, 42, 56, 1)],
    3: [(14, 55, 23, 62, -1), (33, 50, 41, 56, 1)],
    4: [(14, 53, 21, 59, -1), (27, 56, 35, 62, 1)],
    5: [(15, 58, 24, 62, -1), (28, 58, 37, 62, 1)],
    6: [(15, 58, 23, 62, -1), (26, 58, 34, 62, 1)],
    7: [(17, 58, 25, 62, -1), (37, 58, 45, 62, 1)],
}

# Tall boots need to cover the complete lower-leg/foot silhouette, not reuse
# the low sneaker opening. These bounds follow the body pixels for each pose;
# the final toe pixel projects outward so the result reads as a boot rather
# than two narrow vertical rectangles.
BOOT_FEET = {
    0: [(23, 49, 32, 55, -1), (34, 48, 44, 62, 1)],
    1: [(23, 52, 32, 62, -1), (34, 49, 41, 58, 1)],
    2: [(23, 53, 31, 62, -1), (33, 49, 41, 56, 1)],
    3: [(13, 49, 25, 62, -1), (29, 48, 39, 56, 1)],
    4: [(12, 51, 25, 59, -1), (27, 52, 37, 62, 1)],
    5: [(13, 54, 24, 62, -1), (26, 54, 38, 62, 1)],
    6: [(14, 54, 23, 62, -1), (26, 54, 35, 62, 1)],
    7: [(16, 55, 26, 62, -1), (36, 55, 46, 62, 1)],
}


def color(value: str) -> tuple[int, int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4)) + (255,)


def paint_mask(mask: Image.Image, base: str, shadow: str) -> Image.Image:
    result = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    inner = mask.filter(ImageFilter.MinFilter(3))
    result.paste(color(BLACK), mask=mask)
    result.paste(color(base), mask=inner)
    shadow_mask = Image.new("L", (64, 64), 0)
    shadow_draw = ImageDraw.Draw(shadow_mask)
    shadow_draw.rectangle((0, 54, 63, 63), fill=255)
    shadow_mask = Image.composite(inner, Image.new("L", (64, 64), 0), shadow_mask)
    result.paste(color(shadow), mask=shadow_mask)
    return result


def draw_icon(draw: ImageDraw.ImageDraw, kind: str, x: int, y: int, accent: str) -> None:
    a = color(accent)
    if kind in {"heart", "knit_heart"}:
        draw.point([(x - 1, y), (x + 1, y), (x - 2, y + 1), (x, y + 1), (x + 2, y + 1), (x - 1, y + 2), (x, y + 2), (x + 1, y + 2), (x, y + 3)], fill=a)
    elif kind in {"star", "snowflake"}:
        draw.line((x - 2, y, x + 2, y), fill=a)
        draw.line((x, y - 2, x, y + 2), fill=a)
        draw.point([(x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1)], fill=a)
    elif kind in {"flower", "daisy"}:
        draw.point([(x, y - 1), (x - 1, y), (x + 1, y), (x, y + 1)], fill=a)
        draw.point((x, y), fill=color("#F2B632"))
    elif kind == "cloud":
        draw.rectangle((x - 2, y, x + 2, y + 1), fill=a)
        draw.point([(x - 1, y - 1), (x + 1, y - 1)], fill=a)
    elif kind == "drop":
        draw.polygon([(x, y - 2), (x - 1, y), (x, y + 2), (x + 1, y)], fill=a)
    elif kind in {"bear", "bunny", "cat", "lamb", "fox", "frog", "duck", "penguin", "crab"}:
        draw.rectangle((x - 2, y - 1, x + 2, y + 2), fill=a)
        draw.point([(x - 2, y - 2), (x + 2, y - 2)], fill=a)
        draw.point([(x - 1, y), (x + 1, y)], fill=color(BLACK))
    elif kind == "berry":
        draw.rectangle((x - 1, y - 1, x + 1, y + 2), fill=a)
        draw.point((x, y - 2), fill=color("#4D8C36"))
    elif kind == "moon":
        draw.ellipse((x - 2, y - 2, x + 2, y + 2), fill=a)
        draw.ellipse((x, y - 2, x + 2, y), fill=color(BLACK))


def clipped_draw(image: Image.Image, layer: Image.Image, mask: Image.Image) -> None:
    layer.putalpha(Image.composite(layer.getchannel("A"), Image.new("L", (64, 64), 0), mask))
    image.alpha_composite(layer)


def render_pants(style: tuple, pose: int, back: bool) -> Image.Image:
    _, _, base, shadow, accent, detail, _ = style
    mask = Image.new("L", (64, 64), 0)
    md = ImageDraw.Draw(mask)
    for polygon in PANTS_POLYGONS[pose]:
        md.polygon(polygon, fill=255)
    image = paint_mask(mask, base, shadow)
    detail_layer = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(detail_layer)
    waist_y = min(p[1] for poly in PANTS_POLYGONS[pose] for p in poly)
    xs = [p[0] for poly in PANTS_POLYGONS[pose] for p in poly]
    x0, x1 = min(xs), max(xs)
    d.line((x0 + 3, waist_y + 3, x1 - 3, waist_y + 3), fill=color(shadow))
    center = (x0 + x1) // 2
    d.line((center, waist_y + 4, center, min(61, waist_y + 11)), fill=color(shadow))
    if back:
        d.rectangle((center - 7, waist_y + 5, center - 3, waist_y + 8), outline=color(shadow))
        d.rectangle((center + 3, waist_y + 5, center + 7, waist_y + 8), outline=color(shadow))
    elif detail == "drawstring":
        d.point([(center - 1, waist_y + 4), (center + 1, waist_y + 4)], fill=color(accent))
        d.line((center - 1, waist_y + 5, center - 2, waist_y + 8), fill=color(accent))
        d.line((center + 1, waist_y + 5, center + 2, waist_y + 8), fill=color(accent))
    elif detail in {"cargo", "pockets"}:
        d.rectangle((center - 10, waist_y + 6, center - 6, waist_y + 10), outline=color(accent))
        d.rectangle((center + 6, waist_y + 6, center + 10, waist_y + 10), outline=color(accent))
    elif detail == "button":
        d.point((center, waist_y + 4), fill=color(accent))
    elif detail == "pinstripe":
        for x in range(x0 + 4, x1 - 2, 4):
            d.line((x, waist_y + 4, x, 60), fill=color(accent))
    elif detail == "denim":
        d.line((x0 + 3, waist_y + 5, center - 3, waist_y + 8), fill=color(accent))
        d.line((x1 - 3, waist_y + 5, center + 3, waist_y + 8), fill=color(accent))
        d.line((x0 + 4, 56, x1 - 4, 56), fill=color(accent))
    elif detail == "daisy":
        draw_icon(d, "flower", center - 6, min(56, waist_y + 12), accent)
        draw_icon(d, "flower", center + 6, min(56, waist_y + 12), accent)
    elif detail == "ribbed":
        for x in range(x0 + 4, x1 - 2, 3):
            d.line((x, waist_y + 2, x, waist_y + 5), fill=color(accent))
    clipped_draw(image, detail_layer, mask)
    return image


def foot_mask(pose: int, category: str) -> Image.Image:
    mask = Image.new("L", (64, 64), 0)
    d = ImageDraw.Draw(mask)
    entries = BOOT_FEET[pose] if category in {"rain_boots", "winter_boots"} else FEET[pose]
    for x0, y0, x1, y1, direction in entries:
        if category == "socks":
            top = max(49, y0 - 2)
            d.polygon([(x0 + 1, top), (x1 - 1, top), (x1, y1 - 1), (x1 - 1, y1), (x0, y1), (x0, y0 + 1)], fill=255)
        elif category == "sneakers":
            d.polygon([(x0 + 1, y0 + 1), (x1 - 2, y0), (x1, y1 - 2), (x1 - 1, y1), (x0, y1), (x0, y0 + 2)], fill=255)
        elif category == "rain_boots":
            if direction < 0:
                d.polygon([(x0, y0), (x1, y0), (x1, y1 - 1), (x1 - 1, y1), (x0 - 1, y1), (x0 - 1, y1 - 2), (x0, y1 - 3)], fill=255)
            else:
                d.polygon([(x0, y0), (x1, y0), (x1, y1 - 3), (x1 + 1, y1 - 2), (x1 + 1, y1), (x0, y1), (x0, y1 - 1)], fill=255)
        elif category == "winter_boots":
            if direction < 0:
                d.polygon([(x0, y0), (x1, y0), (x1, y1 - 1), (x1 - 1, y1), (x0 - 1, y1), (x0 - 1, y1 - 2), (x0, y1 - 3)], fill=255)
            else:
                d.polygon([(x0, y0), (x1, y0), (x1, y1 - 3), (x1 + 1, y1 - 2), (x1 + 1, y1), (x0, y1), (x0, y1 - 1)], fill=255)
        elif category == "slippers":
            d.polygon([(x0 + 1, y0 + 2), (x1 - 2, y0 + 1), (x1, y1 - 1), (x1 - 1, y1), (x0, y1), (x0, y0 + 3)], fill=255)
    return mask


def render_socks(style: tuple, pose: int, back: bool) -> Image.Image:
    _, _, base, shadow, accent, detail = style
    mask = foot_mask(pose, "socks")
    image = paint_mask(mask, base, shadow)
    layer = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for x0, y0, x1, _, _ in FEET[pose]:
        top = max(49, y0 - 2)
        d.line((x0 + 2, top + 2, x1 - 2, top + 2), fill=color(accent))
        if detail == "stripe":
            d.line((x0 + 2, top + 4, x1 - 2, top + 4), fill=color(accent))
        elif detail == "ruffle":
            for x in range(x0 + 2, x1 - 1, 2):
                d.point((x, top), fill=color(accent))
        elif detail in {"heart", "daisy", "star", "snowflake", "knit_heart"} and not back:
            draw_icon(d, detail, (x0 + x1) // 2, top + 4, accent)
        elif detail == "polka":
            d.point(((x0 + x1) // 2, top + 4), fill=color(accent))
    clipped_draw(image, layer, mask)
    return image


def render_closed_footwear(style: tuple, pose: int, back: bool, category: str) -> Image.Image:
    _, _, base, shadow, accent, detail = style
    mask = foot_mask(pose, category)
    image = paint_mask(mask, base, shadow)
    layer = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    entries = BOOT_FEET[pose] if category in {"rain_boots", "winter_boots"} else FEET[pose]
    for x0, y0, x1, y1, _ in entries:
        cx = (x0 + x1) // 2
        if category == "sneakers":
            d.line((x0, y1 - 1, x1, y1 - 1), fill=color(WHITE))
            if detail == "laces" and not back:
                for yy in range(y0 + 2, min(y1 - 1, y0 + 6), 2):
                    d.line((cx - 2, yy, cx + 2, yy), fill=color(accent))
            elif detail in {"velcro", "triple_velcro"} and not back:
                count = 2 if detail == "velcro" else 3
                for n in range(count):
                    yy = y0 + 1 + n * 2
                    if yy < y1 - 1:
                        d.line((cx - 3, yy, cx + 3, yy), fill=color(accent))
        elif category == "rain_boots":
            top = y0
            d.line((x0 + 2, top + 2, x1 - 2, top + 2), fill=color(accent))
            if detail == "stripe":
                d.line((x0 + 1, top + 4, x1 - 1, top + 4), fill=color(accent))
            elif detail == "buckle" and not back:
                d.rectangle((cx - 2, top + 3, cx + 2, top + 5), outline=color(accent))
            elif not back and detail not in {"plain"}:
                draw_icon(d, detail, cx, min(y1 - 3, top + 6), accent)
        elif category == "winter_boots":
            top = y0
            if detail in {"fur", "puffer"}:
                d.line((x0 + 1, top + 1, x1 - 1, top + 1), fill=color(accent), width=2)
            elif detail in {"laces", "pom"} and not back:
                d.line((cx, top + 2, cx, min(y1 - 2, top + 6)), fill=color(accent))
                d.point((cx + 1, min(y1 - 2, top + 6)), fill=color(accent))
            elif detail in {"buckle", "double_buckle", "strap"} and not back:
                d.line((x0 + 1, top + 3, x1 - 1, top + 3), fill=color(accent))
                if detail == "double_buckle":
                    d.line((x0 + 1, top + 5, x1 - 1, top + 5), fill=color(accent))
            elif not back:
                draw_icon(d, detail, cx, min(y1 - 3, top + 5), accent)
        elif category == "slippers" and not back:
            if detail in {"stripe", "knit", "quilt", "cross"}:
                d.line((x0 + 2, y0 + 3, x1 - 2, y0 + 3), fill=color(accent))
                if detail in {"quilt", "cross"}:
                    d.line((cx - 2, y0 + 1, cx + 2, min(y1 - 1, y0 + 5)), fill=color(accent))
                    d.line((cx + 2, y0 + 1, cx - 2, min(y1 - 1, y0 + 5)), fill=color(accent))
            elif detail == "polka":
                d.point([(cx - 2, y0 + 3), (cx + 2, y0 + 3)], fill=color(accent))
            elif detail == "bow":
                d.point([(cx - 2, y0 + 3), (cx + 2, y0 + 3), (cx, y0 + 4)], fill=color(accent))
            else:
                draw_icon(d, detail, cx, min(y1 - 3, y0 + 4), accent)
    clipped_draw(image, layer, mask)
    return image


def render_sandals(style: tuple, pose: int, back: bool) -> Image.Image:
    _, _, base, shadow, accent, detail = style
    image = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    for x0, y0, x1, y1, _ in FEET[pose]:
        cx = (x0 + x1) // 2
        # Only the sole and narrow straps are painted. The transparent middle
        # intentionally reveals the character's skin and never includes socks.
        d.line((x0, y1 - 1, x1, y1 - 1), fill=color(BLACK), width=2)
        d.line((x0 + 1, y1 - 1, x1 - 1, y1 - 1), fill=color(shadow))
        if detail == "flip":
            d.line((cx, y0 + 2, cx, y1 - 2), fill=color(BLACK), width=2)
            d.line((cx, y0 + 2, cx, y1 - 2), fill=color(base))
            d.line((cx, y0 + 3, x0 + 2, y0 + 1), fill=color(base))
            d.line((cx, y0 + 3, x1 - 2, y0 + 1), fill=color(base))
        elif detail in {"cross", "cage"}:
            d.line((x0 + 2, y0 + 1, x1 - 2, y1 - 3), fill=color(BLACK), width=2)
            d.line((x1 - 2, y0 + 1, x0 + 2, y1 - 3), fill=color(BLACK), width=2)
            d.line((x0 + 2, y0 + 1, x1 - 2, y1 - 3), fill=color(base))
            d.line((x1 - 2, y0 + 1, x0 + 2, y1 - 3), fill=color(base))
        else:
            d.line((x0 + 1, y0 + 2, x1 - 1, y0 + 2), fill=color(BLACK), width=2)
            d.line((x0 + 2, y0 + 2, x1 - 2, y0 + 2), fill=color(base))
            d.line((x0 + 2, y0 + 2, x0 + 2, y1 - 3), fill=color(BLACK), width=2)
            d.line((x0 + 2, y0 + 2, x0 + 2, y1 - 3), fill=color(base))
        if not back and detail in {"flower", "heart", "star", "crab"}:
            draw_icon(d, detail, cx, y0 + 2, accent)
        elif not back and detail == "bow":
            d.point([(cx - 2, y0 + 2), (cx + 2, y0 + 2), (cx, y0 + 3)], fill=color(accent))
        elif not back and detail == "buckle":
            d.rectangle((cx - 2, y0 + 1, cx + 2, y0 + 3), outline=color(accent))
        elif detail == "stripe":
            d.line((x0 + 3, y0 + 1, x1 - 3, y0 + 1), fill=color(accent))
        elif detail == "holes":
            d.point([(cx - 2, y0 + 2), (cx, y0 + 2), (cx + 2, y0 + 2)], fill=color(accent))
    return image


def sprite_frames_text(item_id: str, view: str) -> str:
    resource_lines = []
    for index, pose in enumerate(POSES, start=1):
        resource_lines.append(
            f'[ext_resource type="Texture2D" path="res://assets/clothing/modular/{item_id}/{view}/{pose}.png" id="{index}_{view}_{pose}"]'
        )
    def ref(index: int) -> str:
        return f'ExtResource("{index + 1}_{view}_{POSES[index]}")'
    return "\n".join([
        "[gd_resource type=\"SpriteFrames\" load_steps=9 format=3]",
        "",
        *resource_lines,
        "",
        "[resource]",
        "animations = [{",
        '"frames": [{',
        '"duration": 1.0,',
        f'"texture": {ref(3)}',
        "}, {",
        '"duration": 1.0,',
        f'"texture": {ref(4)}',
        "}, {",
        '"duration": 1.0,',
        f'"texture": {ref(5)}',
        "}, {",
        '"duration": 1.0,',
        f'"texture": {ref(6)}',
        "}, {",
        '"duration": 1.0,',
        f'"texture": {ref(7)}',
        "}],",
        '"loop": false,',
        '"name": &"fall",',
        '"speed": 7.0',
        "}, {",
        '"frames": [{',
        '"duration": 1.0,',
        f'"texture": {ref(1)}',
        "}],",
        '"loop": true,',
        '"name": &"idle",',
        '"speed": 1.0',
        "}, {",
        '"frames": [{',
        '"duration": 1.0,',
        f'"texture": {ref(0)}',
        "}, {",
        '"duration": 1.0,',
        f'"texture": {ref(1)}',
        "}, {",
        '"duration": 1.0,',
        f'"texture": {ref(2)}',
        "}, {",
        '"duration": 1.0,',
        f'"texture": {ref(1)}',
        "}],",
        '"loop": true,',
        '"name": &"walk",',
        '"speed": 6.0',
        "}]",
        "",
    ])


def export_style(style: tuple, category: str, allowed: list[str], reference: str) -> dict:
    item_id, label, *_ = style
    item_root = OUT_ROOT / item_id
    for view in ("front", "back"):
        (item_root / view).mkdir(parents=True, exist_ok=True)
        for pose_index, pose in enumerate(POSES):
            if category == "pants":
                image = render_pants(style, pose_index, view == "back")
            elif category == "socks":
                image = render_socks(style, pose_index, view == "back")
            elif category == "sandals":
                image = render_sandals(style, pose_index, view == "back")
            else:
                image = render_closed_footwear(style, pose_index, view == "back", category)
            image.save(item_root / view / f"{pose}.png", optimize=True)
        (item_root / f"{view}_frames.tres").write_text(
            sprite_frames_text(item_id, view), encoding="utf-8"
        )
    garment_type = style[6] if category == "pants" else category.rstrip("s")
    storage_slots = 4 if garment_type == "cargo_pants" else (2 if category == "pants" else 0)
    storage_weight = 0.40 if garment_type == "cargo_pants" else (0.24 if category == "pants" else 0.0)
    return {
        "id": item_id,
        "label": label,
        "category": category,
        "slot": "bottoms" if category == "pants" else category if category == "socks" else "footwear",
        "garment_type": garment_type,
        "allowed_genders": allowed,
        "covers_diaper": category == "pants",
        "hides_socks": category == "sandals",
        "shows_bare_foot": category == "sandals",
        "storage_slots": storage_slots,
        "storage_weight": storage_weight,
        "front_frames": f"res://assets/clothing/modular/{item_id}/front_frames.tres",
        "back_frames": f"res://assets/clothing/modular/{item_id}/back_frames.tres",
        "source_reference": reference,
    }


def prefixed(values: list[tuple], prefix: str) -> list[tuple]:
    return [(f"{prefix}{index:02d}_{row[0]}", *row[1:]) for index, row in enumerate(values, start=1)]


def main() -> None:
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    items = []
    for style in PANTS:
        items.append(export_style(style, "pants", ["Girl"], "1eac48a8-201f-405c-ae6a-fc8b59fb70fa.png"))
    for style in SOCKS:
        items.append(export_style(style, "socks", ["Girl"], "1739c49d-a171-48d4-a5a3-45503c211201.png"))
    for style in prefixed(SNEAKER_COLORS, "sn"):
        items.append(export_style(style, "sneakers", ["Girl", "Boy"], "d258213b-6b82-4d16-b7df-87c2dd9414a3.png"))
    for style in prefixed(RAIN_BOOTS, "rb"):
        items.append(export_style(style, "rain_boots", ["Girl", "Boy"], "f8fb79da-75f8-4a82-ad2e-7a82b2bd8135.png"))
    for style in prefixed(WINTER_BOOTS, "wb"):
        items.append(export_style(style, "winter_boots", ["Girl", "Boy"], "f0561976-3e33-4956-b9c6-b4b8ccb57ee5.png"))
    for style in prefixed(SLIPPERS, "sl"):
        items.append(export_style(style, "slippers", ["Girl", "Boy"], "90f233a3-aaa8-4e98-9d1f-6abb752f56bb.png"))
    for style in prefixed(SANDALS, "sd"):
        items.append(export_style(style, "sandals", ["Girl"], "4a501d45-c36b-4330-b147-0e792ebd88a5.png"))
    manifest = {
        "canvas": [64, 64],
        "source_character_area": [43, 64],
        "pose_order": POSES,
        "items": items,
        "rules": {
            "pants_and_socks": "girl_only",
            "sneakers_rain_boots_winter_boots_slippers": "all_genders",
            "sandals": "girl_only",
            "sandals_hide_socks": True,
            "sandals_show_bare_foot": True,
            "formal_shoes_included": False,
        },
    }
    (OUT_ROOT / "catalog.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(json.dumps({
        "status": "built",
        "items": len(items),
        "png_frames": len(items) * 16,
        "pants": len(PANTS),
        "socks": len(SOCKS),
        "sneakers": len(SNEAKER_COLORS),
        "rain_boots": len(RAIN_BOOTS),
        "winter_boots": len(WINTER_BOOTS),
        "slippers": len(SLIPPERS),
        "sandals": len(SANDALS),
    }, indent=2))


if __name__ == "__main__":
    main()
