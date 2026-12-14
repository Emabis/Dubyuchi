#!/usr/bin/env python3
"""Build the boy clothing fidelity collection on the live toddler poses.

The supplied boards are treated as item-by-item fidelity targets.  Existing
girl/unisex art is used only as a pose/fit mask; no pre-existing PNG is
modified.  Every new item stores its board, cell, construction features,
palette, gender rule, layer slot, and SpriteFrames resources in the modular
catalog.
"""

from __future__ import annotations

import json
import re
from collections import Counter, deque
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
OUT_ROOT = ROOT / "assets" / "clothing" / "modular"
BODY_ROOT = ROOT / "assets" / "animations" / "toddler_walk_fall"
PROOF_ROOT = ROOT / "previews" / "boy_clothing_fidelity"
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
VIEWS = ("front", "back")
BLACK = (0, 0, 0, 255)
TRANSPARENT = (0, 0, 0, 0)
FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

TOP_BOARD = "514e2c14-478d-4541-9a0d-48364cccb108.png"
SHORT_BOARD = "6c685803-52e0-4cf8-aaea-552a38d03f50.png"
JOGGER_BOARD = "1a12f715-801b-4d29-8eb2-90fcbb8fce39.png"
PANTS_BOARD = "60790358-f696-4da0-b5f0-d12f31a14d08.png"
WINTER_BOTTOM_BOARD = "49a1122d-f3e9-42b5-af2e-f8fe1008dbb6.png"
SOCK_BOARD = "9db2e59f-3b70-4539-a837-b20eec1294d5.png"
VELCRO_BOARD = "4fe3124d-57d1-42eb-95f9-dd4b093a7993.png"
LOAFER_BOARD = "ff84aa19-4567-4bc4-8c71-3a890262ad1e.png"
WINTER_BOOT_BOARD = "c47be9dc-53d5-4230-9de7-7eac499bccac.png"
SANDAL_BOARD = "5178f41f-78e3-40c4-abbd-44ef37cde551.png"
SLIPPER_BOARD = "e9858f98-cca6-4bc7-acac-734670a0b612.png"
LACE_BOARD = "baed0088-a733-4175-bf38-42a28d56757b.png"

BOY_PREFIXES = (
    "be", "bf", "bpj", "bsu", "baj", "bwc", "bsh", "bjg", "bpt",
    "bwp", "bs", "bvs", "blo", "bwb", "bsd", "bsp", "bls",
)


def rgba(value: str | tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    if isinstance(value, tuple):
        return value
    value = value.lstrip("#")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4)) + (255,)


def hex_color(value: tuple[int, int, int, int]) -> str:
    return "#%02X%02X%02X" % value[:3]


def mix(value: str, factor: float) -> str:
    red, green, blue, _ = rgba(value)
    if factor < 1.0:
        result = (int(red * factor), int(green * factor), int(blue * factor), 255)
    else:
        result = (
            int(red + (255 - red) * (factor - 1.0)),
            int(green + (255 - green) * (factor - 1.0)),
            int(blue + (255 - blue) * (factor - 1.0)),
            255,
        )
    return hex_color(result)


