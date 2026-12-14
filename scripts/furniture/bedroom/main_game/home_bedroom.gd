extends Node2D
## Actual home room. Does not extend, load, or depend on a development room.
const ROOM_SIZE = Vector2(5680, 4900)
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const FaceMarkings = preload("res://scripts/appearance/face_markings.gd")
const MarkingControls = preload("res://scripts/appearance/face_marking_controls.gd")
const JewelryControls = preload("res://scripts/characters/jewelry/jewelry_controls.gd")
const Profiles = preload("res://scripts/characters/foundation/base_profiles.gd")
const MIDDLE_AGED_APPEARANCE_AGE := 40
const CrawlingBaby = preload("res://scripts/characters/foundation/crawling_baby.gd")
const CharacterRecord = preload("res://scripts/data/character_data.gd")
const CRIB_STAGES := ["newborn", "baby", "infant"]

@export var test_baby_movement := false

var actor: CharacterBody2D
var motor: Node
var binding: Node
var camera: Camera2D
var furniture: Dictionary = {}
var active_character_id := ""
var active_age := ""
var restore_characters: Dictionary = {}
var restore_state: Dictionary = {}
var restore_compatibility: Dictionary = {}
var interface: CanvasLayer
var prompt: Control
var status: Label
var household_picker: OptionButton
var marking_picker: PopupPanel
var face_button: Button
var baby_turn_button: Button
var baby_posture_button: Button
var jewelry_picker: PopupPanel
var jewelry_button: Button


