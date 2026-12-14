extends Node2D

@onready var player: CharacterBody2D = $PlayerCharacter
@onready var tone_button: Button = $Interface/ToneButton
@onready var hair_button: Button = $Interface/HairButton
@onready var hair_style_button: Button = $Interface/ElfHairStyleButton
@onready var hair_category_button: Button = $Interface/HairCategoryButton
@onready var species_button: Button = $Interface/SpeciesButton
@onready var gender_button: Button = $Interface/GenderButton
@onready var back_button: Button = $Interface/BackButton
@onready var interaction_room_button: Button = $Interface/InteractionRoomButton
@onready var previous_mouth_button: Button = $Interface/PreviousMouthButton
@onready var next_mouth_button: Button = $Interface/NextMouthButton
@onready var talk_button: Button = $Interface/TalkButton
@onready var tone_label: Label = $Interface/ToneLabel
@onready var hair_label: Label = $Interface/HairLabel
@onready var hair_style_label: Label = $Interface/ElfHairStyleLabel
@onready var species_label: Label = $Interface/SpeciesLabel
@onready var gender_label: Label = $Interface/GenderLabel
@onready var mouth_label: Label = $Interface/MouthLabel
@onready var outfit_label: Label = $Interface/OutfitLabel
@onready var equipment_label: Label = $Interface/EquipmentLabel

const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const MarkingControls = preload("res://scripts/appearance/face_marking_controls.gd")
const JewelryControls = preload("res://scripts/characters/jewelry/jewelry_controls.gd")
const SKIN_TONES = SkinPalettes.TONES
const EYE_COLORS: Array[String] = [
    "Blue",
    "Brown",
    "Dark Brown",
    "Green",
    "Hazel",
]
const HAIR_COLORS: Array[String] = [
    "Blond",
    "Strawberry Blond",
    "Dark Brown",
    "Black",
    "Light Brown",
    "Ginger",
]
const MOUTH_COUNT: int = 27
const HUMAN_GIRL_HAIR_STYLE_COUNT: int = 155
const HUMAN_BOY_HAIR_STYLE_COUNT: int = 40
const ELF_GIRL_HAIR_STYLE_COUNT: int = 81
const ELF_BOY_HAIR_STYLE_COUNT: int = 40
var _tone_index: int = 0
var _hair_color_index: int = 0
var _human_girl_hair_style_index: int = 0
var _human_boy_hair_style_index: int = 0
var _elf_girl_hair_style_index: int = 0
var _elf_boy_hair_style_index: int = 0
var _human_hair_back_view_enabled: bool = false
var _elf_hair_back_view_enabled: bool = false
var _is_elf: bool = false
var _is_boy: bool = false
var _eye_color_index: int = 0
var _mouth_index: int = 22
var _is_talking: bool = false
var _tshirt_style: String = "01_red"