def slugify(label: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", label.lower()).strip("_")


def style(
    label: str,
    base: str,
    shadow: str,
    accent: str,
    construction: str,
    motif: str = "",
    pattern: str = "",
    hood: str = "",
) -> dict:
    return {
        "label": label,
        "base": base,
        "shadow": shadow,
        "accent": accent,
        "construction": construction,
        "motif": motif,
        "pattern": pattern,
        "hood": hood,
    }


EVERYDAY = [
    style("Green Dino Polo", "#6E9E32", "#3E641D", "#263F18", "polo", "dino"),
    style("Red Car Polo", "#DE4939", "#9B2823", "#1D2532", "polo", "car"),
    style("Blue Stripe Polo", "#4D76BB", "#274A83", "#FFFFFF", "polo", "", "wide_stripes"),
    style("Yellow Rocket Polo", "#F0C334", "#B88218", "#E65B32", "polo", "rocket"),
    style("Navy 01 Sport Polo", "#203651", "#102038", "#F4F4E8", "polo", "number_01"),
    style("White Red 24 Baseball Shirt", "#F3F1E8", "#C9C4B8", "#C33C38", "baseball", "number_24"),
    style("Orange Basketball Polo", "#E6812D", "#A94D18", "#402A19", "polo", "basketball"),
    style("Teal Shark Polo", "#50B6AE", "#247B77", "#E9F2EA", "polo", "shark"),
    style("Green Red R Hero Shirt", "#2E6635", "#183F25", "#F2C72F", "hero", "letter_r", "colorblock"),
    style("Royal Blue Star Polo", "#2E64B4", "#183B78", "#F2D64E", "polo", "star"),
    style("White Red Navy Stripe Polo", "#F2F2E9", "#C8CBD0", "#B63C37", "polo", "", "chest_stripe"),
    style("Sky Sailboat Polo", "#75A9D3", "#3F729D", "#E24F3C", "polo", "sailboat"),
]

FORMAL = [
    style("White Roll-Sleeve Button Shirt", "#F0F0EA", "#C6C8C6", "#A6A49C", "button_shirt"),
    style("Blue Suspenders Bow Shirt", "#7EB1DC", "#436F9D", "#153A63", "suspenders_bow"),
    style("Forest Cable Sweater", "#24543B", "#133323", "#A8C1A8", "cable_sweater"),
    style("Gray Vest Tie Shirt", "#565B5E", "#33373A", "#E9E7DE", "vest_tie"),
    style("Purple Button Shirt", "#7650A0", "#4B2E70", "#D9C8E9", "button_shirt"),
    style("Burgundy Argyle Sweater", "#7B3030", "#4B1B23", "#E3D3B7", "crew_sweater", "", "argyle"),
    style("Cream Cable Turtleneck", "#E8D8B8", "#B8A078", "#FFF2DA", "cable_turtleneck"),
    style("Navy Vest Red Tie", "#25354E", "#121E32", "#B8323C", "vest_tie"),
    style("White Red Bow Suspenders", "#F0EEE6", "#C4C4BF", "#A9242B", "suspenders_bow"),
    style("Forest Plaid Shirt", "#28483D", "#162B27", "#4F6D68", "button_shirt", "", "plaid"),
    style("Blue Cable Sweater Tie", "#6D9FCA", "#3D6E9D", "#203B5D", "sweater_tie"),
    style("White Black Bow Suspenders", "#F2F0E7", "#C7C5BD", "#1F2224", "suspenders_bow"),
]

PAJAMAS = [
    style("Navy Stars Button Pajamas", "#20385F", "#10213D", "#F2D64A", "button_pajamas", "star", "scatter"),
    style("Green Stripe Pajamas", "#87A75D", "#526C37", "#C4D996", "button_pajamas", "", "wide_stripes"),
    style("Blue Plaid Pajamas", "#72A2CD", "#3E6E99", "#D6E8F4", "button_pajamas", "", "plaid"),
    style("Sky Cloud Pajamas", "#83B5DD", "#4D82AE", "#F5F7F2", "button_pajamas", "cloud", "scatter"),
    style("Charcoal Bat Hooded Pajamas", "#4B4E53", "#26292E", "#15171A", "zip_footie", "bat", "", "animal"),
    style("Brown Bear Hooded Pajamas", "#8B5B36", "#57361F", "#D7A267", "button_footie", "bear", "", "animal"),
    style("White Space Footie", "#F1F0E8", "#C8C7C0", "#E7882F", "zip_footie", "rocket", "scatter"),
    style("Navy Moon Stars Pajamas", "#173D73", "#0D254B", "#F1D44C", "crew_pajamas", "moon", "scatter"),
    style("Yellow Bear Footie", "#E9B83D", "#B7771D", "#8A3D20", "zip_footie", "bear", "scatter"),
    style("Teal Dino Footie", "#48B8AE", "#247970", "#246B3D", "zip_footie", "dino", "scatter", "animal"),
    style("Red Black Plaid Pajamas", "#B83632", "#6E1D20", "#16191B", "button_pajamas", "", "plaid"),
    style("Blue Penguin Pajamas", "#6EAADD", "#356E9F", "#F3F5ED", "crew_pajamas", "penguin"),
]

SUMMER = [
    style("White Palm Tank", "#F1F2E9", "#C8C9C2", "#3E8B47", "tank", "palm"),
    style("Green Surf Tank", "#70A92E", "#3F711C", "#F2F0DB", "tank", "surfboard"),
    style("Orange Stripe Tank", "#E87820", "#A74715", "#FFFFFF", "tank", "", "wide_stripes"),
    style("Blue Moon Rashguard", "#2E6FA2", "#174A73", "#CDE5ED", "rashguard", "moon"),
    style("Blue Yellow Floral Shirt", "#278AB2", "#155A78", "#F2C344", "hawaiian", "flower", "scatter"),
    style("Yellow Sunset Tank", "#F1B62E", "#B97916", "#E86C2D", "tank", "sunset"),
    style("Sky Shark Tank", "#7DB5D9", "#447FA5", "#294D64", "tank", "shark"),
    style("Gray Lime Tank", "#62696A", "#3D4344", "#9BD144", "tank"),
    style("Blue Stripe Pocket Tank", "#5C8CC5", "#315F96", "#FFFFFF", "tank_pocket", "", "wide_stripes"),
    style("Orange Sun Rashguard", "#E66D1D", "#A44313", "#F7E9B8", "rashguard", "sun"),
    style("Teal Floral Shirt", "#2B9C91", "#17635F", "#F2D16A", "hawaiian", "flower", "scatter"),
    style("Navy Anchor Tank", "#17385C", "#0C223E", "#F0EEE1", "tank", "anchor"),
]

AUTUMN = [
    style("Red Plaid Flannel", "#B63A31", "#6F201F", "#1D2426", "flannel", "", "plaid"),
    style("Navy Mustard Plaid Flannel", "#29445A", "#172A3B", "#C49A3D", "flannel", "", "plaid"),
    style("Mustard Pocket Overshirt", "#D89B25", "#976419", "#5D451E", "overshirt"),
    style("Cream Sherpa Zip Jacket", "#E7DCC6", "#B7A58A", "#32506C", "sherpa_jacket"),
    style("Denim Sherpa Jacket", "#315E88", "#1B3D61", "#E4D8C2", "denim_jacket"),
    style("Olive Hoodie", "#4B663C", "#2A4127", "#C9D5AD", "hoodie", "", "", "plain"),
    style("Orange Zip Hoodie", "#DF651B", "#9B3D13", "#F5D4A5", "zip_hoodie", "", "", "plain"),
    style("Blue White Plaid Shirt", "#587FA9", "#315679", "#F0F1EC", "flannel", "", "plaid"),
    style("Tan Utility Jacket", "#A87034", "#69421F", "#E1C28A", "utility_jacket"),
    style("Navy Zip Hoodie", "#223D64", "#132640", "#C8CCD4", "zip_hoodie", "", "", "plain"),
    style("Forest Plaid Shirt", "#29493B", "#172D27", "#436960", "flannel", "", "plaid"),
    style("Brown Sherpa Utility Jacket", "#9B6434", "#603B1E", "#E7D5B7", "sherpa_utility"),
]

WINTER_COATS = [
    style("Navy Puffer Coat", "#1E355A", "#10213E", "#6883A6", "puffer_coat"),
    style("Red Puffer Coat", "#CE392F", "#8B211F", "#EF7568", "puffer_coat"),
    style("Charcoal Fur-Hood Parka", "#3B3E42", "#202326", "#E4C99E", "fur_parka", "", "", "fur"),
    style("Blue Fur-Hood Parka", "#356AA2", "#1D4673", "#E6CAA0", "fur_parka", "", "", "fur"),
    style("Black Double-Breasted Peacoat", "#292D31", "#15181C", "#D3A23D", "peacoat"),
    style("Forest Fur Utility Parka", "#315B40", "#1A3927", "#E3C89C", "fur_utility", "", "", "fur"),
    style("Royal Blue Hooded Jacket", "#2763B3", "#173C78", "#A9C7E8", "hooded_jacket", "", "", "plain"),
    style("Gray Orange-Zip Puffer", "#555A5E", "#2D3135", "#E26326", "puffer_coat"),
    style("Red Navy Colorblock Parka", "#B62F2D", "#711E24", "#183656", "colorblock_parka"),
    style("Charcoal Fur Pocket Parka", "#3C3D3E", "#202122", "#E5CA9D", "fur_parka", "", "", "fur"),
    style("Navy Fur Toggle Duffle", "#1E3555", "#102038", "#E4C89A", "toggle_duffle", "", "", "fur"),
    style("Gray Fur Red-Toggle Parka", "#53575A", "#2C3033", "#D74B38", "toggle_parka", "", "", "fur"),
]


SHORTS = [
    style("Tan Button Chino Shorts", "#D8B77A", "#9E7744", "#6D4A27", "chino"),
    style("Royal Blue Drawstring Shorts", "#3972D0", "#1D4892", "#FFFFFF", "drawstring"),
    style("Red Drawstring Shorts", "#E64B3F", "#A6292A", "#7E141B", "drawstring"),
    style("Teal Hibiscus Swim Shorts", "#36B8BB", "#178086", "#FFFFFF", "swim", "flower", "scatter"),
    style("Green Side-Stripe Shorts", "#4DAF45", "#2C792E", "#FFFFFF", "sport"),
    style("Yellow Button Shorts", "#F1C934", "#B98B18", "#75521F", "chino"),
    style("Navy Side-Stripe Shorts", "#243F70", "#14264D", "#FFFFFF", "sport"),
    style("Orange Pull-On Shorts", "#F08A23", "#B55016", "#F4B252", "pull_on"),
    style("Teal Drawstring Shorts", "#32B7B7", "#177F83", "#0B5C64", "drawstring"),
    style("Blue Button Shorts", "#5689D3", "#315E9F", "#244C80", "chino"),
    style("Lime Drawstring Shorts", "#A2CF2F", "#68931A", "#294F1D", "drawstring"),
    style("Navy Shark Swim Shorts", "#234477", "#142B53", "#E7F3F5", "swim", "shark", "scatter"),
]

JOGGERS = [
    style("Mint Drawstring Joggers", "#8ED6B8", "#55A184", "#FFFFFF", "drawstring"),
    style("Blue Cargo Joggers", "#84A9D3", "#4F79A8", "#315881", "cargo"),
    style("Yellow Rain-Cloud Joggers", "#F2CD5A", "#B8962F", "#FFFFFF", "motif", "cloud"),
    style("Teal Stripe-Cuff Joggers", "#50B8B7", "#287F82", "#F0F3E6", "stripe_cuff"),
    style("Sage Drawstring Joggers", "#91A97B", "#5B7450", "#3D5836", "drawstring"),
    style("Lavender Umbrella Joggers", "#BAA9D6", "#806FA7", "#65508E", "motif", "umbrella"),
    style("Aqua Knee-Panel Joggers", "#54C3C2", "#2B8D90", "#A1E2DD", "knee_panel"),
    style("Blue Drop-Pocket Joggers", "#799BD0", "#456B9F", "#FFFFFF", "pocket", "drop"),
    style("Lime Stripe-Cuff Joggers", "#B4D86C", "#749A3C", "#FFFFFF", "stripe_cuff"),
    style("Deep Teal Cargo Joggers", "#367E86", "#1D565D", "#1A4A4F", "cargo"),
    style("Periwinkle Duck Joggers", "#8B8FD9", "#5A5FAE", "#F2C84A", "motif", "duck"),
    style("Mint Yoke Joggers", "#9BD6B8", "#61A184", "#BDE8D2", "yoke"),
]

PANTS = [
    style("Rust Corduroy Rolled Pants", "#A85B22", "#6B3318", "#C77C3B", "corduroy"),
    style("Mustard Corduroy Rolled Pants", "#C99523", "#896117", "#E0B14E", "corduroy"),
    style("Olive Cargo Rolled Pants", "#666C3D", "#3F4428", "#A0875E", "cargo"),
    style("Burgundy Corduroy Rolled Pants", "#833735", "#502121", "#A85B55", "corduroy"),
    style("Tan Cargo Rolled Pants", "#A98355", "#6A5033", "#C3A57A", "cargo"),
    style("Brown Utility Pocket Pants", "#6B4629", "#412819", "#9A6B3D", "utility"),
    style("Navy Drawstring Cuff Pants", "#293C5A", "#17263E", "#F0DFBF", "drawstring"),
    style("Khaki Cargo Rolled Pants", "#9C8765", "#65563E", "#C2AC84", "cargo"),
    style("Olive Pinstripe Rolled Pants", "#4D5A38", "#2F3824", "#73845B", "pinstripe"),
    style("Brown Cargo Drawstring Pants", "#87502C", "#512E1C", "#EFE0C2", "cargo_drawstring"),
    style("Sand Chino Rolled Pants", "#C5AE83", "#8E7958", "#E1CFAB", "chino"),
    style("Charcoal Work-Pocket Pants", "#4D4846", "#2B2928", "#79706B", "work_pocket"),
]

WINTER_BOTTOMS = [
    style("Navy Insulated Cargo Pants", "#243A61", "#142540", "#53698B", "puffer"),
    style("Red Insulated Cargo Pants", "#C63C35", "#83231F", "#E56A60", "puffer_cargo"),
    style("Blue Insulated Overalls", "#5C8DBB", "#345E88", "#D2E7F4", "insulated_overalls"),
    style("Charcoal Insulated Cargo Pants", "#3E434B", "#24282E", "#666C76", "puffer_cargo"),
    style("White Snow Cargo Pants", "#E7EBEB", "#B4C0C8", "#778A9A", "puffer_cargo"),
    style("Olive Zip Insulated Overalls", "#415A39", "#263A25", "#C7CED0", "zip_overalls"),
    style("Navy Knee-Pad Snow Pants", "#213A62", "#132642", "#0D2038", "kneepad"),
    style("Pale Blue Cargo Snow Pants", "#AFC6D8", "#718FA9", "#E5EFF4", "puffer_cargo"),
    style("Blue Reflective Snow Pants", "#3565A2", "#1D4373", "#C8DCEB", "reflective"),
    style("Black Zip Insulated Overalls", "#3C414A", "#22262C", "#AAB2BA", "zip_overalls"),
    style("Red Knee-Pad Snow Pants", "#C73530", "#81211F", "#33383D", "kneepad"),
    style("Forest Reflective Cargo Pants", "#34543B", "#1E3828", "#D6E4DE", "reflective_cargo"),
]

SOCKS = [
    style("Mint Color-Block Ankle Socks", "#F3F2EB", "#BFC7C5", "#62C8B4", "ankle_colorblock"),
    style("Yellow Color-Block Ankle Socks", "#F4F2E8", "#C9C1A8", "#E9BE45", "ankle_colorblock"),
    style("Blue Color-Block Ankle Socks", "#F2F2EC", "#BEC7D1", "#6FA8DD", "ankle_colorblock"),
    style("Red Double-Stripe Crew Socks", "#F4F1E8", "#CBC4BA", "#D9362D", "crew_stripe"),
    style("Blue Double-Stripe Crew Socks", "#F4F1E8", "#C1C7CC", "#2F6BB4", "crew_stripe"),
    style("Navy Double-Stripe Crew Socks", "#F4F1E8", "#C1C5C9", "#203A68", "crew_stripe"),
    style("Green Daisy Crew Socks", "#9DCD58", "#679139", "#FFFFFF", "crew_motif", "flower"),
    style("Pink Heart Crew Socks", "#E890AA", "#B75578", "#FFFFFF", "crew_motif", "heart"),
    style("Lavender Star Crew Socks", "#A88AD4", "#7258A0", "#FFFFFF", "crew_motif", "star"),
    style("Gray Cable-Knit Fold Socks", "#AEB4B7", "#747B80", "#E1E4E4", "fold_cable"),
    style("Tan Cable-Knit Fold Socks", "#CBA46B", "#8D6538", "#E8C993", "fold_cable"),
    style("Navy Cable-Knit Fold Socks", "#355687", "#20375E", "#6681AC", "fold_cable"),
]


VELCRO_COLORS = [
    ("Red", "#DB3D2D", "#8F241F", "#FFFFFF"), ("Blue", "#356BC1", "#1F4589", "#FFFFFF"),
    ("Green", "#6CA93E", "#3F7227", "#F7F4DF"), ("Navy Orange", "#203B64", "#122841", "#F07A21"),
    ("Teal White", "#48BEB7", "#247D7A", "#FFFFFF"), ("Gray", "#888A8A", "#535658", "#D8D9D6"),
    ("Pink", "#EB789C", "#B03E68", "#F9D5DF"), ("Purple", "#8054B4", "#51357E", "#B89AD7"),
    ("Yellow", "#F0BC2E", "#B77917", "#FFF3D1"), ("Black", "#343639", "#17191C", "#777B80"),
    ("White Blue", "#F0F1EC", "#BFC4C7", "#3971C1"), ("Navy Red", "#203B62", "#112742", "#DD3D35"),
    ("Sand", "#C8B38C", "#8A744F", "#EFE7D3"), ("Orange", "#EA7C1B", "#A94912", "#FFD6A4"),
    ("Mint", "#75CEC1", "#3D958D", "#D8F3ED"), ("Pink Teal", "#E85B98", "#A73468", "#3BBEBC"),
    ("Olive", "#62673A", "#3D4126", "#9A9D65"), ("Sky Blue", "#77A9D7", "#466F9E", "#C7DDF0"),
]

LOAFER_COLORS = [
    ("Red", "#D94A31", "#8E2A1D"), ("Navy", "#294464", "#162C46"), ("Green", "#668D3D", "#3E5C28"),
    ("Brown", "#8B5932", "#57341F"), ("Sand", "#D1B582", "#94764E"), ("Black", "#383A3A", "#1B1D1E"),
    ("Gray", "#878A8B", "#55595A"), ("White", "#F0F0EA", "#C5C6C1"), ("Royal Blue", "#3473C5", "#1D4D93"),
    ("Sky", "#67B6DE", "#3D82AB"), ("Mustard", "#DFA32E", "#9A681B"), ("Forest", "#2D5946", "#19382D"),
    ("Pink", "#E97CA0", "#AD486D"), ("Burgundy", "#7B2D42", "#4D1B2B"), ("Slate", "#435B78", "#273A50"),
]

WINTER_BOOT_COLORS = [
    ("Brown", "#8D5A2E", "#57351B", "#E9D8B9"), ("Navy", "#273D63", "#152642", "#CBD3DD"),
    ("Black", "#383A3B", "#1D1F22", "#777A7C"), ("Tan", "#BE8747", "#815527", "#EFE0C5"),
    ("Pink", "#E06091", "#9E355F", "#F2D7E1"), ("Teal", "#3AB8B0", "#207B76", "#E7EEE4"),
    ("Purple", "#7650A8", "#493172", "#C7AEE0"), ("Blue", "#3372C0", "#204A87", "#DCE8F1"),
    ("Charcoal", "#3B3D40", "#202226", "#77797C"), ("Silver", "#AEB8C0", "#737E88", "#EDF1F2"),
    ("Olive", "#637143", "#3E492C", "#E5DDC8"), ("Yellow", "#E5AD27", "#A57015", "#F4E5C1"),
    ("Red", "#C83A31", "#86231F", "#5D6165"), ("Navy Orange", "#233C61", "#142742", "#F07B24"),
    ("White Pink", "#EFECE5", "#C2C0BA", "#E97B9E"), ("Dark Brown", "#6B4327", "#402718", "#E2D0B4"),
    ("Pale Blue", "#8FB8DA", "#587FA3", "#E6EDF0"), ("Mint", "#7FCDA8", "#4A9876", "#EDF0E4"),
    ("Magenta", "#C84F83", "#8B2B57", "#EFD7DF"), ("Cream", "#E8DAC1", "#B19A77", "#F6EFE1"),
]

SANDAL_COLORS = [
    ("Red", "#CE4930", "#872A1D"), ("Blue", "#3A6FBC", "#214B87"), ("Green", "#70A844", "#426D2B"),
    ("Brown", "#9B6537", "#61401F"), ("Navy", "#2B466B", "#172D49"), ("Cream", "#D9C49A", "#9D835B"),
    ("Pink", "#EA789E", "#AF456B"), ("Lavender", "#9A79C6", "#654C92"), ("Yellow", "#E8B12C", "#A87517"),
    ("Black", "#393A3A", "#1B1D1E"), ("White", "#EEEDE7", "#C5C4BF"), ("Orange", "#DF7C24", "#994813"),
    ("Teal", "#42BBAE", "#267E77"), ("Bright Orange", "#EF851C", "#A84D11"), ("Olive", "#697044", "#41472C"),
]

SLIPPER_ANIMALS = [
    ("Bear", "#A8753D", "#684526", "bear"), ("Cat", "#858B91", "#4D5358", "cat"),
    ("Bunny", "#ECAFBF", "#B96982", "bunny"), ("Panda", "#E9E7DF", "#2E3134", "panda"),
    ("Lion", "#D28A28", "#8D551C", "lion"), ("Dinosaur", "#7FAE51", "#4C7532", "dino"),
    ("Elephant", "#7AA8CD", "#496F95", "elephant"), ("Tiger", "#DD7823", "#934618", "tiger"),
    ("Lamb", "#EEE8D8", "#BCA98A", "lamb"), ("Unicorn", "#E9A0C0", "#8D5AAE", "unicorn"),
    ("Puppy", "#C69B64", "#7E5B35", "dog"), ("Frog", "#76AF3F", "#467526", "frog"),
    ("Penguin", "#424A52", "#23292F", "penguin"), ("Chick", "#E7BC35", "#A7781C", "duck"),
    ("Seal", "#7FA9C5", "#4A728F", "seal"), ("Hedgehog", "#9A6A42", "#5D3B28", "hedgehog"),
    ("Koala", "#8E969B", "#555D61", "koala"), ("Fox", "#D87928", "#8B4219", "fox"),
    ("Rabbit", "#D7BE91", "#997648", "bunny"), ("Bat", "#68418A", "#3C2756", "bat"),
    ("Cow", "#ECE8DE", "#33363A", "cow"), ("Dragon", "#3BA5A1", "#21716E", "dragon"),
    ("Moose", "#987047", "#5F432B", "moose"), ("Pig", "#E89EAA", "#B45F71", "pig"),
]

LACE_COLORS = [
    ("Black White", "#30343A", "#181C20", "#F0F0EB"), ("Black Saddle", "#34383C", "#191D21", "#FFFFFF"),
    ("Navy", "#23436A", "#142D4A", "#F2F0E8"), ("Burgundy", "#963A3B", "#5D2226", "#F2F0E7"),
    ("Green", "#3D8052", "#245134", "#F2F0E7"), ("White", "#F0F0EA", "#C8C9C5", "#D9D9D4"),
    ("Brown", "#79502F", "#49301F", "#F3F0E5"), ("Brown White", "#89613C", "#583B25", "#F1EFE5"),
    ("Gray", "#8B8E91", "#575A5E", "#F4F2EB"), ("Blue White", "#3E70B8", "#234B87", "#F3F1E9"),
    ("Royal Blue", "#315FA5", "#1B4179", "#F3F1E9"), ("Red", "#D44335", "#902720", "#F3F1E9"),
    ("Tan", "#B39568", "#745B3B", "#F3F0E7"), ("Forest", "#315B45", "#1B3A2C", "#EEECE1"),
    ("Dark Green", "#294B3B", "#173026", "#F1EFE5"), ("Purple", "#69469B", "#402B6B", "#F2F0E8"),
    ("Camel", "#A47C4F", "#6C4E30", "#F1EEE4"), ("Cream", "#D8C7A6", "#A28D68", "#F5F1E8"),
]


TEMPLATE_ROOTS = {
    "short_top": ROOT / "assets/clothing/tshirts/01_red",
    "long_top": ROOT / "assets/clothing/seasonal/sl04_peach_stripe_pajamas",
    "light_jacket": ROOT / "assets/clothing/seasonal/rc04_cyan_zip_raincoat",
    "winter_coat": ROOT / "assets/clothing/seasonal/wi05_navy_double_breasted_coat",
    "shorts": OUT_ROOT / "gsh01_frayed_denim",
    "joggers": OUT_ROOT / "gp01_navy_drawstring",
    "pants": OUT_ROOT / "gj01_classic_blue_cuff",
    "winter_pants": OUT_ROOT / "gwo01_navy_kneepad",
    "overall_lower": OUT_ROOT / "gov01_blue_classic",
    "overall_upper": OUT_ROOT / "gov01_blue_classic/upper",
    "socks": OUT_ROOT / "gs01_white",
    "sneaker": OUT_ROOT / "sn16_red_velcro",
    "loafer": OUT_ROOT / "sl01_cream_fur",
    "winter_boot": OUT_ROOT / "wb01_red_fur",
    "sandal": OUT_ROOT / "sd03_yellow_buckle",
    "slipper": OUT_ROOT / "sl04_tan_bear",
}


def template_image(template: str, view: str, pose: str) -> Image.Image:
    return Image.open(TEMPLATE_ROOTS[template] / view / f"{pose}.png").convert("RGBA")


def body_alpha(pose: str) -> Image.Image:
    return Image.open(BODY_ROOT / f"{pose}.png").convert("RGBA").getchannel("A")


def waist_y(view: str, pose: str) -> int:
    bbox = template_image("pants", view, pose).getchannel("A").getbbox()
    return bbox[1] if bbox else 40


def source_mask(template: str, view: str, pose: str) -> Image.Image:
    if template == "pajamas":
        top = template_image("long_top", view, pose).getchannel("A")
        bottom = template_image("joggers", view, pose).getchannel("A")
        return ImageChops.lighter(top, bottom)
    image = template_image(template, view, pose)
    mask = image.getchannel("A")
    if template == "long_top":
        cutoff = waist_y(view, pose) + 1
        for y in range(cutoff, 64):
            for x in range(64):
                mask.putpixel((x, y), 0)
    elif template == "light_jacket":
        cutoff = min(63, waist_y(view, pose) + 7)
        for y in range(cutoff, 64):
            for x in range(64):
                mask.putpixel((x, y), 0)
    return mask


def components(mask: Image.Image) -> list[list[tuple[int, int]]]:
    remaining = {
        (x, y) for y in range(mask.height) for x in range(mask.width)
        if mask.getpixel((x, y))
    }
    result: list[list[tuple[int, int]]] = []
    while remaining:
        queue = deque([remaining.pop()])
        current: list[tuple[int, int]] = []
        while queue:
            point = queue.popleft()
            current.append(point)
            x, y = point
            for neighbor in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if neighbor in remaining:
                    remaining.remove(neighbor)
                    queue.append(neighbor)
        result.append(current)
    return sorted(result, key=len, reverse=True)


def augment_slipper_mask(mask: Image.Image) -> Image.Image:
    result = mask.copy()
    for part in components(mask)[:2]:
        y0 = min(y for _, y in part)
        top_pixels = sorted(x for x, y in part if y == y0)
        if not top_pixels:
            continue
        # Extend directly above an existing top-row pixel so each ear remains
        # physically attached to its slipper rather than becoming loose dots.
        for x in (top_pixels[0], top_pixels[-1]):
            if 0 <= y0 - 1 < 64:
                result.putpixel((x, y0 - 1), 255)
    return result


def tank_mask(mask: Image.Image) -> Image.Image:
    result = mask.copy()
    bbox = mask.getbbox()
    if not bbox:
        return result
    x0, y0, x1, y1 = bbox
    cx = (x0 + x1 - 1) // 2
    for y in range(y0, min(y0 + 10, y1)):
        for x in range(x0, x1):
            if abs(x - cx) > 9:
                result.putpixel((x, y), 0)
    return result


def border_pixel(mask: Image.Image, x: int, y: int) -> bool:
    if not mask.getpixel((x, y)):
        return False
    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
        if nx < 0 or ny < 0 or nx >= 64 or ny >= 64 or not mask.getpixel((nx, ny)):
            return True
    return False


def paint_mask(mask: Image.Image, base: str, shadow: str) -> Image.Image:
    result = Image.new("RGBA", (64, 64), TRANSPARENT)
    bbox = mask.getbbox()
    if not bbox:
        return result
    x0, y0, x1, y1 = bbox
    cx = (x0 + x1 - 1) / 2.0
    base_color = rgba(base)
    shadow_color = rgba(shadow)
    for y in range(y0, y1):
        for x in range(x0, x1):
            if not mask.getpixel((x, y)):
                continue
            if border_pixel(mask, x, y):
                result.putpixel((x, y), BLACK)
            elif x < cx - 5 or y >= y0 + int((y1 - y0) * 0.78):
                result.putpixel((x, y), shadow_color)
            else:
                result.putpixel((x, y), base_color)
    return result


class PixelPainter:
    def __init__(self, image: Image.Image, mask: Image.Image):
        self.image = image
        self.mask = mask

    def point(self, x: int, y: int, value: str | tuple[int, int, int, int]) -> None:
        if 0 <= x < 64 and 0 <= y < 64 and self.mask.getpixel((x, y)):
            self.image.putpixel((x, y), rgba(value))

    def points(self, values: list[tuple[int, int]], color: str | tuple[int, int, int, int]) -> None:
        for x, y in values:
            self.point(x, y, color)

    def hline(self, x0: int, x1: int, y: int, color: str | tuple[int, int, int, int]) -> None:
        for x in range(min(x0, x1), max(x0, x1) + 1):
            self.point(x, y, color)

    def vline(self, x: int, y0: int, y1: int, color: str | tuple[int, int, int, int]) -> None:
        for y in range(min(y0, y1), max(y0, y1) + 1):
            self.point(x, y, color)

    def rect(self, x0: int, y0: int, x1: int, y1: int, color: str | tuple[int, int, int, int], fill: bool = False) -> None:
        if fill:
            for y in range(y0, y1 + 1):
                self.hline(x0, x1, y, color)
        else:
            self.hline(x0, x1, y0, color)
            self.hline(x0, x1, y1, color)
            self.vline(x0, y0, y1, color)
            self.vline(x1, y0, y1, color)

    def diag(self, x0: int, y0: int, x1: int, y1: int, color: str | tuple[int, int, int, int]) -> None:
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for step in range(steps + 1):
            x = round(x0 + (x1 - x0) * step / steps)
            y = round(y0 + (y1 - y0) * step / steps)
            self.point(x, y, color)


def frame_box(mask: Image.Image) -> tuple[int, int, int, int, int]:
    bbox = mask.getbbox() or (0, 0, 1, 1)
    x0, y0, x1, y1 = bbox
    return x0, y0, x1, y1, (x0 + x1 - 1) // 2


def draw_icon(p: PixelPainter, icon: str, cx: int, cy: int, color: str) -> None:
    accent = color
    dark = BLACK
    if icon in {"star", "flower", "sun", "moon", "heart", "drop"}:
        shapes = {
            "star": [(0, -2), (-1, 0), (-2, 0), (-1, 1), (0, 2), (1, 1), (2, 0), (1, 0)],
            "flower": [(0, -1), (-1, 0), (1, 0), (0, 1)],
            "sun": [(0, 0), (0, -2), (0, 2), (-2, 0), (2, 0), (-1, -1), (1, -1), (-1, 1), (1, 1)],
            "moon": [(0, -2), (-1, -1), (-1, 0), (-1, 1), (0, 2), (1, 1)],
            "heart": [(-1, -1), (1, -1), (-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0), (-1, 1), (0, 1), (1, 1), (0, 2)],
            "drop": [(0, -2), (-1, 0), (0, 0), (1, 0), (0, 1)],
        }
        p.points([(cx + dx, cy + dy) for dx, dy in shapes[icon]], accent)
        return
    if icon in {"number_01", "number_24", "letter_r"}:
        if icon == "letter_r":
            p.vline(cx - 1, cy - 2, cy + 2, accent)
            p.hline(cx - 1, cx + 1, cy - 2, accent)
            p.point(cx + 1, cy - 1, accent)
            p.point(cx, cy, accent)
            p.point(cx + 1, cy + 1, accent)
            p.point(cx + 2, cy + 2, accent)
        else:
            p.vline(cx - 2, cy - 2, cy + 2, accent)
            p.vline(cx + 1, cy - 2, cy + 2, accent)
            if icon == "number_24":
                p.hline(cx, cx + 2, cy - 2, accent)
                p.hline(cx, cx + 2, cy, accent)
        return
    # Compact readable silhouettes for garment motifs.
    if icon in {"car", "sailboat", "surfboard", "rocket", "anchor", "basketball", "palm", "sunset"}:
        if icon == "car":
            p.rect(cx - 3, cy - 1, cx + 3, cy + 1, accent, True)
            p.points([(cx - 2, cy + 2), (cx + 2, cy + 2)], dark)
        elif icon == "sailboat":
            p.diag(cx, cy - 3, cx, cy + 1, accent)
            p.diag(cx, cy - 2, cx + 3, cy + 1, accent)
            p.hline(cx - 3, cx + 3, cy + 2, accent)
        elif icon == "surfboard":
            p.vline(cx - 1, cy - 3, cy + 3, accent)
            p.vline(cx + 1, cy - 3, cy + 3, accent)
            p.point(cx, cy - 4, accent)
            p.point(cx, cy + 4, accent)
        elif icon == "rocket":
            p.vline(cx, cy - 3, cy + 2, accent)
            p.points([(cx - 1, cy - 2), (cx + 1, cy - 2), (cx - 1, cy + 1), (cx + 1, cy + 1), (cx, cy + 3)], accent)
        elif icon == "anchor":
            p.vline(cx, cy - 3, cy + 2, accent)
            p.hline(cx - 3, cx + 3, cy + 1, accent)
            p.points([(cx - 3, cy), (cx + 3, cy), (cx - 2, cy + 2), (cx + 2, cy + 2)], accent)
        elif icon == "basketball":
            p.rect(cx - 2, cy - 2, cx + 2, cy + 2, accent, False)
            p.vline(cx, cy - 2, cy + 2, dark)
            p.hline(cx - 2, cx + 2, cy, dark)
        elif icon == "palm":
            p.vline(cx, cy - 1, cy + 3, accent)
            p.diag(cx, cy - 1, cx - 3, cy - 3, accent)
            p.diag(cx, cy - 1, cx + 3, cy - 3, accent)
            p.hline(cx - 2, cx + 2, cy - 2, accent)
        else:
            p.hline(cx - 3, cx + 3, cy + 2, accent)
            p.points([(cx - 2, cy), (cx - 1, cy - 1), (cx, cy - 2), (cx + 1, cy - 1), (cx + 2, cy)], accent)
        return
    if icon in {"shark", "dino", "bear", "penguin", "bat", "umbrella", "duck", "cloud"}:
        p.hline(cx - 2, cx + 2, cy, accent)
        p.hline(cx - 1, cx + 1, cy - 1, accent)
        if icon in {"shark", "dino"}:
            p.points([(cx - 3, cy), (cx + 3, cy), (cx, cy - 2), (cx + 2, cy + 1)], accent)
        elif icon == "bear":
            p.points([(cx - 2, cy - 2), (cx + 2, cy - 2), (cx, cy + 1)], accent)
        elif icon == "penguin":
            p.vline(cx, cy - 2, cy + 2, accent)
            p.points([(cx - 1, cy + 1), (cx + 1, cy + 1)], accent)
        elif icon == "bat":
            p.points([(cx - 3, cy - 1), (cx - 2, cy + 1), (cx + 2, cy + 1), (cx + 3, cy - 1)], accent)
        elif icon == "umbrella":
            p.hline(cx - 3, cx + 3, cy - 1, accent)
            p.points([(cx - 2, cy - 2), (cx, cy - 3), (cx + 2, cy - 2)], accent)
            p.vline(cx, cy, cy + 2, accent)
        elif icon == "duck":
            p.points([(cx - 2, cy - 1), (cx - 1, cy - 2), (cx + 2, cy), (cx + 3, cy)], accent)
        elif icon == "cloud":
            p.points([(cx - 2, cy), (cx - 1, cy - 1), (cx, cy), (cx + 1, cy - 1), (cx + 2, cy)], accent)
        return
    # Animal slipper face: contrasting ears/muzzle plus black eyes/nose remain
    # legible at game scale instead of collapsing into a generic foot block.
    p.points([(cx - 2, cy - 2), (cx + 2, cy - 2), (cx, cy + 1)], accent)
    p.points([(cx - 2, cy - 1), (cx + 2, cy - 1), (cx, cy)], dark)


def ensure_detail_color(image: Image.Image, mask: Image.Image, color: str) -> None:
    target = rgba(color)
    if any(pixel == target for pixel in image.get_flattened_data()):
        return
    # A construction color must survive in every moving frame. Select the
    # most central non-outline fabric pixel so the repair never grows or moves
    # the approved garment silhouette.
    bbox = mask.getbbox()
    if not bbox:
        return
    cx = (bbox[0] + bbox[2] - 1) / 2.0
    cy = (bbox[1] + bbox[3] - 1) / 2.0
    candidates = [
        (abs(x - cx) + abs(y - cy), x, y)
        for y in range(bbox[1], bbox[3])
        for x in range(bbox[0], bbox[2])
        if mask.getpixel((x, y)) and not border_pixel(mask, x, y)
    ]
    if candidates:
        _, x, y = min(candidates)
        image.putpixel((x, y), target)


def draw_pattern(p: PixelPainter, mask: Image.Image, pattern: str, motif: str, accent: str) -> None:
    x0, y0, x1, y1, cx = frame_box(mask)
    if pattern == "wide_stripes":
        for y in range(y0 + 4, y1 - 1, 4):
            p.hline(x0 + 2, x1 - 3, y, accent)
    elif pattern == "chest_stripe":
        p.hline(x0 + 2, x1 - 3, y0 + 9, accent)
        p.hline(x0 + 2, x1 - 3, y0 + 10, accent)
    elif pattern == "plaid":
        for y in range(y0 + 4, y1 - 1, 5):
            p.hline(x0 + 1, x1 - 2, y, accent)
        for x in range(x0 + 4, x1 - 1, 6):
            p.vline(x, y0 + 1, y1 - 2, accent)
    elif pattern == "argyle":
        for y in range(y0 + 5, y1 - 2, 6):
            for x in range(x0 + 4, x1 - 2, 6):
                p.points([(x, y - 1), (x - 1, y), (x + 1, y), (x, y + 1)], accent)
    elif pattern in {"scatter", "colorblock"} and motif:
        positions = [(cx - 5, y0 + 8), (cx + 5, y0 + 12), (cx, y0 + 17), (cx - 4, y1 - 5), (cx + 5, y1 - 4)]
        for px, py in positions:
            draw_icon(p, motif, px, py, accent)


def draw_top_details(image: Image.Image, mask: Image.Image, item: dict, view: str) -> None:
    p = PixelPainter(image, mask)
    x0, y0, x1, y1, cx = frame_box(mask)
    accent = item["accent"]
    shadow = item["shadow"]
    construction = item["construction"]
    pattern = item.get("pattern", "")
    motif = item.get("motif", "")
    draw_pattern(p, mask, pattern, motif, accent)
    if view == "back":
        p.hline(cx - 5, cx + 5, y0 + 3, shadow)
        if construction in {"puffer_coat", "colorblock_parka"}:
            for y in range(y0 + 6, y1 - 2, 5):
                p.hline(x0 + 2, x1 - 3, y, shadow)
        if "jacket" in construction or "parka" in construction or "coat" in construction or "duffle" in construction:
            p.vline(cx, y0 + 4, y1 - 3, shadow)
        return
    # Neckline and closure language.
    if construction in {"polo", "baseball", "button_shirt", "flannel", "overshirt", "hawaiian"}:
        p.diag(cx - 5, y0 + 1, cx - 1, y0 + 4, accent)
        p.diag(cx + 5, y0 + 1, cx + 1, y0 + 4, accent)
        p.vline(cx, y0 + 3, min(y1 - 3, y0 + 13), shadow)
        for y in range(y0 + 5, min(y1 - 2, y0 + 14), 3):
            p.point(cx + 1, y, accent)
    elif construction in {"suspenders_bow", "vest_tie", "sweater_tie"}:
        p.diag(cx - 5, y0 + 2, cx, y0 + 7, accent)
        p.diag(cx + 5, y0 + 2, cx, y0 + 7, accent)
        if construction == "suspenders_bow":
            p.points([(cx - 2, y0 + 5), (cx - 1, y0 + 4), (cx, y0 + 5), (cx + 1, y0 + 4), (cx + 2, y0 + 5)], accent)
            p.vline(cx - 5, y0 + 6, y1 - 3, shadow)
            p.vline(cx + 5, y0 + 6, y1 - 3, shadow)
        else:
            p.points([(cx, y0 + 5), (cx - 1, y0 + 7), (cx, y0 + 10), (cx + 1, y0 + 7)], accent)
    elif "turtleneck" in construction:
        p.hline(cx - 5, cx + 5, y0 + 2, accent)
        p.hline(cx - 4, cx + 4, y0 + 3, shadow)
    else:
        p.hline(cx - 4, cx + 4, y0 + 2, accent)

    if "cable" in construction:
        for y in range(y0 + 5, y1 - 2, 2):
            p.point(cx - (y % 4 == 0), y, accent)
            p.point(cx + 3, y, shadow)
    if construction in {"hoodie", "zip_hoodie", "hooded_jacket"}:
        p.diag(cx - 5, y0 + 2, cx - 2, y0 + 5, shadow)
        p.diag(cx + 5, y0 + 2, cx + 2, y0 + 5, shadow)
        p.vline(cx - 2, y0 + 5, y0 + 9, accent)
        p.vline(cx + 2, y0 + 5, y0 + 9, accent)
        if "zip" in construction:
            p.vline(cx, y0 + 5, y1 - 2, accent)
    if construction in {"denim_jacket", "utility_jacket", "sherpa_utility", "fur_utility", "sherpa_jacket"}:
        p.vline(cx, y0 + 4, y1 - 2, accent)
        p.rect(x0 + 4, y0 + 10, x0 + 8, y0 + 14, shadow)
        p.rect(x1 - 9, y0 + 10, x1 - 5, y0 + 14, shadow)
        p.hline(x0 + 3, x1 - 4, y1 - 3, shadow)
    if construction in {"puffer_coat", "colorblock_parka"}:
        for y in range(y0 + 6, y1 - 2, 5):
            p.hline(x0 + 2, x1 - 3, y, shadow)
        p.vline(cx, y0 + 3, y1 - 2, accent)
    if construction in {"fur_parka", "fur_utility", "toggle_parka", "toggle_duffle"}:
        p.hline(cx - 6, cx + 6, y0 + 2, accent)
        p.vline(cx, y0 + 4, y1 - 2, shadow)
        p.rect(x0 + 4, y1 - 10, x0 + 8, y1 - 5, shadow)
        p.rect(x1 - 9, y1 - 10, x1 - 5, y1 - 5, shadow)
    if construction == "peacoat":
        for y in (y0 + 8, y0 + 12, y0 + 16):
            p.points([(cx - 3, y), (cx + 3, y)], accent)
        p.diag(cx - 5, y0 + 2, cx - 1, y0 + 7, shadow)
        p.diag(cx + 5, y0 + 2, cx + 1, y0 + 7, shadow)
    if "toggle" in construction:
        for y in range(y0 + 8, y1 - 3, 5):
            p.hline(cx - 3, cx + 3, y, accent)
            p.points([(cx - 3, y - 1), (cx + 3, y + 1)], shadow)
    if construction == "tank_pocket":
        p.rect(cx + 3, y0 + 8, cx + 7, y0 + 12, shadow)
    if motif and pattern != "scatter":
        draw_icon(p, motif, cx, min(y1 - 5, y0 + 12), accent)
    # Construction hems/cuffs stay present on every pose.
    p.hline(x0 + 2, x1 - 3, y1 - 2, shadow)


def draw_bottom_details(image: Image.Image, mask: Image.Image, item: dict, view: str) -> None:
    p = PixelPainter(image, mask)
    x0, y0, x1, y1, cx = frame_box(mask)
    shadow, accent = item["shadow"], item["accent"]
    construction = item["construction"]
    p.hline(x0 + 2, x1 - 3, y0 + 2, shadow)
    if view == "front":
        if "drawstring" in construction or construction in {"sport", "swim", "pull_on"}:
            p.points([(cx - 1, y0 + 2), (cx + 1, y0 + 2)], accent)
            p.vline(cx - 1, y0 + 3, y0 + 6, accent)
            p.vline(cx + 1, y0 + 3, y0 + 6, accent)
        else:
            p.point(cx, y0 + 2, accent)
            p.vline(cx, y0 + 3, min(y1 - 4, y0 + 10), shadow)
        if construction in {"chino", "corduroy", "pinstripe", "work_pocket", "utility"}:
            p.diag(x0 + 3, y0 + 4, x0 + 6, y0 + 7, shadow)
            p.diag(x1 - 4, y0 + 4, x1 - 7, y0 + 7, shadow)
    else:
        p.hline(cx - 5, cx + 5, y0 + 4, shadow)
    if construction in {"cargo", "cargo_drawstring", "puffer_cargo", "reflective_cargo", "utility", "work_pocket"}:
        py = y0 + max(7, (y1 - y0) // 2)
        p.rect(x0 + 2, py, x0 + 7, min(y1 - 4, py + 5), shadow)
        p.rect(x1 - 8, py, x1 - 3, min(y1 - 4, py + 5), shadow)
        p.points([(x0 + 4, py + 1), (x1 - 5, py + 1)], accent)
    if construction in {"puffer", "puffer_cargo", "insulated_overalls"}:
        for y in range(y0 + 7, y1 - 3, 5):
            p.hline(x0 + 2, x1 - 3, y, shadow)
    if construction in {"kneepad", "knee_panel"}:
        py = y0 + max(9, int((y1 - y0) * 0.55))
        p.rect(x0 + 4, py, cx - 2, min(y1 - 4, py + 5), accent, True)
        p.rect(cx + 2, py, x1 - 5, min(y1 - 4, py + 5), accent, True)
    if construction in {"reflective", "reflective_cargo", "stripe_cuff", "sport"}:
        p.hline(x0 + 2, cx - 2, y1 - 4, accent)
        p.hline(cx + 2, x1 - 3, y1 - 4, accent)
    if construction in {"corduroy", "pinstripe"}:
        for x in range(x0 + 4, x1 - 3, 4):
            p.vline(x, y0 + 3, y1 - 3, accent)
    motif = item.get("motif", "")
    if motif:
        draw_icon(p, motif, cx + 5, y0 + 10, accent)
        if item.get("pattern") == "scatter":
            draw_icon(p, motif, cx - 5, y0 + 14, accent)
    p.hline(x0 + 2, cx - 2, y1 - 3, shadow)
    p.hline(cx + 2, x1 - 3, y1 - 3, shadow)


def draw_overall_upper(image: Image.Image, mask: Image.Image, item: dict, view: str) -> None:
    p = PixelPainter(image, mask)
    x0, y0, x1, y1, cx = frame_box(mask)
    accent, shadow = item["accent"], item["shadow"]
    p.vline(cx - 6, y0 + 1, y1 - 2, shadow)
    p.vline(cx + 6, y0 + 1, y1 - 2, shadow)
    p.points([(cx - 6, y0 + 3), (cx + 6, y0 + 3)], accent)
    if view == "front":
        p.rect(cx - 5, y0 + 7, cx + 5, y1 - 3, shadow)
        p.rect(cx - 3, y0 + 9, cx + 3, y0 + 13, item["base"], True)
        p.point(cx, y0 + 10, accent)
        if "zip" in item["construction"]:
            p.vline(cx, y0 + 5, y1 - 2, accent)
    else:
        p.diag(cx - 6, y0 + 2, cx + 4, y1 - 2, shadow)
        p.diag(cx + 6, y0 + 2, cx - 4, y1 - 2, shadow)


def draw_sock_details(image: Image.Image, mask: Image.Image, item: dict) -> None:
    p = PixelPainter(image, mask)
    for part in components(mask)[:2]:
        x0, x1 = min(x for x, _ in part), max(x for x, _ in part)
        y0, y1 = min(y for _, y in part), max(y for _, y in part)
        cx = (x0 + x1) // 2
        construction = item["construction"]
        if construction == "ankle_colorblock":
            p.hline(x0 + 1, x1 - 1, y1 - 2, item["accent"])
            p.points([(x0 + 1, y1 - 1), (x1 - 1, y1 - 1)], item["accent"])
        elif construction == "crew_stripe":
            p.hline(x0 + 1, x1 - 1, y0 + 2, item["accent"])
            p.hline(x0 + 1, x1 - 1, y0 + 4, item["accent"])
        elif construction == "crew_motif":
            draw_icon(p, item["motif"], cx, y0 + 4, item["accent"])
        elif construction == "fold_cable":
            p.hline(x0 + 1, x1 - 1, y0 + 2, item["accent"])
            for y in range(y0 + 4, y1 - 1, 2):
                p.point(cx - (y % 4 == 0), y, item["accent"])


def draw_footwear_details(image: Image.Image, mask: Image.Image, item: dict, category: str) -> None:
    p = PixelPainter(image, mask)
    for part in components(mask)[:2]:
        x0, x1 = min(x for x, _ in part), max(x for x, _ in part)
        y0, y1 = min(y for _, y in part), max(y for _, y in part)
        cx = (x0 + x1) // 2
        accent, shadow = item["accent"], item["shadow"]
        if category in {"boy_velcro_sneakers", "boy_lace_sneakers"}:
            p.hline(x0 + 2, x1 - 2, y0 + 2, shadow)  # opening
            p.hline(x0 + 1, x1 - 1, y1 - 2, accent)  # sole
            p.hline(x0 + 1, x1 - 1, y1 - 1, accent)
            p.rect(x1 - 4, y0 + 4, x1 - 2, y1 - 3, accent, True)  # toe cap
            if category == "boy_velcro_sneakers":
                p.hline(cx - 3, cx + 2, y0 + 4, accent)
                p.hline(cx - 3, cx + 2, y0 + 6, accent)
            else:
                p.diag(cx - 2, y0 + 3, cx + 2, y0 + 6, accent)
                p.diag(cx + 2, y0 + 3, cx - 2, y0 + 6, accent)
                p.diag(cx - 2, y0 + 6, cx + 2, y0 + 8, accent)
        elif category == "boy_loafers":
            p.hline(x0 + 2, x1 - 2, y0 + 2, shadow)
            p.diag(cx - 2, y0 + 3, cx + 1, y0 + 6, accent)
            p.hline(x0 + 1, x1 - 1, y1 - 2, accent)
            p.point(cx, y0 + 5, shadow)
        elif category == "boy_winter_boots":
            p.hline(x0 + 1, x1 - 1, y0 + 2, accent)
            p.hline(x0 + 2, x1 - 2, y0 + 3, accent)
            p.vline(cx - 1, y0 + 5, y1 - 4, shadow)
            p.hline(x0 + 1, x1 - 1, y1 - 2, shadow)
            p.hline(x0 + 1, x1 - 1, y1 - 1, BLACK)
            p.hline(cx - 2, cx + 2, y0 + 6, accent)
            p.hline(cx - 2, cx + 2, y0 + 8, accent)
        elif category == "boy_sandals":
            p.hline(x0 + 1, x1 - 1, y1 - 2, accent)
            p.vline(cx, y0 + 2, y1 - 3, item["base"])
            p.diag(x0 + 2, y0 + 3, x1 - 2, y0 + 6, item["base"])
            p.rect(cx - 1, y0 + 3, cx + 1, y0 + 5, accent)
        elif category == "boy_slippers":
            p.hline(x0 + 2, x1 - 2, y0 + 2, shadow)
            draw_icon(p, item["motif"], cx, min(y1 - 3, y0 + 6), accent)


def sprite_frames_text(item_id: str, view: str, subdir: str = "") -> str:
    prefix = f"/{subdir.strip('/')}" if subdir else ""
    resources = [
        f'[ext_resource type="Texture2D" path="res://assets/clothing/modular/{item_id}{prefix}/{view}/{pose}.png" id="{index}_{view}_{pose}"]'
        for index, pose in enumerate(POSES, start=1)
    ]
    refs = [f'ExtResource("{index + 1}_{view}_{pose}")' for index, pose in enumerate(POSES)]
    return "\n".join([
        '[gd_resource type="SpriteFrames" load_steps=9 format=3]', '', *resources, '', '[resource]',
        'animations = [{', '"frames": [{', '"duration": 1.0,', f'"texture": {refs[3]}', '}, {',
        '"duration": 1.0,', f'"texture": {refs[4]}', '}, {', '"duration": 1.0,', f'"texture": {refs[5]}',
        '}, {', '"duration": 1.0,', f'"texture": {refs[6]}', '}, {', '"duration": 1.0,', f'"texture": {refs[7]}',
        '}],', '"loop": false,', '"name": &"fall",', '"speed": 7.0', '}, {', '"frames": [{', '"duration": 1.0,',
        f'"texture": {refs[1]}', '}],', '"loop": true,', '"name": &"idle",', '"speed": 1.0', '}, {',
        '"frames": [{', '"duration": 1.0,', f'"texture": {refs[0]}', '}, {', '"duration": 1.0,',
        f'"texture": {refs[1]}', '}, {', '"duration": 1.0,', f'"texture": {refs[2]}', '}, {',
        '"duration": 1.0,', f'"texture": {refs[1]}', '}],', '"loop": true,', '"name": &"walk",', '"speed": 6.0', '}]', ''
    ])


def hood_frames_text(item_id: str, view: str) -> str:
    resources = [
        f'[ext_resource type="Texture2D" path="res://assets/clothing/modular/{item_id}/hood/{view}_stage_{stage}.png" id="{stage + 1}_{view}_stage_{stage}"]'
        for stage in range(4)
    ]
    return "\n".join([
        '[gd_resource type="SpriteFrames" load_steps=5 format=3]', '', *resources, '', '[resource]',
        'animations = [{', '"frames": [{', '"duration": 1.0,', f'"texture": ExtResource("4_{view}_stage_3")', '}, {',
        '"duration": 1.0,', f'"texture": ExtResource("3_{view}_stage_2")', '}, {', '"duration": 1.0,',
        f'"texture": ExtResource("2_{view}_stage_1")', '}, {', '"duration": 1.0,',
        f'"texture": ExtResource("1_{view}_stage_0")', '}],', '"loop": false,', '"name": &"hood_down",',
        '"speed": 8.0', '}, {', '"frames": [{', '"duration": 1.0,', f'"texture": ExtResource("1_{view}_stage_0")',
        '}, {', '"duration": 1.0,', f'"texture": ExtResource("2_{view}_stage_1")', '}, {', '"duration": 1.0,',
        f'"texture": ExtResource("3_{view}_stage_2")', '}, {', '"duration": 1.0,',
        f'"texture": ExtResource("4_{view}_stage_3")', '}],', '"loop": false,', '"name": &"hood_up",',
        '"speed": 8.0', '}]', ''
    ])


def recolor_existing(source: Image.Image, base: str, shadow: str, accent: str, preserve_light: bool = False) -> Image.Image:
    alpha = source.getchannel("A")
    result = paint_mask(alpha, base, shadow)
    if preserve_light:
        for x, y in [(x, y) for y in range(64) for x in range(64) if alpha.getpixel((x, y))]:
            r, g, b, _ = source.getpixel((x, y))
            if min(r, g, b) > 200 and not border_pixel(alpha, x, y):
                result.putpixel((x, y), rgba(accent))
    return result


def export_hood(item: dict) -> None:
    hood_kind = item.get("hood", "")
    if not hood_kind:
        return
    template_id = "wi03_purple_toggle_fur_coat" if hood_kind in {"fur", "animal"} else "rc04_cyan_zip_raincoat"
    source_root = ROOT / "assets" / "clothing" / "seasonal" / template_id / "hood"
    target_root = OUT_ROOT / item["id"] / "hood"
    target_root.mkdir(parents=True, exist_ok=True)
    for view in VIEWS:
        for stage in range(4):
            source = Image.open(source_root / f"{view}_stage_{stage}.png").convert("RGBA")
            output = recolor_existing(source, item["base"], item["shadow"], item["accent"], hood_kind in {"fur", "animal"})
            output.save(target_root / f"{view}_stage_{stage}.png", optimize=True)
        (target_root / f"{view}_hood_frames.tres").write_text(hood_frames_text(item["id"], view), encoding="utf-8")


def palette_for(root: Path) -> list[str]:
    colors = set()
    for path in sorted(root.rglob("*.png")):
        image = Image.open(path).convert("RGBA")
        colors.update(pixel[:3] for pixel in image.get_flattened_data() if pixel[3])
    return ["#%02X%02X%02X" % color for color in sorted(colors)]


def reference_features(item: dict, group: str) -> list[str]:
    base = {
        "shirt": ["neckline or collar", "sleeve construction", "hem", "front/back coverage"],
        "one_piece": ["neckline or hood", "sleeve cuffs", "waist/leg construction", "ankle cuffs"],
        "outerwear": ["collar or hood", "front closure", "pocket placement", "cuffs and hem", "back panel coverage"],
        "bottoms": ["waistband", "center seam or fly", "pocket construction", "leg hems or cuffs"],
        "socks": ["centered ankle fit", "ribbed or fold-over cuff", "heel/toe blocking", "soft fitted silhouette"],
        "footwear": ["shoe opening", "toe shape", "sole", "fastener or vamp construction", "two centered feet"],
    }[group]
    specific = [item["construction"].replace("_", " ")]
    if item.get("motif"):
        specific.append(f"{item['motif'].replace('_', ' ')} motif")
    if item.get("pattern"):
        specific.append(f"{item['pattern'].replace('_', ' ')} pattern")
    if item.get("hood"):
        specific.append("dual attached hood states")
    return base + specific


def prepare_specs() -> list[dict]:
    specs: list[dict] = []

    def add_group(values: list[dict], prefix: str, category: str, slot: str, garment_type: str, template: str, reference: str, section: str, columns: int, group: str) -> None:
        for index, raw in enumerate(values, start=1):
            item = dict(raw)
            item.update({
                "id": f"{prefix}{index:02d}_{slugify(item['label'])}",
                "category": category,
                "slot": slot,
                "garment_type": garment_type,
                "template": template,
                "source_reference": reference,
                "reference_section": section,
                "reference_cell": {"row": (index - 1) // columns + 1, "column": (index - 1) % columns + 1},
                "reference_collection": "boy",
                "allowed_genders": ["Boy"],
                "reference_features": reference_features(item, group),
            })
            specs.append(item)

    add_group(EVERYDAY, "be", "boy_everyday_tops", "shirt", "shirt", "short_top", TOP_BOARD, "Everyday Shirts", 6, "shirt")
    add_group(FORMAL, "bf", "boy_formal_tops", "shirt", "shirt", "long_top", TOP_BOARD, "Formal Shirts & Sweaters", 6, "shirt")
    add_group(PAJAMAS, "bpj", "boy_pajamas", "one_piece", "pajamas", "pajamas", TOP_BOARD, "Pajamas", 6, "one_piece")
    add_group(SUMMER, "bsu", "boy_summer_tops", "shirt", "shirt", "short_top", TOP_BOARD, "Summer Tops", 6, "shirt")
    add_group(AUTUMN, "baj", "boy_autumn_outerwear", "outerwear", "light_jacket", "light_jacket", TOP_BOARD, "Autumn Shirts & Light Jackets", 6, "outerwear")
    add_group(WINTER_COATS, "bwc", "boy_winter_outerwear", "outerwear", "winter_coat", "winter_coat", TOP_BOARD, "Heavy Winter Coats", 6, "outerwear")
    add_group(SHORTS, "bsh", "boy_shorts", "bottoms", "shorts", "shorts", SHORT_BOARD, "Boy Shorts", 4, "bottoms")
    add_group(JOGGERS, "bjg", "boy_joggers", "bottoms", "pants", "joggers", JOGGER_BOARD, "Boy Joggers", 4, "bottoms")
    add_group(PANTS, "bpt", "boy_pants", "bottoms", "pants", "pants", PANTS_BOARD, "Boy Pants", 4, "bottoms")
    add_group(WINTER_BOTTOMS, "bwp", "boy_winter_bottoms", "bottoms", "pants", "winter_pants", WINTER_BOTTOM_BOARD, "Boy Winter Bottoms", 4, "bottoms")
    add_group(SOCKS, "bs", "boy_socks", "socks", "sock", "socks", SOCK_BOARD, "Boy Socks", 3, "socks")

    def add_footwear(values: list[tuple], prefix: str, category: str, reference: str, columns: int, construction: str, template: str, animal: bool = False) -> None:
        prepared = []
        for row in values:
            if animal:
                label, base, shadow, motif = row
                prepared.append(style(f"{label} Slippers", base, shadow, mix(base, 1.55), construction, motif))
            else:
                label, base, shadow, *rest = row
                accent = rest[0] if rest else "#F1EDE2"
                prepared.append(style(f"{label} {construction.replace('_', ' ').title()}", base, shadow, accent, construction))
        add_group(prepared, prefix, category, "footwear", construction.rstrip("s"), template, reference, category.replace("_", " ").title(), columns, "footwear")

    add_footwear(VELCRO_COLORS, "bvs", "boy_velcro_sneakers", VELCRO_BOARD, 3, "velcro_sneakers", "sneaker")
    add_footwear(LOAFER_COLORS, "blo", "boy_loafers", LOAFER_BOARD, 3, "loafers", "loafer")
    add_footwear(WINTER_BOOT_COLORS, "bwb", "boy_winter_boots", WINTER_BOOT_BOARD, 4, "winter_boots", "winter_boot")
    add_footwear(SANDAL_COLORS, "bsd", "boy_sandals", SANDAL_BOARD, 3, "sandals", "sandal")
    add_footwear(SLIPPER_ANIMALS, "bsp", "boy_slippers", SLIPPER_BOARD, 4, "slippers", "slipper", True)
    add_footwear(LACE_COLORS, "bls", "boy_lace_sneakers", LACE_BOARD, 3, "lace_sneakers", "sneaker")

    for item in specs:
        if item["id"].startswith("bwp") and item["construction"] in {"insulated_overalls", "zip_overalls"}:
            item["garment_type"] = "overalls"
            item["template"] = "overall_lower"
            item["has_upper_layer"] = True
            item["shirt_overlap_profile"] = "overall_split"
        elif item["slot"] == "bottoms":
            item["has_upper_layer"] = False
            item["shirt_overlap_profile"] = "waist_1px" if item["category"] == "boy_shorts" else "waist_2px"
        if item["category"] == "boy_summer_tops" and item["construction"].startswith("tank"):
            item["template"] = "short_top"
            item["tank_mask"] = True
        if item["category"] == "boy_summer_tops" and item["construction"] == "rashguard":
            item["template"] = "long_top"
        item["covers_diaper"] = item["slot"] in {"bottoms", "one_piece"}
        item["hides_bottoms"] = item["slot"] == "one_piece"
        item["hides_shirt"] = item["slot"] == "one_piece"
        item["hides_socks"] = item["category"] == "boy_sandals"
        item["shows_bare_foot"] = item["category"] == "boy_sandals"
        if item["slot"] == "bottoms":
            if item.get("has_upper_layer") or "cargo" in item["construction"]:
                item["storage_slots"], item["storage_weight"] = 4, 0.40
            elif item["category"] == "boy_shorts":
                item["storage_slots"], item["storage_weight"] = 1, 0.12
            else:
                item["storage_slots"], item["storage_weight"] = 2, 0.24
        elif item["slot"] == "outerwear" and any(token in item["construction"] for token in ("utility", "parka", "coat", "duffle")):
            item["storage_slots"], item["storage_weight"] = 2, 0.28
        else:
            item["storage_slots"], item["storage_weight"] = 0, 0.0
    return specs


def render_item_frame(item: dict, view: str, pose: str) -> Image.Image:
    mask = source_mask(item["template"], view, pose)
    if item.get("tank_mask"):
        mask = tank_mask(mask)
    if item["category"] == "boy_slippers":
        mask = augment_slipper_mask(mask)
    image = paint_mask(mask, item["base"], item["shadow"])
    if item["slot"] in {"shirt", "one_piece", "outerwear"}:
        draw_top_details(image, mask, item, view)
    elif item["slot"] == "bottoms":
        draw_bottom_details(image, mask, item, view)
    elif item["slot"] == "socks":
        draw_sock_details(image, mask, item)
    else:
        draw_footwear_details(image, mask, item, item["category"])
    if view == "front":
        ensure_detail_color(image, mask, item["accent"])
    return image


def export_hem_sets(item: dict) -> dict:
    result = {}
    for profile, source_dir in (("waist_1px", "hem_1"), ("waist_2px", "hem_2")):
        profile_root = OUT_ROOT / item["id"] / source_dir
        source_root = ROOT / "assets/clothing/tshirts/01_red" / source_dir
        for view in VIEWS:
            (profile_root / view).mkdir(parents=True, exist_ok=True)
            for pose in POSES:
                source = Image.open(source_root / view / f"{pose}.png").convert("RGBA")
                output = recolor_existing(source, item["base"], item["shadow"], item["accent"])
                output.save(profile_root / view / f"{pose}.png", optimize=True)
            (profile_root / f"{view}_frames.tres").write_text(
                sprite_frames_text(item["id"], view, source_dir), encoding="utf-8"
            )
        result[profile] = {
            "front": f"res://assets/clothing/modular/{item['id']}/{source_dir}/front_frames.tres",
            "back": f"res://assets/clothing/modular/{item['id']}/{source_dir}/back_frames.tres",
        }
    return result


def export_upper(item: dict) -> None:
    upper_root = OUT_ROOT / item["id"] / "upper"
    for view in VIEWS:
        (upper_root / view).mkdir(parents=True, exist_ok=True)
        for pose in POSES:
            mask = source_mask("overall_upper", view, pose)
            image = paint_mask(mask, item["base"], item["shadow"])
            draw_overall_upper(image, mask, item, view)
            image.save(upper_root / view / f"{pose}.png", optimize=True)
        (upper_root / f"{view}_frames.tres").write_text(
            sprite_frames_text(item["id"], view, "upper"), encoding="utf-8"
        )
    item["upper_front_frames"] = f"res://assets/clothing/modular/{item['id']}/upper/front_frames.tres"
    item["upper_back_frames"] = f"res://assets/clothing/modular/{item['id']}/upper/back_frames.tres"
    item["upper_layer_role"] = "straps_and_bib_above_shirt"


def export_item(item: dict) -> dict:
    item_root = OUT_ROOT / item["id"]
    for view in VIEWS:
        (item_root / view).mkdir(parents=True, exist_ok=True)
        for pose in POSES:
            render_item_frame(item, view, pose).save(item_root / view / f"{pose}.png", optimize=True)
        (item_root / f"{view}_frames.tres").write_text(sprite_frames_text(item["id"], view), encoding="utf-8")
    item["front_frames"] = f"res://assets/clothing/modular/{item['id']}/front_frames.tres"
    item["back_frames"] = f"res://assets/clothing/modular/{item['id']}/back_frames.tres"
    if item["slot"] == "shirt":
        item["hem_frame_sets"] = export_hem_sets(item)
    if item.get("has_upper_layer"):
        export_upper(item)
    if item.get("hood"):
        export_hood(item)
        item["hooded"] = True
        item["hood_front_frames"] = f"res://assets/clothing/modular/{item['id']}/hood/front_hood_frames.tres"
        item["hood_back_frames"] = f"res://assets/clothing/modular/{item['id']}/hood/back_hood_frames.tres"
    else:
        item["hooded"] = False
    item["fidelity_palette"] = palette_for(item_root)
    return item


def update_catalog(items: list[dict]) -> dict:
    path = OUT_ROOT / "catalog.json"
    catalog = json.loads(path.read_text(encoding="utf-8"))
    old_items = [item for item in catalog["items"] if item.get("reference_collection") != "boy"]
    catalog["items"] = old_items + items
    rules = catalog.setdefault("rules", {})
    rules.update({
        "boy_collection": "fidelity-targeted items from 12 supplied boy reference boards",
        "boy_tops_bottoms_socks_footwear": "boy_only",
        "boy_sandals_hide_socks": True,
        "boy_sandals_show_bare_foot": True,
        "boy_shirt_overlap": "one or two waistband rows according to bottom category",
        "boy_hooded_items": "dual attached hood states with back-view solid fabric",
    })
    catalog["boy_fidelity_build"] = {
        "version": 1,
        "item_count": len(items),
        "reference_boards": sorted({item["source_reference"] for item in items}),
        "category_counts": dict(sorted(Counter(item["category"] for item in items).items())),
    }
    path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    return catalog


def update_reference_index(items: list[dict]) -> None:
    path = ROOT / "CLOTHING_FIDELITY_REFERENCE_INDEX.json"
    index = json.loads(path.read_text(encoding="utf-8"))
    entries = [entry for entry in index.get("entries", []) if entry.get("reference_collection") != "boy"]
    entries.extend({
        "id": item["id"],
        "category": item["category"],
        "reference_collection": "boy",
        "reference_files": [item["source_reference"]],
        "reference_section": item["reference_section"],
        "reference_cell": item["reference_cell"],
        "features": item["reference_features"],
    } for item in items)
    index["entries"] = entries
    index["entry_count"] = len(entries)
    index["boy_collection_count"] = len(items)
    path.write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")
    dedicated = {
        "rule": "Each boy item is mapped to one exact supplied reference-board cell; references are fidelity targets, not loose inspiration.",
        "item_count": len(items),
        "category_counts": dict(sorted(Counter(item["category"] for item in items).items())),
        "entries": [entry for entry in entries if entry.get("reference_collection") == "boy"],
    }
    (ROOT / "BOY_CLOTHING_REFERENCE_INDEX.json").write_text(json.dumps(dedicated, indent=2) + "\n", encoding="utf-8")


def tint_body(image: Image.Image, skin: str = "#D9A066") -> Image.Image:
    source = image.convert("RGBA")
    solid = Image.new("RGBA", source.size, skin)
    tinted = ImageChops.multiply(source, solid)
    tinted.putalpha(source.getchannel("A"))
    return tinted


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    path = FONT_PATH.replace("Sans.ttf", "Sans-Bold.ttf") if bold else FONT_PATH
    return ImageFont.truetype(path, size)


def frame(item_id: str, pose: str = "01_walk_center", view: str = "front", subdir: str = "") -> Image.Image:
    root = OUT_ROOT / item_id
    if subdir:
        root = root / subdir
    return Image.open(root / view / f"{pose}.png").convert("RGBA")


def compose(pose: str, ids: list[str]) -> Image.Image:
    result = tint_body(Image.open(BODY_ROOT / f"{pose}.png").convert("RGBA"), "#8C674F")
    order = {"socks": 0, "bottoms": 1, "shirt": 2, "footwear": 3, "one_piece": 4, "outerwear": 5}
    catalog = json.loads((OUT_ROOT / "catalog.json").read_text(encoding="utf-8"))
    by_id = {item["id"]: item for item in catalog["items"]}
    for item_id in sorted(ids, key=lambda value: order[by_id[value]["slot"]]):
        result.alpha_composite(frame(item_id, pose))
        item = by_id[item_id]
        if item.get("has_upper_layer"):
            result.alpha_composite(frame(item_id, pose, subdir="upper"))
    return result


def catalog_sheet(items: list[dict], categories: list[str], filename: str, title: str, columns: int = 8) -> Path:
    selected = [item for item in items if item["category"] in categories]
    cell_w, cell_h = 176, 148
    rows = (len(selected) + columns - 1) // columns
    width = 36 + columns * cell_w
    height = 92 + rows * cell_h + 24
    canvas = Image.new("RGBA", (width, height), "#071421")
    draw = ImageDraw.Draw(canvas)
    draw.text((22, 16), title, fill="#F4FAFD", font=font(26, True))
    draw.text((22, 54), "Actual 64x64 Godot layers • exact reference cell recorded in catalog", fill="#9BD9E4", font=font(15))
    for index, item in enumerate(selected):
        row, column = divmod(index, columns)
        x, y = 20 + column * cell_w, 90 + row * cell_h
        draw.rectangle((x, y, x + cell_w - 8, y + cell_h - 8), fill="#0D2435")
        sprite = frame(item["id"]).resize((128, 128), Image.Resampling.NEAREST)
        canvas.alpha_composite(sprite, (x + 18, y - 4))
        draw.text((x + 6, y + 111), item["id"], fill="#FFD45D", font=font(10, True))
        label = item["label"][:25]
        draw.text((x + 6, y + 126), label, fill="#D8E8ED", font=font(10))
    output = PROOF_ROOT / filename
    canvas.convert("RGB").save(output, optimize=True)
    return output


def pose_proof(items: list[dict]) -> Path:
    selections = [
        ("EVERYDAY POLO", ["be01_green_dino_polo", "bsh01_tan_button_chino_shorts", "bs01_mint_color_block_ankle_socks", "bvs01_red_velcro_sneakers"]),
        ("FORMAL + LOAFERS", ["bf04_gray_vest_tie_shirt", "bpt11_sand_chino_rolled_pants", "bs06_navy_double_stripe_crew_socks", "blo06_black_loafers"]),
        ("AUTUMN LAYERS", ["be03_blue_stripe_polo", "bpt03_olive_cargo_rolled_pants", "bs10_gray_cable_knit_fold_socks", "bls09_gray_lace_sneakers", "baj05_denim_sherpa_jacket"]),
        ("WINTER LAYERS", ["bf03_forest_cable_sweater", "bwp01_navy_insulated_cargo_pants", "bs12_navy_cable_knit_fold_socks", "bwb02_navy_winter_boots", "bwc03_charcoal_fur_hood_parka"]),
        ("OPEN SANDALS / NO SOCKS", ["bsu12_navy_anchor_tank", "bsh06_yellow_button_shorts", "bsd02_blue_sandals"]),
        ("PAJAMAS + SLIPPERS", ["bpj08_navy_moon_stars_pajamas", "bsp13_penguin_slippers"]),
    ]
    scale, label_w, tile = 3, 280, 192
    row_h = tile + 32
    width = label_w + tile * len(POSES) + 28
    height = 88 + row_h * len(selections)
    canvas = Image.new("RGBA", (width, height), "#071421")
    draw = ImageDraw.Draw(canvas)
    draw.text((22, 14), "BOY CLOTHING FIDELITY — ALL LIVE WALK/FALL POSES", fill="#F4FAFD", font=font(25, True))
    draw.text((22, 50), "Patterns, closures, cuffs, pockets, soles and shafts remain on every visible pose", fill="#9BD9E4", font=font(15))
    for row, (label, ids) in enumerate(selections):
        y = 82 + row * row_h
        draw.rectangle((12, y, width - 12, y + row_h - 8), fill="#0D2435")
        draw.text((24, y + 72), label, fill="#FFD45D", font=font(15, True))
        for column, pose in enumerate(POSES):
            sprite = compose(pose, ids).resize((tile, tile), Image.Resampling.NEAREST)
            canvas.alpha_composite(sprite, (label_w + column * tile, y))
    output = PROOF_ROOT / "boy_priority_all_8_poses.png"
    canvas.convert("RGB").save(output, optimize=True)
    return output


def build_proofs(items: list[dict]) -> list[Path]:
    PROOF_ROOT.mkdir(parents=True, exist_ok=True)
    return [
        catalog_sheet(items, ["boy_everyday_tops", "boy_formal_tops", "boy_summer_tops"], "boy_tops_reference_map.png", "BOY TOPS — 36 REFERENCE-MAPPED ITEMS", 6),
        catalog_sheet(items, ["boy_autumn_outerwear", "boy_winter_outerwear", "boy_pajamas"], "boy_outerwear_pajamas_reference_map.png", "BOY OUTERWEAR + PAJAMAS — 36 REFERENCE-MAPPED ITEMS", 6),
        catalog_sheet(items, ["boy_shorts", "boy_joggers", "boy_pants", "boy_winter_bottoms"], "boy_bottoms_reference_map.png", "BOY BOTTOMS — 48 DISTINCT CONSTRUCTIONS", 8),
        catalog_sheet(items, ["boy_socks"], "boy_socks_reference_map.png", "BOY SOCKS — 12 CENTERED FITS", 6),
        catalog_sheet(items, ["boy_velcro_sneakers", "boy_loafers", "boy_lace_sneakers"], "boy_everyday_shoes_reference_map.png", "BOY SNEAKERS + LOAFERS — 51 DISTINCT SHOES", 8),
        catalog_sheet(items, ["boy_winter_boots", "boy_sandals", "boy_slippers"], "boy_boots_sandals_slippers_reference_map.png", "BOY BOOTS + SANDALS + SLIPPERS — 59 DISTINCT SHOES", 8),
        pose_proof(items),
    ]


def main() -> int:
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    specs = prepare_specs()
    exported = [export_item(item) for item in specs]
    catalog = update_catalog(exported)
    update_reference_index(exported)
    proofs = build_proofs(exported)
    report = {
        "status": "built",
        "boy_items": len(exported),
        "category_counts": dict(sorted(Counter(item["category"] for item in exported).items())),
        "main_pose_pngs": len(exported) * 16,
        "upper_pose_pngs": sum(16 for item in exported if item.get("has_upper_layer")),
        "shirt_hem_pngs": sum(32 for item in exported if item["slot"] == "shirt"),
        "hood_pngs": sum(8 for item in exported if item.get("hooded")),
        "catalog_total": len(catalog["items"]),
        "reference_boards": sorted({item["source_reference"] for item in exported}),
        "proofs": [path.relative_to(ROOT).as_posix() for path in proofs],
        "rules": {
            "gender": "Boy only",
            "existing_assets": "not modified",
            "fit": "derived from live toddler pose masks",
            "socks": "two centered foot components",
            "sandals": "socks hidden; base foot visible through openings",
            "hoods": "attached four-stage up/down overlays with solid back view",
        },
    }
    (ROOT / "BOY_CLOTHING_FIDELITY_BUILD_REPORT.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
