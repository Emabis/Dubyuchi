extends RefCounted
## Native color and pixel templates from the approved Facial Customization Preview.

const COLORS := {
    "Blue": {"dark": "#23365a", "upper": "#315684", "mid": "#427da8", "lower": "#66b4db", "fleck": "#9bdaeb"},
    "Green": {"dark": "#233b35", "upper": "#346354", "mid": "#4e8d70", "lower": "#79b48a", "fleck": "#b9d58c"},
    "Hazel": {"dark": "#483520", "upper": "#6c522e", "mid": "#687949", "lower": "#9a9b58", "fleck": "#d3aa62"},
    "Brown": {"dark": "#422922", "upper": "#704631", "mid": "#945e3e", "lower": "#bb8557", "fleck": "#dda879"},
    "Dark Brown": {"dark": "#33252c", "upper": "#51362f", "mid": "#69483c", "lower": "#895d49", "fleck": "#ad7b61"},
}

const SHAPES := {
    "Round open": [[3, 2, 1, 0, 0, 0, 0, 1, 1, 2, 3], [3, 4, 5, 6, 6, 6, 6, 6, 5, 4, 3]],
    "Soft relaxed": [[3, 2, 2, 1, 1, 0, 1, 1, 2, 2, 3], [3, 4, 5, 5, 6, 6, 6, 5, 5, 4, 3]],
    "Narrow": [[3, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3], [3, 3, 4, 4, 5, 5, 5, 4, 4, 3, 3]],
    "Almond": [[3, 2, 1, 1, 0, 0, 0, 1, 1, 2, 3], [3, 4, 4, 5, 5, 6, 5, 5, 4, 4, 3]],
    "Downturned": [[4, 3, 2, 1, 1, 0, 0, 1, 1, 2, 3], [4, 5, 6, 6, 6, 6, 5, 5, 4, 4, 3]],
    "Upturned": [[2, 1, 1, 0, 0, 0, 1, 1, 2, 2, 3], [2, 3, 4, 4, 5, 6, 6, 6, 5, 4, 3]],
    "Half-lidded": [[3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3], [3, 4, 5, 5, 6, 6, 6, 5, 5, 4, 3]],
    "Alert wide": [[3, 2, 1, 0, -1, -1, -1, 0, 1, 2, 3], [3, 5, 6, 7, 7, 7, 7, 6, 6, 4, 3]],
}

const EYES := {
    "Still": {"upper": [0, 0, 1, 1, 1, 1, 1, 1, 1, 0, 0], "somber": true},
    "Resting": {},
    "Focused": {"upper": [0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0]},
    "Warm": {"upper": [0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0], "lower": [0, 0, 0, 0, -1, -1, -1, 0, 0, 0, 0]},
    "Bright": {"lower": [0, 0, -1, -1, -1, -1, -1, -1, -1, 0, 0]},
    "Happy closed": {"closed": [4, 3, 2, 1, 1, 1, 1, 2, 2, 3, 4]},
    "Weary": {"upper": [1, 1, 2, 2, 2, 2, 2, 1, 1, 0, 0], "lower": [1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0], "gaze": -1},
    "Hurt": {"upper": [1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0], "lower": [1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0]},
    "Squeezed shut": {"closed": [2, 3, 4, 4, 4, 3, 3, 2, 1, 1, 0], "tense": true},
    "Wary": {"upper": [0, 0, 0, -1, -1, -1, 0, 0, 0, 0, 0], "gaze": 1},
    "Afraid": {"upper": [0, 0, -1, -1, -1, -1, -1, -1, 0, 0, 0], "lower": [0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0], "iris": 1.6},
    "Terrified": {"upper": [0, -1, -1, -2, -2, -2, -2, -1, -1, 0, 0], "lower": [0, 1, 1, 1, 2, 2, 2, 1, 1, 0, 0], "iris": 1.4},
    "Side-eye": {"upper": [0, 0, 1, 2, 2, 2, 2, 2, 1, 0, 0], "gaze": 1, "asymmetry": 1},
    "Angry": {"upper": [0, 0, 0, 0, 0, 1, 1, 2, 2, 1, 0]},
    "Furious": {"upper": [0, 0, -1, -1, 0, 1, 2, 2, 2, 1, 0], "lower": [0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0], "iris": 1.8},
    "Uneven": {"upper": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "asymmetry": 2, "gaze": -1},
    "Startled": {"upper": [0, 0, -1, -1, -1, -1, -1, -1, -1, 0, 0], "lower": [0, 0, 0, 1, 1, 1, 1, 1, 0, 0, 0]},
    "Stunned": {"upper": [0, 0, -1, -2, -2, -2, -2, -2, -1, 0, 0], "lower": [0, 1, 1, 1, 2, 2, 2, 2, 1, 1, 0], "iris": 1.6},
}

const BROWS := {
    "Soft arch": {"left": [1, 0, 0, -1, -1, -1, 0, 0, 1]},
    "Level": {"left": [1, 0, 0, 0, 0, 0, 0, 0, 0]},
    "Low and flat": {"left": [1, 1, 1, 1, 1, 1, 1, 1, 1]},
    "Lifted arch": {"left": [1, 0, -1, -2, -2, -2, -1, -1, 0]},
    "Inner raised": {"left": [2, 1, 1, 0, 0, -1, -1, -2, -2]},
    "Pinched up": {"left": [2, 2, 1, 1, 0, -1, -2, -2, -2]},
    "Furrowed": {"left": [-1, -1, -1, 0, 0, 1, 2, 2, 3]},
    "Deep frown": {"left": [-1, -2, -1, -1, 0, 1, 2, 3, 3]},
    "One raised": {"left": [0, -1, -2, -2, -2, -1, 0, 1, 1], "right": [1, 0, 0, 0, 0, 1, 2, 2, 2]},
    "Questioning": {"left": [0, -1, -2, -2, -2, -1, -1, 0, 0], "right": [3, 2, 2, 1, 0, 0, 0, -1, -1]},
    "Raised level": {"left": [0, -1, -2, -2, -2, -2, -2, -1, -1]},
}