func _ready() -> void:
    tone_button.pressed.connect(_cycle_skin_tone)
    hair_button.pressed.connect(_cycle_hair_color)
    hair_style_button.pressed.connect(_cycle_current_hair_style)
    hair_category_button.pressed.connect(_cycle_human_hair_category)
    species_button.pressed.connect(_toggle_species)
    gender_button.pressed.connect(_toggle_hair_gender)
    back_button.pressed.connect(_return_to_new_life)
    interaction_room_button.pressed.connect(_open_interaction_test)
    previous_mouth_button.pressed.connect(_previous_mouth)
    next_mouth_button.pressed.connect(_next_mouth)
    talk_button.pressed.connect(_toggle_talking)
    _apply_tone()
    _apply_hair_color()
    _apply_hair_gender()
    _apply_human_hair_style()
    _apply_elf_hair_style()
    _apply_species()
    _apply_mouth()
    _tshirt_style = String(player.get("tshirt_style"))
    _equip_default_modular_loadout()
    _update_outfit_label()
    _update_equipment_label()
    var jewelry := JewelryControls.install($Interface)
    var jewelry_button := Button.new()
    jewelry_button.name = "JewelryButton"
    jewelry_button.text = "JEWELRY"
    jewelry_button.position = Vector2(30, 226)
    jewelry_button.size = Vector2(180, 38)
    $Interface.add_child(jewelry_button)
    jewelry_button.pressed.connect(func():
        jewelry.show_targets([JewelryControls.target("Toddler", player.get_node("Jewelry"))])
    )
    var picker := MarkingControls.new()
    picker.name = "FaceMarkingControls"
    $Interface.add_child(picker)
    var markings := Button.new()
    markings.name = "FaceMarkingsButton"
    markings.text = "FACIAL MARKINGS"
    markings.position = Vector2(30, 182)
    markings.size = Vector2(180, 38)
    $Interface.add_child(markings)
    markings.pressed.connect(func(): picker.show_targets([MarkingControls.target(player, "toddler")], Vector2i(28, 230)))


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            _return_to_new_life()
        elif event.keycode == KEY_X:
            _open_interaction_test()
        elif event.keycode == KEY_T:
            _cycle_skin_tone()
        elif event.keycode == KEY_H:
            _cycle_hair_color()
        elif event.keycode == KEY_J:
            _cycle_current_hair_style()
        elif event.keycode == KEY_K:
            _cycle_human_hair_category()
        elif event.keycode == KEY_V:
            _toggle_human_hair_view()
        elif event.keycode == KEY_E:
            _toggle_species()
        elif event.keycode == KEY_G:
            _toggle_hair_gender()
        elif event.keycode == KEY_C:
            _cycle_tshirt_style()
        elif event.keycode == KEY_Q:
            _cycle_modular_top()
        elif event.keycode == KEY_Y:
            _cycle_boy_pajamas()
        elif event.keycode == KEY_R:
            _cycle_boy_outerwear()
        elif event.keycode == KEY_P:
            _cycle_pants()
        elif event.keycode == KEY_O:
            _cycle_socks()
        elif event.keycode == KEY_L:
            _cycle_footwear()
        elif event.keycode == KEY_U:
            _toggle_hood()
        elif event.keycode == KEY_F:
            player.call("trigger_fall")
        elif event.keycode == KEY_B:
            player.call("blink_now")
        elif event.keycode == KEY_I:
            _cycle_eye_color()
        elif event.keycode == KEY_N:
            _previous_mouth()
        elif event.keycode == KEY_M:
            _next_mouth()
        elif event.keycode == KEY_SPACE:
            _toggle_talking()


func _cycle_skin_tone() -> void:
    _tone_index = (_tone_index + 1) % SKIN_TONES.size()
    _apply_tone()


func _cycle_tshirt_style() -> void:
    _tshirt_style = String(player.call("next_tshirt_style"))
    _update_outfit_label()
    _update_equipment_label()


func _equip_default_modular_loadout() -> void:
    # The test room opens with a complete everyday outfit so no diaper is drawn
    # over the shirt. Girl-only defaults are omitted automatically for boys.
    if not _is_boy:
        player.call("equip_modular_clothing_item", "gp01_navy_drawstring")
        player.call("equip_modular_clothing_item", "gs01_white")
    else:
        player.call("equip_modular_clothing_item", "bsh01_tan_button_chino_shorts")
        player.call("equip_modular_clothing_item", "bs01_mint_color_block_ankle_socks")
    player.call(
        "equip_modular_clothing_item", "bvs01_red_velcro_sneakers" if _is_boy else "sn01_red_canvas"
    )


func _cycle_modular_top() -> void:
    player.call("next_modular_clothing_item", "shirt")
    _update_outfit_label()
    _update_equipment_label()


func _cycle_boy_pajamas() -> void:
    player.call("next_modular_clothing_item", "one_piece", "boy_pajamas")
    _update_outfit_label()
    _update_equipment_label()


func _cycle_boy_outerwear() -> void:
    player.call("next_modular_clothing_item", "outerwear")
    _update_outfit_label()
    _update_equipment_label()


func _cycle_pants() -> void:
    # Cycle the complete bottoms slot without touching the active shirt/outfit.
    # The catalog order includes pants, jeans, shorts, skirts, and both overall
    # families; each item carries its own waist-layering profile.
    player.call("next_modular_clothing_item", "bottoms")
    _update_equipment_label()


func _cycle_socks() -> void:
    # Gender filtering selects the original Girl sock collection or the new
    # boy-reference sock collection without hard-coding either category here.
    player.call("next_modular_clothing_item", "socks")
    _update_equipment_label()


func _cycle_footwear() -> void:
    player.call("next_modular_clothing_item", "footwear")
    _update_equipment_label()


func _update_equipment_label() -> void:
    var summary: Dictionary = player.call("get_modular_equipment_summary")
    var pants_state: String = String(summary.get("bottoms", "NO PANTS"))
    if not bool(summary.get("bottoms_visible", true)) and pants_state != "NO PANTS":
        pants_state += " (HIDDEN BY OUTFIT)"
    var sock_state: String = (
        "SOCKS HIDDEN BY SANDALS"
        if (
            not bool(summary.get("socks_visible", true))
            and String(summary.get("socks", "NO SOCKS")) != "NO SOCKS"
        )
        else String(summary.get("socks", "NO SOCKS"))
    )
    equipment_label.text = (
        "Q: %s  |  Y: %s  |  R: %s\nP: %s  |  O: %s  |  L: %s"
        % [
            String(summary.get("shirt", "NO MODULAR TOP")),
            String(summary.get("one_piece", "NO PAJAMAS")),
            String(summary.get("outerwear", "NO COAT")),
            pants_state,
            sock_state,
            String(summary.get("footwear", "NO SHOES")),
        ]
    )