func _ready():
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    if test_baby_movement:
        var player := CharacterRegistry.get_current_player()
        if player == null:
            get_tree().change_scene_to_file.call_deferred("res://scenes/new_life.tscn")
            return
        var test_character := CharacterRecord.from_dict(player.to_dict())
        test_character.set_age(1)
        restore_characters[test_character.character_id] = test_character
    for item in $Furniture.get_children():
        furniture[item.instance_id] = item
    for rect in [
        Rect2(-24, -24, ROOM_SIZE.x + 48, 24),
        Rect2(-24, ROOM_SIZE.y, ROOM_SIZE.x + 48, 24),
        Rect2(-24, 0, 24, ROOM_SIZE.y),
        Rect2(ROOM_SIZE.x, 0, 24, ROOM_SIZE.y)
    ]:
        var body = StaticBody2D.new()
        var shape = CollisionShape2D.new()
        var box = RectangleShape2D.new()
        box.size = rect.size
        shape.shape = box
        body.position = rect.get_center()
        body.add_child(shape)
        add_child(body)
    camera = Camera2D.new()
    camera.position = Vector2(1350, 900)
    camera.zoom = Vector2.ONE * .6
    add_child(camera)
    interface = CanvasLayer.new()
    add_child(interface)
    var panel = NinePatchRect.new()
    panel.texture = load("res://assets/ui/dubyuchi_needs/panel.png")
    panel.position = Vector2(12, 12)
    panel.size = Vector2(600, 68)
    panel.patch_margin_left = 26
    panel.patch_margin_right = 26
    panel.patch_margin_top = 26
    panel.patch_margin_bottom = 26
    interface.add_child(panel)
    status = Label.new()
    status.position = Vector2(20, 12)
    status.add_theme_color_override("font_color", Color("49382c"))
    panel.add_child(status)
    var back = Button.new()
    back.text = "RETURN"
    back.position = Vector2(1110, 20)
    back.size = Vector2(150, 38)
    back.pressed.connect(_return_menu)
    interface.add_child(back)
    for state in ["normal", "hover", "pressed"]:
        var style = StyleBoxTexture.new()
        style.texture = load("res://assets/ui/dubyuchi_inventory/button_" + state + ".png")
        back.add_theme_stylebox_override(state, style)
    household_picker = OptionButton.new()
    household_picker.position = Vector2(640, 20)
    household_picker.size = Vector2(360, 38)
    interface.add_child(household_picker)
    jewelry_picker = JewelryControls.install(interface)
    jewelry_button = Button.new()
    jewelry_button.hide()
    jewelry_button.name = "JewelryButton"
    jewelry_button.text = "JEWELRY"
    jewelry_button.position = Vector2(1008, 20)
    jewelry_button.size = Vector2(92, 38)
    jewelry_button.pressed.connect(_open_jewelry)
    interface.add_child(jewelry_button)
    var current = character(CharacterRegistry.current_player_id)
    var records = (
        restore_characters if not restore_characters.is_empty() else CharacterRegistry.characters
    )
    for member in records.values():
        if (
            current
            and member.household_id == current.household_id
            and (member.life_stage in Profiles.STAGES or member.life_stage in CRIB_STAGES or member.life_stage == "toddler")
        ):
            household_picker.add_item(member.given_name + " · " + member.life_stage.capitalize())
            household_picker.set_item_metadata(household_picker.item_count - 1, member.character_id)
    household_picker.item_selected.connect(
        func(index):
            if not activate_character(household_picker.get_item_metadata(index)):
                _select_active_member()
    )
    for entry in [
        ["SAVE", 1030, CharacterRegistry.save_game], ["LOAD", 1110, CharacterRegistry.load_game]
    ]:
        var button = Button.new()
        button.text = entry[0]
        button.position = Vector2(entry[1], 68)
        button.size = Vector2(74, 32)
        button.pressed.connect(entry[2])
        button.visible = not test_baby_movement
        interface.add_child(button)
    marking_picker = MarkingControls.new()
    marking_picker.name = "FaceMarkingControls"
    interface.add_child(marking_picker)
    var markings := Button.new()
    markings.name = "FaceMarkingsButton"
    markings.text = "FACIAL MARKINGS"
    markings.position = Vector2(640, 68)
    markings.size = Vector2(218, 32)
    markings.pressed.connect(_open_face_markings)
    interface.add_child(markings)
    face_button = Button.new()
    face_button.name = "FaceFeaturesButton"
    face_button.text = "FACE FEATURES"
    face_button.position = Vector2(865, 68)
    face_button.size = Vector2(155, 32)
    face_button.hide()
    face_button.pressed.connect(func(): marking_picker.show_features([MarkingControls.feature_target(actor)]))
    interface.add_child(face_button)
    baby_turn_button = Button.new()
    baby_turn_button.name = "BabyFacing"
    baby_turn_button.text = "VIEW BACK"
    baby_turn_button.position = Vector2(640, 68)
    baby_turn_button.size = Vector2(218, 32)
    baby_turn_button.hide()
    baby_turn_button.focus_mode = Control.FOCUS_NONE
    baby_turn_button.pressed.connect(_turn_baby)
    interface.add_child(baby_turn_button)
    baby_posture_button = Button.new()
    baby_posture_button.name = "BabyPosture"
    baby_posture_button.position = Vector2(865, 68)
    baby_posture_button.size = Vector2(155, 32)
    baby_posture_button.focus_mode = Control.FOCUS_NONE
    baby_posture_button.hide()
    baby_posture_button.pressed.connect(_toggle_baby_posture)
    interface.add_child(baby_posture_button)
    var id = str(restore_state.get("active_character_id", CharacterRegistry.current_player_id))
    activate_character(id)
    if not restore_compatibility.is_empty():
        var crib = $Furniture/CRIB_01.infant_crib
        if active_age not in CRIB_STAGES:
            crib.set_character(current, str(restore_compatibility.current_baby_skin))
        var blanket := "res://assets/babies/blankets/blanket_%s.png" % str(restore_compatibility.current_blanket_color)
        if not ResourceLoader.exists(blanket):
            blanket = "res://assets/babies/blankets/blanket_blue.png"
        crib.baby.get_node("BlanketSprite").texture = load(blanket)
    queue_redraw()


func character(id: String):
    return restore_characters.get(id, CharacterRegistry.get_character(id))