const SHAPE_BROWS := {
    "Round open": "Soft arch",
    "Soft relaxed": "Soft arch",
    "Narrow": "Level",
    "Almond": "Soft arch",
    "Downturned": "Inner raised",
    "Upturned": "Lifted arch",
    "Half-lidded": "Low and flat",
    "Alert wide": "Lifted arch",
}

const MOUTHS := {
    "Small closed": ["..siiiis..", "....ll...."],
    "Closed": [".siiiiiis.", "...llll..."],
    "Pressed": ["..liiiiiil..", "...slllls..."],
    "Soft smile": [".i......i.", "..i....i..", "...iiiil..", "....ss...."],
    "Open smile": ["i.........i", ".iiiiiiiii.", ".ittttttti.", "..iddddi...", "...illl...."],
    "Big grin": ["i..........i", ".iiiiiiiiii.", ".itttttttti.", "..iddddddi..", "...iuuuii...", "....lll....."],
    "Downturned": ["...iiii...", "..i....i..", ".l......l.", "....ss...."],
    "Small frown": ["....ii....", "..ii..ii..", "..s....s.."],
    "Trembling": ["....iii....", "..iiidli...", "..iddiddi..", "..i.l..i...", ".....s....."],
    "Tight lips": ["..s.....i..", "...iiiii...", "....ss....."],
    "Grimace": ["..iiiiiii..", ".ittttttti.", ".iidddiili.", "..s...s.s.."],
    "Scream": ["...iii...", "..idddi..", ".idddddi.", ".idddddi.", ".iduuudi.", "..iiiii.."],
    "Side frown": ["...iiii....", "..l....ii..", "........s.."],
    "Firm frown": ["....iiii....", "..iiliilii..", ".i........i.", "..s......s.."],
    "Angry open": ["....iiii....", "..iiiiiiii..", ".itttttttti.", ".iddddddddi.", "..iudduuui..", "...iillii..."],
    "Crooked open": [".....iii...", "....idti...", "...idddi...", "....iii...."],
    "Small O": ["..iii..", ".idddi.", ".iddli.", "..iii.."],
    "Open O": ["...iiii...", "..iddddi..", ".iddddddi.", ".iddddddi.", "..iludii..", "...iiii..."],
}

const EXPRESSIONS := {
    "Hollow": ["Still", "Level", "Small closed"],
    "Neutral": ["Resting", "Follow eye shape", "Closed"],
    "Serious": ["Focused", "Low and flat", "Pressed"],
    "Pleased": ["Warm", "Soft arch", "Soft smile"],
    "Happy": ["Bright", "Lifted arch", "Open smile"],
    "Elated": ["Happy closed", "Lifted arch", "Big grin"],
    "Gloomy": ["Weary", "Low and flat", "Downturned"],
    "Sad": ["Hurt", "Inner raised", "Small frown"],
    "Despair": ["Squeezed shut", "Pinched up", "Trembling"],
    "Anxious": ["Wary", "Inner raised", "Tight lips"],
    "Fear": ["Afraid", "Pinched up", "Grimace"],
    "Terror": ["Terrified", "Pinched up", "Scream"],
    "Annoyed": ["Side-eye", "One raised", "Side frown"],
    "Angry": ["Angry", "Furrowed", "Firm frown"],
    "Rage": ["Furious", "Deep frown", "Angry open"],
    "Confused": ["Uneven", "Questioning", "Crooked open"],
    "Surprised": ["Startled", "Lifted arch", "Small O"],
    "Shocked": ["Stunned", "Raised level", "Open O"],
}

const STAGES := {
    "teen": {"height": 27, "spacing": 8, "lid": 0, "mouth": 8, "age": 0},
    "adult": {"height": 28, "spacing": 8, "lid": 0, "mouth": 9, "age": 1},
    "middle_aged": {"height": 27, "spacing": 8, "lid": 0, "mouth": 8, "age": 2},
    "elder": {"height": 27, "spacing": 8, "lid": 1, "mouth": 8, "age": 3},
}

const LABELS := {
    "color": "Eye color",
    "shape": "Eye shape",
    "expression": "Expression",
    "brow": "Eyebrows",
    "mouth": "Mouth",
}
const OPTIONS := {
    "color": COLORS, "shape": SHAPES, "expression": EXPRESSIONS, "brow": BROWS, "mouth": MOUTHS,
}
const DEFAULTS := {
    "color": "Green", "shape": "Almond", "expression": "Neutral", "brow": "", "mouth": "",
}
const META := "face_features"


static func clean(value: Variant, defaults: Dictionary = DEFAULTS) -> Dictionary:
    var choices := defaults.duplicate()
    if value is Dictionary:
        for field: String in OPTIONS:
            var choice: Variant = value.get(field)
            if choice is String and (OPTIONS[field].has(choice) or (choice.is_empty() and DEFAULTS[field] == "")):
                choices[field] = choice
    return choices


static func for_character(data: Resource) -> Dictionary:
    var defaults := DEFAULTS.duplicate()
    if data == null:
        return defaults
    var inherited_trait: Variant = data.genetics.get("eye_color")
    var inherited := str(inherited_trait.get("expressed", "")).capitalize() if inherited_trait is Dictionary else ""
    if COLORS.has(inherited):
        defaults.color = inherited
    var prior: Variant = data.metadata.get("eye_color")
    if COLORS.has(prior):
        defaults.color = prior
    return clean(data.metadata.get(META, {}), defaults)