func _toggle_hood() -> void:
    if not bool(player.call("is_hooded_outfit")):
        return
    player.call("toggle_hood")
    _update_outfit_label()
    await get_tree().create_timer(0.55).timeout
    _update_outfit_label()


func _update_outfit_label() -> void:
    var metadata: Dictionary = player.call("get_current_outfit_metadata")
    _tshirt_style = String(metadata.get("id", "01_red"))
    var base_name: String = (
        "%s %s"
        % [
            String(metadata.get("species", "Human")).to_upper(),
            String(metadata.get("gender", "Girl")).to_upper(),
        ]
    )
    var hood_state: String = String(metadata.get("hood_state", "NO HOOD"))
    outfit_label.text = (
        "%s: %s  %02d/%02d  C  |  %s  U  |  %s"
        % [
            base_name,
            String(metadata.get("label", "RED T-SHIRT")),
            int(metadata.get("index", 0)) + 1,
            int(metadata.get("available_count", 12)),
            hood_state,
            String(metadata.get("pocket_summary", "NO POCKETS")),
        ]
    )


func _toggle_species() -> void:
    _is_elf = not _is_elf
    if _is_elf:
        _human_hair_back_view_enabled = false
        player.call("set_human_hair_back_view_enabled", false)
    else:
        _elf_hair_back_view_enabled = false
        player.call("set_elf_hair_back_view_enabled", false)
    var species_name: String = "Elf" if _is_elf else "Human"
    player.call("set_species", species_name)
    species_label.text = "HEAD: %s" % species_name.to_upper()
    _update_hair_style_controls()
    _update_outfit_label()


func _cycle_hair_color() -> void:
    _hair_color_index = (_hair_color_index + 1) % HAIR_COLORS.size()
    _apply_hair_color()


func _apply_hair_color() -> void:
    var selected_color: String = HAIR_COLORS[_hair_color_index]
    player.call("set_hair_color", selected_color)
    hair_label.text = "HAIR: %s" % selected_color.to_upper()


func _cycle_current_hair_style() -> void:
    if _is_elf:
        if _is_boy:
            _elf_boy_hair_style_index = (_elf_boy_hair_style_index + 1) % ELF_BOY_HAIR_STYLE_COUNT
        else:
            _elf_girl_hair_style_index = (
                (_elf_girl_hair_style_index + 1) % ELF_GIRL_HAIR_STYLE_COUNT
            )
        _apply_elf_hair_style()
    else:
        if _is_boy:
            _human_boy_hair_style_index = (
                (_human_boy_hair_style_index + 1) % HUMAN_BOY_HAIR_STYLE_COUNT
            )
        else:
            _human_girl_hair_style_index = (
                (_human_girl_hair_style_index + 1) % HUMAN_GIRL_HAIR_STYLE_COUNT
            )
        _apply_human_hair_style()


func _cycle_human_hair_category() -> void:
    if _is_elf:
        var elf_next_index: int = int(player.call("next_elf_hair_category"))
        if _is_boy:
            _elf_boy_hair_style_index = elf_next_index
        else:
            _elf_girl_hair_style_index = elf_next_index
    else:
        var human_next_index: int = int(player.call("next_human_hair_category"))
        if _is_boy:
            _human_boy_hair_style_index = human_next_index
        else:
            _human_girl_hair_style_index = human_next_index
    _update_hair_style_controls()


func _apply_human_hair_style() -> void:
    var selected_index: int = (
        _human_boy_hair_style_index if _is_boy else _human_girl_hair_style_index
    )
    player.call("set_human_hair_style", selected_index)
    _update_hair_style_controls()


func _toggle_hair_gender() -> void:
    _is_boy = not _is_boy
    _apply_hair_gender()
    _equip_default_modular_loadout()
    _apply_human_hair_style()
    _apply_elf_hair_style()
    _update_outfit_label()
    _update_equipment_label()


func _apply_hair_gender() -> void:
    var gender_name: String = "Boy" if _is_boy else "Girl"
    player.call("set_hair_gender", gender_name)
    gender_label.text = "GENDER: %s" % gender_name.to_upper()
    gender_button.text = ("SWITCH TO GIRL" if _is_boy else "SWITCH TO BOY")