func activate_character(id: String) -> bool:
    if binding and binding.busy():
        return false
    var data = character(id)
    if data == null:
        return false
    marking_picker.hide()
    jewelry_picker.hide()
    face_button.hide()
    baby_turn_button.hide()
    baby_posture_button.hide()
    if actor:
        if prompt:
            prompt.free()
            prompt = null
        actor.free()
        actor = null
        binding = null
        motor = null
    var presentation_gender = "Girl" if str(data.gender).to_lower() in ["girl", "female"] else "Boy"
    active_character_id = id
    active_age = data.life_stage
    jewelry_button.visible = active_age == "toddler" or active_age in Profiles.STAGES
    _select_active_member()
    var sitting := active_age in ["baby", "infant"] and int(data.age) == 1
    $Furniture/CRIB_01.infant_crib.baby.visible = not sitting
    if sitting:
        var baby := CrawlingBaby.new()
        actor = baby
        baby.name = "Player"
        baby.position = Vector2(1450, 1180)
        baby.scale = Vector2.ONE * 4
        baby.bind_character(data)
        add_child(baby)
        household_picker.release_focus()
        baby_turn_button.show()
        baby_posture_button.show()
        _update_baby_controls(baby)
        return true
    if active_age in CRIB_STAGES:
        _refresh_swaddle(data)
        status.text = "HOME · BEDROOM\nInfant in crib"
        camera.position = $Furniture/CRIB_01.position + Vector2(0, -200)
        return true
    if active_age != "child" and active_age in Profiles.STAGES:
        _show_older_character(data, presentation_gender)
        return true
    if active_age not in ["child", "toddler"]:
        status.text = "HOME · BEDROOM\nThis age's interaction animations are pending."
        camera.position = $Furniture/CRIB_01.position + Vector2(0, -200)
        return true
    if active_age == "child":
        actor = load("res://scenes/characters/foundation/child_base.tscn").instantiate()
        actor.name = "Player"
        add_child(actor)
        var had_clothing = data.metadata.has("child_clothing")
        var hair = actor.get_node("ChildHair")
        hair.set_hair_gender(presentation_gender)
        actor.bind_character(data)
        hair.set_style(
            int(
                data.metadata.get("child_hair_style", 242 if presentation_gender == "Girl" else 239)
            )
        )
        actor.set_crow_horn(bool(data.metadata.get("crow_horn_default", false)))
        # Existing metadata owns equipped garments; no separate clothing authority.
        if not had_clothing:
            var c = actor.get_node("ChildClothing")
            var g = "g" if presentation_gender == "Girl" else "b"
            for item in [
                "child_tee_02",
                "ch_" + g + "_shorts_02",
                "ch_" + g + "_sock_02",
                "ch_" + g + "_shoe_sneaker_01"
            ]:
                c.equip_item(item)
        actor.scale = Vector2.ONE * 4
        motor = load("res://scripts/test_rooms/child_gameplay/child_motor.gd").new()
        actor.add_child(motor)
    else:
        actor = load("res://scenes/player_character.tscn").instantiate()
        actor.name = "Player"
        actor.sync_age_with_time_manager = false
        actor.age = data.age
        actor.hair_gender = presentation_gender
        actor.skin_tone = SkinPalettes.character_color(data)
        add_child(actor)
        actor.set_species("Elf" if data.ear_type == "ELF" else "Human")
        actor.bind_face_markings(data)
        actor.get_node("Jewelry").bind_character(data)
        actor.scale = Vector2.ONE * 4
        actor.equip_modular_clothing_item(
            (
                "bsh01_tan_button_chino_shorts"
                if presentation_gender == "Boy"
                else "gp01_navy_drawstring"
            )
        )
    actor.position = Vector2(1450, 1180)
    binding = preload("res://scripts/furniture/bedroom/main_game/bedroom_binding.gd").new()
    binding.name = "BedroomBinding"
    actor.add_child(binding)
    binding.setup(actor, active_age, motor)
    var detector = actor.get_node_or_null("InteractionDetector")
    if detector == null:
        detector = preload("res://scripts/interaction/player_interaction_detector.gd").new()
        detector.name = "InteractionDetector"
        detector.collision_layer = 0
        detector.collision_mask = 4
        var shape = CollisionShape2D.new()
        var circle = CircleShape2D.new()
        circle.radius = 38
        shape.shape = circle
        detector.add_child(shape)
        actor.add_child(detector)
    prompt = load("res://scenes/furniture/bedroom/interaction_prompt.tscn").instantiate()
    prompt.detector_path = detector.get_path()
    interface.add_child(prompt)
    status.text = "HOME · BEDROOM\nE — interact     F6 — save     F9 — load"
    return true


func _show_older_character(data: Resource, presentation_gender: String) -> void:
    var stage := active_age
    # CharacterData groups ages 18–64 under adult. Choose the existing mature
    # sprite for the appearance screen without changing registry age rules.
    if stage == "adult" and data.age >= MIDDLE_AGED_APPEARANCE_AGE:
        stage = "middle_aged"
    actor = load("res://scenes/characters/foundation/%s_base.tscn" % stage).instantiate()
    actor.name = "Player"
    actor.position = Vector2(1450, 1180)
    add_child(actor)
    actor.scale = Vector2.ONE * 4
    var hair := actor.get_node("AgeHair")
    hair.set_hair_gender(presentation_gender)
    actor.bind_character(data)
    actor.set_crow_horn(bool(data.metadata.get("crow_horn_default", false)))
    _dress_older_character(data)
    face_button.show()
    status.text = "HOME · BEDROOM\n%s · F6 — save     F9 — load" % stage.replace("_", " ").capitalize()