func _apply_elf_hair_style() -> void:
    var selected_index: int = _elf_boy_hair_style_index if _is_boy else _elf_girl_hair_style_index
    player.call("set_elf_hair_style", selected_index)
    _update_hair_style_controls()


func _toggle_human_hair_view() -> void:
    if _is_elf:
        _elf_hair_back_view_enabled = not _elf_hair_back_view_enabled
        player.call("set_elf_hair_back_view_enabled", _elf_hair_back_view_enabled)
    else:
        _human_hair_back_view_enabled = not _human_hair_back_view_enabled
        player.call("set_human_hair_back_view_enabled", _human_hair_back_view_enabled)
    _update_hair_style_controls()


func _update_hair_style_controls() -> void:
    hair_style_button.disabled = false
    if _is_elf:
        var elf_selected_index: int = (
            _elf_boy_hair_style_index if _is_boy else _elf_girl_hair_style_index
        )
        var elf_selected_count: int = (
            ELF_BOY_HAIR_STYLE_COUNT if _is_boy else ELF_GIRL_HAIR_STYLE_COUNT
        )
        hair_style_button.text = ("NEXT ELF BOY HAIR" if _is_boy else "NEXT ELF GIRL HAIR")
        hair_category_button.disabled = false
        hair_category_button.text = "NEXT CATEGORY"
        var elf_style_name: String = String(player.call("get_elf_hair_style_label"))
        var elf_view_name: String = "BACK" if _elf_hair_back_view_enabled else "FRONT"
        hair_style_label.text = (
            "%02d/%02d  %s  %s"
            % [
                elf_selected_index + 1,
                elf_selected_count,
                elf_style_name,
                elf_view_name,
            ]
        )
    else:
        var human_selected_index: int = (
            _human_boy_hair_style_index if _is_boy else _human_girl_hair_style_index
        )
        var human_selected_count: int = (
            HUMAN_BOY_HAIR_STYLE_COUNT if _is_boy else HUMAN_GIRL_HAIR_STYLE_COUNT
        )
        hair_style_button.text = ("NEXT BOY HAIR" if _is_boy else "NEXT GIRL HAIR")
        hair_category_button.disabled = false
        hair_category_button.text = "NEXT CATEGORY"
        var style_name: String = String(player.call("get_human_hair_style_label"))
        var view_name: String = "BACK" if _human_hair_back_view_enabled else "FRONT"
        hair_style_label.text = (
            "%02d/%02d  %s  %s"
            % [
                human_selected_index + 1,
                human_selected_count,
                style_name,
                view_name,
            ]
        )


func _apply_tone() -> void:
    player.call("apply_skin_tone", SKIN_TONES[_tone_index])
    tone_label.text = SkinPalettes.name_for(SKIN_TONES[_tone_index])


func _apply_species() -> void:
    var species_name: String = "Elf" if _is_elf else "Human"
    player.call("set_species", species_name)
    player.call("set_human_hair_back_view_enabled", _human_hair_back_view_enabled)
    player.call("set_elf_hair_back_view_enabled", _elf_hair_back_view_enabled)
    species_label.text = "HEAD: %s" % species_name.to_upper()
    _update_hair_style_controls()


func _cycle_eye_color() -> void:
    _eye_color_index = (_eye_color_index + 1) % EYE_COLORS.size()
    player.call("set_eye_color", EYE_COLORS[_eye_color_index])
    print("Eye color: ", EYE_COLORS[_eye_color_index])


func _previous_mouth() -> void:
    _mouth_index = int(posmod(_mouth_index - 1, MOUTH_COUNT))
    _apply_mouth()


func _next_mouth() -> void:
    _mouth_index = (_mouth_index + 1) % MOUTH_COUNT
    _apply_mouth()


func _apply_mouth() -> void:
    _is_talking = false
    player.call("set_mouth_index", _mouth_index)
    mouth_label.text = (
        "MOUTH %02d / %02d"
        % [
            _mouth_index + 1,
            MOUTH_COUNT,
        ]
    )
    talk_button.text = "START BABBLE"


func _toggle_talking() -> void:
    _is_talking = not _is_talking
    player.call("set_talking", _is_talking)
    talk_button.text = "STOP BABBLE" if _is_talking else "START BABBLE"


func _return_to_new_life() -> void:
    get_tree().change_scene_to_file("res://scenes/new_life.tscn")


func _open_interaction_test() -> void:
    get_tree().change_scene_to_file("res://scenes/universal_interaction_test_room.tscn")