func _dress_older_character(data: Resource) -> void:
    var clothing := actor.get_node("FemaleClothing")
    if not clothing.is_eligible():
        clothing = actor.get_node("MaleClothing")
    var slot := "female_clothing" if clothing.name == "FemaleClothing" else "male_clothing"
    if data.metadata.has(slot):
        return
    if slot == "female_clothing":
        clothing.equip_item("ivory_button_tank")
        clothing.equip_item("navy_white_trim_shorts")
    else:
        for part in ["shirt", "bottoms"]:
            var choices: Array = clothing.get_available_item_ids(part)
            if not choices.is_empty():
                clothing.equip_item(choices[0])


func _turn_baby() -> void:
    var baby := actor as CrawlingBaby
    if baby != null:
        baby.set_facing("back" if baby.facing == "front" else "front")
        _update_baby_controls(baby)


func _toggle_baby_posture() -> void:
    var baby := actor as CrawlingBaby
    if baby != null:
        baby.change_posture(not baby.toward_crawl)
        _update_baby_controls(baby)


func _unhandled_key_input(event: InputEvent) -> void:
    if actor is CrawlingBaby and event.is_action_pressed(&"ui_accept") and event is InputEventKey:
        var key: int = event.physical_keycode if event.physical_keycode else event.keycode
        if key == KEY_SPACE:
            _toggle_baby_posture()
            get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
    var baby := actor as CrawlingBaby
    if baby == null:
        return
    var direction := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
    var wasd := Vector2(
        int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
        int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
    )
    baby.advance_motion(delta, wasd.normalized() if not wasd.is_zero_approx() else direction)
    _update_baby_controls(baby)


func _update_baby_controls(baby: CrawlingBaby) -> void:
    baby_turn_button.text = "VIEW FRONT" if baby.facing == "back" else "VIEW BACK"
    baby_posture_button.text = "SIT" if baby.toward_crawl else "CRAWL"
    var room_label := "BABY MOVEMENT TEST" if test_baby_movement else "HOME · BEDROOM"
    var posture := "Sitting" if baby.pose == "sit" else "Crawling"
    if baby.transitioning:
        posture = "Getting onto hands and knees" if baby.toward_crawl else "Sitting down"
    status.text = "%s · %s\nArrows / WASD — move     Space — sit / crawl" % [room_label, posture]


func _refresh_swaddle(data: Resource) -> void:
    var legacy_skin := str(restore_compatibility.get("current_baby_skin", GlobalData.current_baby_skin))
    $Furniture/CRIB_01.infant_crib.set_character(data, legacy_skin)


func _open_jewelry() -> void:
    var equipment := actor.get_node_or_null("Jewelry") if actor != null else null
    if equipment != null:
        jewelry_picker.show_targets([JewelryControls.target(equipment.stage().replace("_", " ").capitalize(), equipment)])


func _open_face_markings() -> void:
    if actor is CrawlingBaby:
        return
    if actor != null:
        var stage: String = "toddler" if active_age == "toddler" else actor.get("life_stage")
        marking_picker.show_targets([MarkingControls.target(actor, stage)])
    elif active_age in CRIB_STAGES:
        var data: Resource = character(active_character_id)
        if data != null:
            marking_picker.show_targets([{
                "stage": "baby",
                "read": func(): return FaceMarkings.from_character(data),
                "apply": func(selections):
                    FaceMarkings.store_for_character(data, selections)
                    _refresh_swaddle(data),
            }])


func _process(_dt):
    var nodes: Array = $Furniture.get_children()
    if actor:
        camera.global_position = actor.global_position + Vector2(0, -120)
        nodes.append(actor)
    nodes.sort_custom(func(a, b): return a.global_position.y < b.global_position.y)
    for i in nodes.size():
        var n = nodes[i]
        if n == actor and binding and binding.busy():
            continue
        n.z_index = 32 + i * 64
        if (
            n.get("definition") is Dictionary
            and n.definition.get("bedroom_action", "") == "walk_over"
        ):
            n.z_index = 1


func bedroom_busy() -> bool:
    return binding != null and binding.busy()


func _return_menu():
    if not bedroom_busy():
        get_tree().change_scene_to_file("res://scenes/new_life.tscn")


func _draw():
    draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("c6bea6"))
    for y in range(0, int(ROOM_SIZE.y), 100):
        draw_line(Vector2(0, y), Vector2(ROOM_SIZE.x, y), Color("b6ad95"), 1)
    draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("526f68"), false, 8)


func _select_active_member():
    if household_picker:
        for i in household_picker.item_count:
            if household_picker.get_item_metadata(i) == active_character_id:
                household_picker.select(i)
