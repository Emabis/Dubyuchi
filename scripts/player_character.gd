extends CharacterBody2D

const ToddlerUpdos = preload("res://scripts/characters/toddler_straight_updos.gd")
const SkinPalettes = preload("res://scripts/appearance/skin_palettes.gd")
const FaceMarkings = preload("res://scripts/appearance/face_markings.gd")
const JewelryEquipment = preload("res://scripts/characters/jewelry/jewelry_equipment.gd")
const SkinArt = preload("res://scripts/appearance/skin_art.gd")
@export var toddler_updo_fastenings: Dictionary = {}

const EarAppearance = preload("res://scripts/appearance/ear_appearance.gd")
var ear_appearance = EarAppearance.new()
var independent_ears: bool = false
var _ear_type: String = "HUMAN"
var ear_type: String:
    get:
        return _ear_type if independent_ears else species.to_upper()
    set(value):
        set_ear_type(value)

const ToddlerMotionScript = preload("res://scripts/movement/toddler_motion.gd")
const ToddlerVisuals = preload("res://scripts/movement/toddler_visual_frames.gd")

@export_group("Toddler Movement")
@export var uses_toddler_movement: bool = true
@export_range(1.0, 2.0, 0.05) var toddler_run_speed_multiplier: float = 1.55
@export_range(0.0, 1.0, 0.005) var toddler_run_fall_chance: float = 0.035
@export_range(1.0, 30.0, 0.5) var toddler_run_check_interval: float = 4.0
@export_range(1.0, 30.0, 0.5) var toddler_fall_check_cooldown: float = 6.0
@export_range(0.7, 1.2, 0.05) var toddler_fallen_pause: float = 0.9
@export_range(1.0, 8.0, 0.25) var toddler_hop_height: float = 4.0
@export_range(50.0, 400.0, 10.0) var toddler_hop_gravity: float = 200.0
@export_group("")

var toddler_motion = ToddlerMotionScript.new()
var _toddler_visual_offset := Vector2.ZERO
var _preparing_toddler_frames := false

const ClothingInventoryScript = preload("res://scripts/clothing_inventory.gd")
const ModularClothingCatalogScript = preload("res://scripts/modular_clothing_catalog.gd")

signal hood_state_changed(is_up: bool)
signal rest_wake_requested

@export_range(0, 160, 1) var age: int = 3
@export var sync_age_with_time_manager: bool = true
@export var skin_tone: Color = Color("333333")
@export_enum("Blond", "Strawberry Blond", "Dark Brown", "Black", "Light Brown", "Ginger")
var hair_color_name: String = "Blond"
@export_range(0, 154, 1) var human_hair_style_index: int = 0
@export_range(0, 80, 1) var elf_hair_style_index: int = 0
@export_enum("Girl", "Boy") var hair_gender: String = "Girl"
@export var movement_enabled: bool = true
@export_enum("Human", "Elf") var species: String = "Human"
@export var tshirt_style: String = "01_red"
@export_enum("Blue", "Brown", "Dark Brown", "Green", "Hazel") var eye_color: String = "Blue"
@export_range(0, 26, 1) var mouth_index: int = 0
@export_range(1.0, 10.0, 0.1) var blink_interval_min: float = 2.4
@export_range(1.0, 12.0, 0.1) var blink_interval_max: float = 5.2
@export_range(0.0, 10.0, 0.25) var arm_swing_degrees: float = 5.0
@export_range(0.0, 8.0, 0.25) var leg_swing_degrees: float = 3.0
@export var swing_speed: float = 8.0

const WALK_SPEED_BASE: float = 120.0
const RUN_MULTIPLIER: float = 1.6
const CRAWL_SPEED: float = 40.0
const TODDLER_WALK_SPEED: float = 70.0
const MOUTH_COUNT: int = 27
const HUMAN_CLASSIC_HAIR_STYLE_COUNT: int = 11
const HUMAN_MODULATE_HAIR_STYLE_COUNT: int = 52
const HUMAN_MEDIUM_HAIR_STYLE_COUNT: int = 52
const HUMAN_MEDIUM_HAIR_START_INDEX: int = (
    HUMAN_CLASSIC_HAIR_STYLE_COUNT + HUMAN_MODULATE_HAIR_STYLE_COUNT
)
const HUMAN_UPDO_HAIR_STYLE_COUNT: int = 40
const HUMAN_UPDO_HAIR_START_INDEX: int = (
    HUMAN_MEDIUM_HAIR_START_INDEX + HUMAN_MEDIUM_HAIR_STYLE_COUNT
)
const HUMAN_HAIR_STYLE_COUNT: int = HUMAN_UPDO_HAIR_START_INDEX + HUMAN_UPDO_HAIR_STYLE_COUNT
const HUMAN_BOY_HAIR_STYLE_COUNT: int = 40
const ELF_BOY_HAIR_STYLE_COUNT: int = 40
const ELF_CLASSIC_HAIR_STYLE_COUNT: int = 10
const ELF_MEDIUM_HAIR_STYLE_COUNT: int = 31
const ELF_MEDIUM_HAIR_START_INDEX: int = ELF_CLASSIC_HAIR_STYLE_COUNT
const ELF_UPDO_HAIR_STYLE_COUNT: int = 40
const ELF_UPDO_HAIR_START_INDEX: int = ELF_MEDIUM_HAIR_START_INDEX + ELF_MEDIUM_HAIR_STYLE_COUNT
const ELF_HAIR_STYLE_COUNT: int = ELF_UPDO_HAIR_START_INDEX + ELF_UPDO_HAIR_STYLE_COUNT
const HUMAN_ORIGINAL_BOB_SCALE: Vector2 = Vector2(1.45, 1.0)
const HUMAN_IMPORTED_HAIR_SCALE: Vector2 = Vector2.ONE
const HUMAN_STYLE_01_EAR_LEFT_POSITION: Vector2 = Vector2(-12.4211, -10.0)
const HUMAN_STYLE_01_EAR_RIGHT_POSITION: Vector2 = Vector2(12.5, -10.0)
const HUMAN_IMPORTED_EAR_LEFT_POSITION: Vector2 = Vector2(-14.4211, -10.0)
const HUMAN_IMPORTED_EAR_RIGHT_POSITION: Vector2 = Vector2(14.5, -10.0)
const HUMAN_MODULATE_HAIR_ROOT: String = "res://assets/hair/human_modulate_52/sprites_43x64"
const HUMAN_MODULATE_HAIR_CATEGORIES: Array[String] = [
    "coily",
    "curly",
    "wavy",
    "straight",
]
const HUMAN_MODULATE_HAIR_CATEGORY_COUNTS: Array[int] = [
    14,
    14,
    12,
    12,
]
const HUMAN_MEDIUM_HAIR_ROOT: String = "res://assets/hair/human_medium_52/sprites_43x64/medium"
const HUMAN_MEDIUM_HAIR_CATEGORIES: Array[String] = [
    "straight",
    "wavy",
    "curly",
    "coily",
]
const HUMAN_MEDIUM_HAIR_CATEGORY_COUNTS: Array[int] = [
    14,
    14,
    12,
    12,
]
const HUMAN_UPDO_HAIR_ROOT: String = "res://assets/hair/human_updo_40/sprites_43x64/updo"
const HUMAN_UPDO_HAIR_CATEGORIES: Array[String] = [
    "straight",
    "wavy",
    "curly",
    "coily",
]
const HUMAN_UPDO_HAIR_CATEGORY_COUNTS: Array[int] = [
    10,
    10,
    10,
    10,
]
const HUMAN_BOY_HAIR_ROOT: String = "res://assets/hair/human_boy_40/sprites_43x64"
const HUMAN_BOY_HAIR_CATEGORIES: Array[String] = [
    "straight",
    "wavy",
    "curly",
    "coily",
]
const HUMAN_BOY_HAIR_CATEGORY_COUNTS: Array[int] = [
    10,
    10,
    10,
    10,
]
const HUMAN_BOY_HAIR_CATEGORY_STARTS: Array[int] = [
    0,
    10,
    20,
    30,
]
const ELF_BOY_HAIR_ROOT: String = "res://assets/hair/elf_boy_40/sprites_43x64"
const ELF_BOY_HAIR_CATEGORIES: Array[String] = [
    "straight",
    "wavy",
    "curly",
    "coily",
]
const ELF_BOY_HAIR_CATEGORY_COUNTS: Array[int] = [
    10,
    10,
    10,
    10,
]
const ELF_BOY_HAIR_CATEGORY_STARTS: Array[int] = [
    0,
    10,
    20,
    30,
]
const ELF_MEDIUM_HAIR_ROOT: String = "res://assets/hair/elf_medium_31/sprites_43x64/medium"
const ELF_MEDIUM_HAIR_CATEGORIES: Array[String] = [
    "wavy",
    "curly",
    "coily",
]
const ELF_MEDIUM_HAIR_CATEGORY_COUNTS: Array[int] = [
    9,
    12,
    10,
]
const ELF_UPDO_HAIR_ROOT: String = "res://assets/hair/elf_updo_40/sprites_43x64/updo"
const ELF_UPDO_HAIR_CATEGORIES: Array[String] = [
    "straight",
    "wavy",
    "curly",
    "coily",
]
const ELF_UPDO_HAIR_CATEGORY_COUNTS: Array[int] = [
    10,
    10,
    10,
    10,
]
const ELF_HAIR_CATEGORY_STARTS: Array[int] = [
    0,
    10,
    19,
    31,
    41,
    51,
    61,
    71,
]
const ELF_HAIR_CATEGORY_COUNTS: Array[int] = [
    10,
    9,
    12,
    10,
    10,
    10,
    10,
    10,
]
const HUMAN_HAIR_CATEGORY_STARTS: Array[int] = [
    0,
    11,
    25,
    39,
    51,
    63,
    77,
    91,
    103,
    115,
    125,
    135,
    145,
]
const HUMAN_HAIR_CATEGORY_COUNTS: Array[int] = [
    11,
    14,
    14,
    12,
    12,
    14,
    14,
    12,
    12,
    10,
    10,
    10,
    10,
]
const HAIR_PALETTES: Dictionary = {
    "Blond": Color("d9b45b"),
    "Strawberry Blond": Color("c97852"),
    "Dark Brown": Color("3a2118"),
    "Black": Color("1b1c22"),
    "Light Brown": Color("8a5a3a"),
    "Ginger": Color("b94f28"),
}
const HUMAN_HAIR_REAR_TEXTURES: Array[Texture2D] = [
    preload("res://assets/hair/hair_style_01_back.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_02_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_03_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_04_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_05_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_06_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_07_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_08_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_09_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_10_rear_full_v3.png"),
    preload("res://assets/hair/human_full_back_v3/rear_layer/human_hair_style_11_rear_full_v3.png"),
]
const HUMAN_HAIR_FRONT_TEXTURES: Array[Texture2D] = [
    preload("res://assets/hair/hair_style_01_front.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_02_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_03_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_04_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_05_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_06_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_07_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_08_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_09_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_10_front_v2.png"),
    preload("res://assets/hair/human_visible_fit_v2/front_layer/human_hair_style_11_front_v2.png"),
]
const ELF_HAIR_REAR_TEXTURES: Array[Texture2D] = [
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_01_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_02_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_03_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_04_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_05_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_06_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_07_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_08_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_09_rear_layer.png"),
    preload("res://assets/hair/elf_only/front_view/rear_layer/elf_hair_style_10_rear_layer.png"),
]
const ELF_HAIR_FRONT_TEXTURES: Array[Texture2D] = [
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_01_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_02_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_03_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_04_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_05_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_06_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_07_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_08_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_09_front_layer.png"),
    preload("res://assets/hair/elf_only/front_view/front_layer/elf_hair_style_10_front_layer.png"),
]
const EYE_FRAMES_BLUE: SpriteFrames = preload("res://assets/eyes/frames/eye_frames_blue.tres")
const EYE_FRAMES_BROWN: SpriteFrames = preload("res://assets/eyes/frames/eye_frames_brown.tres")
const EYE_FRAMES_DARK_BROWN: SpriteFrames = preload(
    "res://assets/eyes/frames/eye_frames_dark_brown.tres"
)
const EYE_FRAMES_GREEN: SpriteFrames = preload("res://assets/eyes/frames/eye_frames_green.tres")
const EYE_FRAMES_HAZEL: SpriteFrames = preload("res://assets/eyes/frames/eye_frames_hazel.tres")

@onready var skeleton: Node2D = $Skeleton
@onready var toddler_body_animation: AnimatedSprite2D = $ToddlerBodyAnimation
@onready var clothing_equipment: ClothingEquipment = $ClothingLayers
@onready var hood_layer: Node2D = $ClothingLayers/HoodLayer
@onready var hood_front: AnimatedSprite2D = $ClothingLayers/HoodLayer/Front
@onready var hood_back: AnimatedSprite2D = $ClothingLayers/HoodLayer/Back
@onready var eye_skin: AnimatedSprite2D = $Skeleton/HeadJoint/EyeSkin
@onready var eyes: AnimatedSprite2D = $Skeleton/HeadJoint/Eyes
@onready var mouth_skin: AnimatedSprite2D = $Skeleton/HeadJoint/MouthSkin
@onready var mouth: AnimatedSprite2D = $Skeleton/HeadJoint/MouthDetails
@onready var blink_timer: Timer = $BlinkTimer
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var left_shoulder: Node2D = $Skeleton/ArmLeftShoulder
@onready var left_elbow: Node2D = $Skeleton/ArmLeftShoulder/ArmLeftElbow
@onready var right_shoulder: Node2D = $Skeleton/ArmRightShoulder
@onready var right_elbow: Node2D = $Skeleton/ArmRightShoulder/ArmRightElbow
@onready var left_hip: Node2D = $Skeleton/LegLeftHip
@onready var left_knee: Node2D = $Skeleton/LegLeftHip/LegLeftKnee
@onready var right_hip: Node2D = $Skeleton/LegRightHip
@onready var right_knee: Node2D = $Skeleton/LegRightHip/LegRightKnee
@onready var head_joint: Node2D = $Skeleton/HeadJoint
@onready var human_hair_back: Sprite2D = $Skeleton/HeadJoint/HumanHairBack
@onready var human_hair_front: Sprite2D = $Skeleton/HeadJoint/HumanHairFront
@onready var human_hair_back_view: Sprite2D = $Skeleton/HeadJoint/HumanHairBackView
@onready var human_hair_tie_front: Sprite2D = $Skeleton/HeadJoint/HumanHairTieFront
@onready var human_hair_tie_back_view: Sprite2D = $Skeleton/HeadJoint/HumanHairTieBackView
@onready var elf_hair_rear: Sprite2D = $Skeleton/HeadJoint/ElfHairRear
@onready var elf_hair_front: Sprite2D = $Skeleton/HeadJoint/ElfHairFront
@onready var elf_hair_back_view: Sprite2D = $Skeleton/HeadJoint/ElfHairBackView
@onready var elf_hair_tie_front: Sprite2D = $Skeleton/HeadJoint/ElfHairTieFront
@onready var elf_hair_tie_back_view: Sprite2D = $Skeleton/HeadJoint/ElfHairTieBackView
@onready var human_head: Sprite2D = $Skeleton/HeadJoint/Head
@onready var ear_left: Sprite2D = $Skeleton/HeadJoint/EarLeft
@onready var ear_right: Sprite2D = $Skeleton/HeadJoint/EarRight
@onready var elf_head: Sprite2D = $Skeleton/HeadJoint/ElfHead

const SKELETON_REST_Y: float = -32.0
const HEAD_JOINT_REST_POSITION: Vector2 = Vector2(21.5, 25.0)
const MODULAR_BODY_SPRITES: Array[NodePath] = [
    ^"Skeleton/Torso",
    ^"Skeleton/ArmLeftShoulder/ArmLeftUpper",
    ^"Skeleton/ArmLeftShoulder/ArmLeftElbow/ArmLeftLower",
    ^"Skeleton/ArmRightShoulder/ArmRightUpper",
    ^"Skeleton/ArmRightShoulder/ArmRightElbow/ArmRightLower",
    ^"Skeleton/LegLeftHip/LegLeftUpper",
    ^"Skeleton/LegLeftHip/LegLeftKnee/LegLeftLower",
    ^"Skeleton/LegRightHip/LegRightUpper",
    ^"Skeleton/LegRightHip/LegRightKnee/LegRightLower",
]
const SKIN_SPRITES: Array[NodePath] = [
    ^"Skeleton/Torso",
    ^"Skeleton/HeadJoint/Head",
    ^"Skeleton/HeadJoint/EarLeft",
    ^"Skeleton/HeadJoint/EarRight",
    ^"Skeleton/HeadJoint/ElfHead",
    ^"Skeleton/ArmLeftShoulder/ArmLeftUpper",
    ^"Skeleton/ArmLeftShoulder/ArmLeftElbow/ArmLeftLower",
    ^"Skeleton/ArmRightShoulder/ArmRightUpper",
    ^"Skeleton/ArmRightShoulder/ArmRightElbow/ArmRightLower",
    ^"Skeleton/LegLeftHip/LegLeftUpper",
    ^"Skeleton/LegLeftHip/LegLeftKnee/LegLeftLower",
    ^"Skeleton/LegRightHip/LegRightUpper",
    ^"Skeleton/LegRightHip/LegRightKnee/LegRightLower",
]
const SKIN_AREAS := {
    "Head": "Head", "ElfHead": "Head", "EarLeft": "Ear", "EarRight": "Ear",
    "Torso": "Torso", "ArmLeftUpper": "UpperArmL", "ArmRightUpper": "UpperArmR",
    "ArmLeftLower": "LowerArmL", "ArmRightLower": "LowerArmR", "LegLeftUpper": "ThighL",
    "LegRightUpper": "ThighR", "LegLeftLower": "CalfL", "LegRightLower": "CalfR",
}
const TODDLER_WALK_POSE_INDICES: Array[int] = [0, 1, 2, 1]
const TSHIRT_STYLES: Array[String] = [
    "01_red",
    "02_blue_star",
    "03_green",
    "04_pink_heart",
    "05_yellow",
    "06_white_blue_stripes",
    "07_orange_flower",
    "08_teal",
    "09_purple",
    "10_black_smiley",
    "11_green_raglan",
    "12_blue_duck",
]
const TODDLER_HEAD_POSE_POSITIONS: Array[Vector2] = [
    Vector2(23.7, 25.0),
    Vector2(22.0, 25.0),
    Vector2(21.1, 25.2),
    Vector2(23.5, 33.0),
    Vector2(25.6, 35.6),
    Vector2(23.3, 42.8),
    Vector2(20.1, 50.8),
    Vector2(20.2, 50.8),
]
const TODDLER_HEAD_POSE_ROTATIONS: Array[float] = [
    0.0,
    0.0,
    0.0,
    9.0,
    10.0,
    8.0,
    6.0,
    0.0,
]

var current_speed: float = 0.0
var is_fallen: bool = false
var _walk_phase: float = 0.0
var _fall_recovery_id: int = 0
var _is_talking: bool = false
var _face_markings := {}
var _face_marking_character: Resource
var _human_hair_back_view_enabled: bool = false
var _elf_hair_back_view_enabled: bool = false
var _hood_is_up: bool = false
var _hood_transition_active: bool = false
var _hood_transition_id: int = 0
var _current_outfit_is_hooded: bool = false
var _active_hood_slot: String = ""
var _active_hood_item_id: String = ""
var _external_interaction_lock_count: int = 0
var _is_resting: bool = false
var _eyes_forced_closed: bool = false
var _bed_animation_active: bool = false
var _bed_visual_root: Node2D = null
var _bed_visual_states: Array[Dictionary] = []
var pocket_inventory: RefCounted = ClothingInventoryScript.new()
var modular_clothing_catalog: RefCounted = ModularClothingCatalogScript.new()


func _ready() -> void:
    var requested_independent_ears := independent_ears
    independent_ears = false
    if sync_age_with_time_manager:
        age = TimeManager.current_age
        TimeManager.birthday_arrived.connect(_on_birthday_arrived)
    toddler_body_animation.frame_changed.connect(_on_toddler_body_frame_changed)
    toddler_body_animation.animation_changed.connect(_on_toddler_body_animation_changed)
    blink_timer.timeout.connect(_on_blink_timer_timeout)
    eyes.animation_finished.connect(_on_eye_animation_finished)
    update_movement_for_age()
    apply_skin_tone(skin_tone)
    set_hair_color(hair_color_name)
    set_human_hair_style(human_hair_style_index)
    set_elf_hair_style(elf_hair_style_index)
    set_species(species)
    if requested_independent_ears:
        independent_ears = true
        _update_hair_visibility()
    set_tshirt_style(tshirt_style)
    set_eye_color(eye_color)
    set_mouth_index(mouth_index)
    _set_toddler_animation_for_age()
    if uses_toddler_movement:
        toddler_motion.setup(self)
        clothing_equipment.equipment_changed.connect(_on_toddler_equipment_changed)

    JewelryEquipment.attach(self, "toddler")
    ToddlerUpdos.attach_controls(self)
    preload("res://scripts/characters/approved_hats/hat_controller.gd").attach(self)

func _on_toddler_equipment_changed(_items: Array) -> void:
    _refresh_equipment_capacity()
    if not uses_toddler_movement or _preparing_toddler_frames:
        return
    _preparing_toddler_frames = true
    ToddlerVisuals.prepare_actor(self)
    _preparing_toddler_frames = false
    _sync_diaper_animation()


func can_start_toddler_interaction() -> bool:
    return toddler_motion.can_start_interaction() if uses_toddler_movement else not is_fallen


func _physics_process(delta: float) -> void:
    if uses_toddler_movement:
        toddler_motion.step(delta, _get_movement_input(), Input.is_action_pressed(&"run"))
        return
    if _hood_transition_active:
        velocity = Vector2.ZERO
        move_and_slide()
        return
    if _external_interaction_lock_count > 0:
        velocity = Vector2.ZERO
        if has_node("SittingState") and $SittingState.active:
            return
        if _bed_animation_active:
            move_and_slide()
            return
        if _is_resting:
            _keep_sleep_pose()
        else:
            _reset_pose(delta)
        move_and_slide()
        return
    if not movement_enabled or age == 0:
        velocity = Vector2.ZERO
        _reset_pose(delta)
        move_and_slide()
        return
    if is_fallen:
        velocity = Vector2.ZERO
        move_and_slide()
        return

    var input_direction := _get_movement_input()
    var speed_multiplier: float = 1.0
    if Input.is_key_pressed(KEY_SHIFT) and age >= 6:
        speed_multiplier = RUN_MULTIPLIER

    velocity = input_direction * current_speed * speed_multiplier
    move_and_slide()
    _animate_walk(delta)


func _get_movement_input() -> Vector2:
    var input_direction: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
    var wasd_direction := Vector2(
        (
            (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0)
            - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
        ),
        (
            (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
            - (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
        )
    )
    if not wasd_direction.is_zero_approx():
        input_direction = wasd_direction.normalized()
    return input_direction


func begin_external_interaction() -> void:
    if uses_toddler_movement:
        toddler_motion.suspend_for_interaction()
    _external_interaction_lock_count += 1
    velocity = Vector2.ZERO


func end_external_interaction() -> void:
    _external_interaction_lock_count = maxi(0, _external_interaction_lock_count - 1)


func is_external_interaction_locked() -> bool:
    return _external_interaction_lock_count > 0


func is_resting() -> bool:
    return _is_resting


func get_bed_animation_anchor_global_position() -> Vector2:
    return head_joint.global_position


func begin_bed_animation(head_attachment: Node2D) -> bool:
    if _bed_animation_active or head_attachment == null:
        return false
    _fall_recovery_id += 1
    is_fallen = false
    begin_external_interaction()
    _is_resting = true
    _bed_animation_active = true
    velocity = Vector2.ZERO
    body_collision.disabled = true

    # Move the existing visual layers together. The white bed atlas is a
    # pose reference; it must never replace the player's skin and outfit.
    var actor_scale := global_scale
    _bed_visual_root = Node2D.new()
    _bed_visual_root.name = "LiveCharacterVisuals"
    head_attachment.add_child(_bed_visual_root)
    _bed_visual_root.scale = actor_scale / head_attachment.global_scale
    _bed_visual_root.modulate = modulate
    _bed_visual_states.clear()
    for visual: Node2D in [skeleton, toddler_body_animation, clothing_equipment]:
        (
            _bed_visual_states
            . append(
                {
                    "node": visual,
                    "parent": visual.get_parent(),
                    "index": visual.get_index(),
                    "transform": visual.transform,
                }
            )
        )
    for state: Dictionary in _bed_visual_states:
        var visual := state["node"] as Node2D
        visual.reparent(_bed_visual_root, false)
    apply_bed_animation_frame(0)
    _set_eyes_closed(false)
    return true


func apply_bed_animation_frame(frame_index: int) -> void:
    if not _bed_animation_active or not is_instance_valid(_bed_visual_root):
        return
    # These are the existing matching body AND clothing poses: step, bend,
    # kneel, settle. No garment is removed or replaced for the bed sequence.
    var pose_indices: Array[int] = [1, 3, 4, 5, 6, 7, 7, 7]
    var pose_index := pose_indices[clampi(frame_index, 0, 7)]
    if toddler_body_animation.visible:
        var pose_animation: StringName = &"idle" if pose_index == 1 else &"fall"
        var pose_frame := 0 if pose_index == 1 else pose_index - 3
        toddler_body_animation.animation = pose_animation
        toddler_body_animation.set_frame_and_progress(pose_frame, 0.0)
        toddler_body_animation.pause()
        _apply_current_toddler_head_pose()
        _sync_diaper_animation()
    # The bed's attachment marks the neck. Anchor all layers to the same
    # point so changing pose cannot leave a floating head or detached shirt.
    _bed_visual_root.position = -(skeleton.transform * head_joint.position) * _bed_visual_root.scale


func set_bed_sleeping(sleeping: bool) -> void:
    if _bed_animation_active:
        _set_eyes_closed(sleeping)


func end_bed_animation(stand_global_position: Vector2) -> void:
    if not _bed_animation_active:
        return
    for state: Dictionary in _bed_visual_states:
        var visual := state["node"] as Node2D
        var original_parent := state["parent"] as Node
        if is_instance_valid(visual) and is_instance_valid(original_parent):
            visual.reparent(original_parent, false)
            visual.transform = state["transform"]
            original_parent.move_child(visual, int(state["index"]))
    _bed_visual_states.clear()
    if is_instance_valid(_bed_visual_root):
        _bed_visual_root.queue_free()
    _bed_visual_root = null
    _bed_animation_active = false
    _is_resting = false
    global_position = stand_global_position
    body_collision.disabled = false
    _set_eyes_closed(false)
    if toddler_body_animation.visible:
        toddler_body_animation.play(&"idle")
        _apply_current_toddler_head_pose()
        _sync_diaper_animation()
    end_external_interaction()


func begin_resting(rest_global_position: Vector2) -> void:
    if _is_resting:
        global_position = rest_global_position
        _keep_sleep_pose()
        return
    _fall_recovery_id += 1
    is_fallen = false
    begin_external_interaction()
    _is_resting = true
    velocity = Vector2.ZERO
    body_collision.disabled = true
    global_position = rest_global_position
    _keep_sleep_pose()


func _keep_sleep_pose() -> void:
    if not _eyes_forced_closed:
        _set_eyes_closed(true)
    if not toddler_body_animation.visible or toddler_body_animation.sprite_frames == null:
        return
    if toddler_body_animation.animation != &"fall":
        toddler_body_animation.animation = &"fall"
    var last_frame: int = maxi(toddler_body_animation.sprite_frames.get_frame_count(&"fall") - 1, 0)
    if toddler_body_animation.frame != last_frame:
        toddler_body_animation.frame = last_frame
    toddler_body_animation.pause()
    _apply_current_toddler_head_pose()
    _sync_diaper_animation()


func end_resting(stand_global_position: Vector2) -> void:
    if not _is_resting:
        return
    _is_resting = false
    global_position = stand_global_position
    body_collision.disabled = false
    _set_eyes_closed(false)
    if toddler_body_animation.visible:
        toddler_body_animation.play(&"idle")
        _apply_current_toddler_head_pose()
        _sync_diaper_animation()
    end_external_interaction()


func _unhandled_input(event: InputEvent) -> void:
    if uses_toddler_movement and not event.is_echo() and event.is_action_pressed(&"jump"):
        if toddler_motion.request_jump():
            get_viewport().set_input_as_handled()
        return
    if not _is_resting:
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_W or event.keycode == KEY_SPACE:
            rest_wake_requested.emit()
            get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
    if not _is_resting:
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_W or event.keycode == KEY_SPACE:
            rest_wake_requested.emit()
            get_viewport().set_input_as_handled()


func _on_birthday_arrived(new_age: int) -> void:
    age = new_age
    update_movement_for_age()
    _set_toddler_animation_for_age()
    print("Character aged up to: ", age)


func update_movement_for_age() -> void:
    # Explicit playable mode, independent of the unfinished age system.
    if uses_toddler_movement:
        current_speed = TODDLER_WALK_SPEED
        return
    match age:
        0:
            current_speed = 0.0
        1:
            current_speed = CRAWL_SPEED
        2, 3, 4, 5:
            current_speed = TODDLER_WALK_SPEED
        _:
            current_speed = WALK_SPEED_BASE


func trigger_fall() -> void:
    if uses_toddler_movement:
        toddler_motion.trigger_fall()


func apply_skin_tone(color: Color) -> void:
    skin_tone = SkinPalettes.normalize(color)
    if not is_instance_valid(toddler_body_animation):
        return
    SkinArt.animation(toddler_body_animation, skin_tone, "ToddlerBody")
    for sprite_path in SKIN_SPRITES:
        var sprite: Sprite2D = get_node_or_null(sprite_path) as Sprite2D
        if sprite != null:
            var area: String = SKIN_AREAS[str(sprite.name)]
            SkinArt.sprite(sprite, skin_tone, area, true, null, area == "Head")
    SkinArt.animation(eye_skin, skin_tone, "FaceDetail")
    SkinArt.animation(mouth_skin, skin_tone, "FaceDetail")
    if independent_ears:
        ear_appearance.apply(self, _ear_type)
    _refresh_face_markings()


func get_face_markings() -> Dictionary:
    return _face_markings.duplicate()


func bind_face_markings(data: Resource) -> void:
    _face_marking_character = data
    set_face_markings(FaceMarkings.from_character(data))


func set_face_markings(value: Dictionary) -> void:
    _face_markings = FaceMarkings.clean(value)
    FaceMarkings.store_for_character(_face_marking_character, _face_markings)
    if is_instance_valid(human_head):
        _refresh_face_markings()


func _refresh_face_markings() -> void:
    var back := _elf_hair_back_view_enabled if species == "Elf" else _human_hair_back_view_enabled
    for head in [human_head, elf_head]:
        FaceMarkings.apply(head, "toddler", _face_markings, skin_tone, back or not head.visible)


func _hair_sprites() -> Array[Sprite2D]:
    return [
        human_hair_back,
        human_hair_front,
        human_hair_back_view,
        elf_hair_rear,
        elf_hair_front,
        elf_hair_back_view,
    ]


func set_hair_color(new_hair_color_name: String) -> void:
    var normalized_name: String = new_hair_color_name.strip_edges()
    if not HAIR_PALETTES.has(normalized_name):
        normalized_name = "Blond"
    hair_color_name = normalized_name
    var selected_color: Color = HAIR_PALETTES[normalized_name]
    apply_hair_color(selected_color)


func apply_hair_color(color: Color) -> void:
    for hair_sprite in _hair_sprites():
        hair_sprite.self_modulate = Color.WHITE
        hair_sprite.set_instance_shader_parameter(&"hair_base_color", color)
    ToddlerUpdos.apply(self, "Human")
    ToddlerUpdos.apply(self, "Elf")


func set_human_hair_style(new_index: int) -> void:
    ToddlerUpdos.reset_palette(self, "Human")
    if hair_gender == "Boy":
        human_hair_style_index = int(posmod(new_index, HUMAN_BOY_HAIR_STYLE_COUNT))
        var boy_definition: Dictionary = _human_boy_hair_definition(human_hair_style_index)
        human_hair_back.texture = load(String(boy_definition["rear_layer"])) as Texture2D
        human_hair_front.texture = load(String(boy_definition["front_layer"])) as Texture2D
        human_hair_back_view.texture = load(String(boy_definition["back_view"])) as Texture2D
        human_hair_tie_front.texture = null
        human_hair_tie_back_view.texture = null
        human_hair_back.scale = HUMAN_IMPORTED_HAIR_SCALE
        human_hair_front.scale = HUMAN_IMPORTED_HAIR_SCALE
        human_hair_back_view.scale = HUMAN_IMPORTED_HAIR_SCALE
        human_hair_tie_front.scale = HUMAN_IMPORTED_HAIR_SCALE
        human_hair_tie_back_view.scale = HUMAN_IMPORTED_HAIR_SCALE
        ear_left.position = HUMAN_IMPORTED_EAR_LEFT_POSITION
        ear_right.position = HUMAN_IMPORTED_EAR_RIGHT_POSITION
        ToddlerUpdos.apply(self, "Human")
        _update_hair_visibility()
        return
    human_hair_style_index = int(posmod(new_index, HUMAN_HAIR_STYLE_COUNT))
    if human_hair_style_index < HUMAN_CLASSIC_HAIR_STYLE_COUNT:
        human_hair_back.texture = HUMAN_HAIR_REAR_TEXTURES[human_hair_style_index]
        human_hair_front.texture = HUMAN_HAIR_FRONT_TEXTURES[human_hair_style_index]
        # The repaired classic rear layer is also the safest complete
        # rear-facing fallback for the original 11 styles.
        human_hair_back_view.texture = HUMAN_HAIR_REAR_TEXTURES[human_hair_style_index]
    elif human_hair_style_index < HUMAN_MEDIUM_HAIR_START_INDEX:
        var pack_index: int = human_hair_style_index - HUMAN_CLASSIC_HAIR_STYLE_COUNT
        var definition: Dictionary = _human_modulate_hair_definition(pack_index)
        human_hair_back.texture = load(String(definition["rear_layer"])) as Texture2D
        human_hair_front.texture = load(String(definition["front_layer"])) as Texture2D
        human_hair_back_view.texture = load(String(definition["back_view"])) as Texture2D
    elif human_hair_style_index < HUMAN_UPDO_HAIR_START_INDEX:
        var medium_index: int = human_hair_style_index - HUMAN_MEDIUM_HAIR_START_INDEX
        var medium_definition: Dictionary = _human_medium_hair_definition(medium_index)
        human_hair_back.texture = load(String(medium_definition["rear_layer"])) as Texture2D
        human_hair_front.texture = load(String(medium_definition["front_layer"])) as Texture2D
        human_hair_back_view.texture = load(String(medium_definition["back_view"])) as Texture2D
        human_hair_tie_front.texture = null
        human_hair_tie_back_view.texture = null
    else:
        var updo_index: int = human_hair_style_index - HUMAN_UPDO_HAIR_START_INDEX
        var updo_definition: Dictionary = _human_updo_hair_definition(updo_index)
        human_hair_back.texture = load(String(updo_definition["rear_layer"])) as Texture2D
        human_hair_front.texture = load(String(updo_definition["front_layer"])) as Texture2D
        human_hair_back_view.texture = load(String(updo_definition["back_view"])) as Texture2D
        human_hair_tie_front.texture = load(String(updo_definition["tie_front_layer"])) as Texture2D
        human_hair_tie_back_view.texture = (
            load(String(updo_definition["tie_back_view"])) as Texture2D
        )
    if human_hair_style_index < HUMAN_UPDO_HAIR_START_INDEX:
        human_hair_tie_front.texture = null
        human_hair_tie_back_view.texture = null
    var uses_original_bob_fit: bool = human_hair_style_index == 0
    var selected_scale: Vector2 = (
        HUMAN_ORIGINAL_BOB_SCALE if uses_original_bob_fit else HUMAN_IMPORTED_HAIR_SCALE
    )
    human_hair_back.scale = selected_scale
    human_hair_front.scale = selected_scale
    human_hair_back_view.scale = selected_scale
    human_hair_tie_front.scale = selected_scale
    human_hair_tie_back_view.scale = selected_scale
    ear_left.position = (
        HUMAN_STYLE_01_EAR_LEFT_POSITION
        if uses_original_bob_fit
        else HUMAN_IMPORTED_EAR_LEFT_POSITION
    )
    ear_right.position = (
        HUMAN_STYLE_01_EAR_RIGHT_POSITION
        if uses_original_bob_fit
        else HUMAN_IMPORTED_EAR_RIGHT_POSITION
    )
    ToddlerUpdos.apply(self, "Human")
    _update_hair_visibility()


func _human_modulate_hair_definition(pack_index: int) -> Dictionary:
    var remaining: int = int(posmod(pack_index, HUMAN_MODULATE_HAIR_STYLE_COUNT))
    for category_index in range(HUMAN_MODULATE_HAIR_CATEGORIES.size()):
        var category_count: int = HUMAN_MODULATE_HAIR_CATEGORY_COUNTS[category_index]
        if remaining < category_count:
            var category: String = HUMAN_MODULATE_HAIR_CATEGORIES[category_index]
            var style_number: int = remaining + 1
            var stem: String = (
                "human_%s_style_%02d"
                % [
                    category,
                    style_number,
                ]
            )
            var category_root: String = (
                "%s/%s"
                % [
                    HUMAN_MODULATE_HAIR_ROOT,
                    category,
                ]
            )
            return {
                "category": category,
                "style_number": style_number,
                "front_layer": "%s/front_layer/%s_front.png" % [category_root, stem],
                "rear_layer": "%s/rear_layer/%s_rear.png" % [category_root, stem],
                "back_view": "%s/back_view/%s_back.png" % [category_root, stem],
            }
        remaining -= category_count
    return {}


func _human_medium_hair_definition(pack_index: int) -> Dictionary:
    var remaining: int = int(posmod(pack_index, HUMAN_MEDIUM_HAIR_STYLE_COUNT))
    for category_index in range(HUMAN_MEDIUM_HAIR_CATEGORIES.size()):
        var category_count: int = HUMAN_MEDIUM_HAIR_CATEGORY_COUNTS[category_index]
        if remaining < category_count:
            var category: String = HUMAN_MEDIUM_HAIR_CATEGORIES[category_index]
            var style_number: int = remaining + 1
            var stem: String = (
                "human_medium_%s_style_%02d"
                % [
                    category,
                    style_number,
                ]
            )
            var category_root: String = (
                "%s/%s"
                % [
                    HUMAN_MEDIUM_HAIR_ROOT,
                    category,
                ]
            )
            return {
                "category": category,
                "category_count": category_count,
                "style_number": style_number,
                "front_layer": "%s/front_layer/%s_front.png" % [category_root, stem],
                "rear_layer": "%s/rear_layer/%s_rear.png" % [category_root, stem],
                "back_view": "%s/back_view/%s_back.png" % [category_root, stem],
            }
        remaining -= category_count
    return {}


func _human_updo_hair_definition(pack_index: int) -> Dictionary:
    var remaining: int = int(posmod(pack_index, HUMAN_UPDO_HAIR_STYLE_COUNT))
    for category_index in range(HUMAN_UPDO_HAIR_CATEGORIES.size()):
        var category_count: int = HUMAN_UPDO_HAIR_CATEGORY_COUNTS[category_index]
        if remaining < category_count:
            var category: String = HUMAN_UPDO_HAIR_CATEGORIES[category_index]
            var style_number: int = remaining + 1
            var stem: String = (
                "human_updo_%s_style_%02d"
                % [
                    category,
                    style_number,
                ]
            )
            var category_root: String = (
                "%s/%s"
                % [
                    HUMAN_UPDO_HAIR_ROOT,
                    category,
                ]
            )
            return {
                "category": category,
                "category_count": category_count,
                "style_number": style_number,
                "front_layer": "%s/front_layer/%s_front.png" % [category_root, stem],
                "rear_layer": "%s/rear_layer/%s_rear.png" % [category_root, stem],
                "back_view": "%s/back_view/%s_back.png" % [category_root, stem],
                "tie_front_layer": "%s/tie_front_layer/%s_tie_front.png" % [category_root, stem],
                "tie_back_view": "%s/tie_back_view/%s_tie_back.png" % [category_root, stem],
            }
        remaining -= category_count
    return {}


func _human_boy_hair_definition(pack_index: int) -> Dictionary:
    var remaining: int = int(posmod(pack_index, HUMAN_BOY_HAIR_STYLE_COUNT))
    for category_index in range(HUMAN_BOY_HAIR_CATEGORIES.size()):
        var category_count: int = HUMAN_BOY_HAIR_CATEGORY_COUNTS[category_index]
        if remaining < category_count:
            var category: String = HUMAN_BOY_HAIR_CATEGORIES[category_index]
            var style_number: int = remaining + 1
            var stem: String = (
                "human_boy_%s_style_%02d"
                % [
                    category,
                    style_number,
                ]
            )
            var category_root: String = (
                "%s/%s"
                % [
                    HUMAN_BOY_HAIR_ROOT,
                    category,
                ]
            )
            return {
                "category": category,
                "category_count": category_count,
                "style_number": style_number,
                "front_layer": "%s/front_layer/%s_front.png" % [category_root, stem],
                "rear_layer": "%s/rear_layer/%s_rear.png" % [category_root, stem],
                "back_view": "%s/back_view/%s_back.png" % [category_root, stem],
            }
        remaining -= category_count
    return {}


func _elf_boy_hair_definition(pack_index: int) -> Dictionary:
    var remaining: int = int(posmod(pack_index, ELF_BOY_HAIR_STYLE_COUNT))
    for category_index in range(ELF_BOY_HAIR_CATEGORIES.size()):
        var category_count: int = ELF_BOY_HAIR_CATEGORY_COUNTS[category_index]
        if remaining < category_count:
            var category: String = ELF_BOY_HAIR_CATEGORIES[category_index]
            var style_number: int = remaining + 1
            var stem: String = (
                "elf_boy_%s_style_%02d"
                % [
                    category,
                    style_number,
                ]
            )
            var category_root: String = (
                "%s/%s"
                % [
                    ELF_BOY_HAIR_ROOT,
                    category,
                ]
            )
            return {
                "category": category,
                "category_count": category_count,
                "style_number": style_number,
                "front_layer": "%s/front_layer/%s_front.png" % [category_root, stem],
                "rear_layer": "%s/rear_layer/%s_rear.png" % [category_root, stem],
                "back_view": "%s/back_view/%s_back.png" % [category_root, stem],
            }
        remaining -= category_count
    return {}


func _elf_medium_hair_definition(pack_index: int) -> Dictionary:
    var remaining: int = int(posmod(pack_index, ELF_MEDIUM_HAIR_STYLE_COUNT))
    for category_index in range(ELF_MEDIUM_HAIR_CATEGORIES.size()):
        var category_count: int = ELF_MEDIUM_HAIR_CATEGORY_COUNTS[category_index]
        if remaining < category_count:
            var category: String = ELF_MEDIUM_HAIR_CATEGORIES[category_index]
            var style_number: int = remaining + 1
            var stem: String = (
                "elf_medium_%s_style_%02d"
                % [
                    category,
                    style_number,
                ]
            )
            var category_root: String = (
                "%s/%s"
                % [
                    ELF_MEDIUM_HAIR_ROOT,
                    category,
                ]
            )
            return {
                "category": category,
                "category_count": category_count,
                "style_number": style_number,
                "front_layer": "%s/front_layer/%s_front.png" % [category_root, stem],
                "rear_layer": "%s/rear_layer/%s_rear.png" % [category_root, stem],
                "back_view": "%s/back_view/%s_back.png" % [category_root, stem],
            }
        remaining -= category_count
    return {}


func _elf_updo_hair_definition(pack_index: int) -> Dictionary:
    var remaining: int = int(posmod(pack_index, ELF_UPDO_HAIR_STYLE_COUNT))
    for category_index in range(ELF_UPDO_HAIR_CATEGORIES.size()):
        var category_count: int = ELF_UPDO_HAIR_CATEGORY_COUNTS[category_index]
        if remaining < category_count:
            var category: String = ELF_UPDO_HAIR_CATEGORIES[category_index]
            var style_number: int = remaining + 1
            # The fitted elf pack intentionally preserves the approved updo
            # filenames so future tie-only corrections can be copied exactly.
            var stem: String = (
                "human_updo_%s_style_%02d"
                % [
                    category,
                    style_number,
                ]
            )
            var category_root: String = (
                "%s/%s"
                % [
                    ELF_UPDO_HAIR_ROOT,
                    category,
                ]
            )
            return {
                "category": category,
                "category_count": category_count,
                "style_number": style_number,
                "front_layer": "%s/front_layer/%s_front.png" % [category_root, stem],
                "rear_layer": "%s/rear_layer/%s_rear.png" % [category_root, stem],
                "back_view": "%s/back_view/%s_back.png" % [category_root, stem],
                "tie_front_layer": "%s/tie_front_layer/%s_tie_front.png" % [category_root, stem],
                "tie_back_view": "%s/tie_back_view/%s_tie_back.png" % [category_root, stem],
            }
        remaining -= category_count
    return {}


func get_human_hair_style_label() -> String:
    if hair_gender == "Boy":
        var boy_definition: Dictionary = _human_boy_hair_definition(human_hair_style_index)
        return (
            "BOY %s %02d/%02d"
            % [
                String(boy_definition["category"]).to_upper(),
                int(boy_definition["style_number"]),
                int(boy_definition["category_count"]),
            ]
        )
    if human_hair_style_index < HUMAN_CLASSIC_HAIR_STYLE_COUNT:
        return "CLASSIC %02d" % [human_hair_style_index + 1]
    if human_hair_style_index < HUMAN_MEDIUM_HAIR_START_INDEX:
        var definition: Dictionary = _human_modulate_hair_definition(
            human_hair_style_index - HUMAN_CLASSIC_HAIR_STYLE_COUNT
        )
        return (
            "%s %02d"
            % [
                String(definition["category"]).to_upper(),
                int(definition["style_number"]),
            ]
        )
    if human_hair_style_index < HUMAN_UPDO_HAIR_START_INDEX:
        var medium_definition: Dictionary = _human_medium_hair_definition(
            human_hair_style_index - HUMAN_MEDIUM_HAIR_START_INDEX
        )
        return (
            "MEDIUM %s %02d/%02d"
            % [
                String(medium_definition["category"]).to_upper(),
                int(medium_definition["style_number"]),
                int(medium_definition["category_count"]),
            ]
        )
    var updo_definition: Dictionary = _human_updo_hair_definition(
        human_hair_style_index - HUMAN_UPDO_HAIR_START_INDEX
    )
    return (
        "UPDO %s %02d/%02d"
        % [
            String(updo_definition["category"]).to_upper(),
            int(updo_definition["style_number"]),
            int(updo_definition["category_count"]),
        ]
    )


func next_human_hair_category() -> int:
    if species != "Human":
        return human_hair_style_index
    if hair_gender == "Boy":
        for category_index in range(HUMAN_BOY_HAIR_CATEGORY_STARTS.size()):
            var category_start: int = HUMAN_BOY_HAIR_CATEGORY_STARTS[category_index]
            var category_count: int = HUMAN_BOY_HAIR_CATEGORY_COUNTS[category_index]
            if human_hair_style_index < category_start + category_count:
                var next_category: int = (
                    (category_index + 1) % HUMAN_BOY_HAIR_CATEGORY_STARTS.size()
                )
                set_human_hair_style(HUMAN_BOY_HAIR_CATEGORY_STARTS[next_category])
                return human_hair_style_index
        return human_hair_style_index
    for category_index in range(HUMAN_HAIR_CATEGORY_STARTS.size()):
        var category_start: int = HUMAN_HAIR_CATEGORY_STARTS[category_index]
        var category_count: int = HUMAN_HAIR_CATEGORY_COUNTS[category_index]
        if human_hair_style_index < category_start + category_count:
            var next_category: int = (category_index + 1) % HUMAN_HAIR_CATEGORY_STARTS.size()
            set_human_hair_style(HUMAN_HAIR_CATEGORY_STARTS[next_category])
            return human_hair_style_index
    return human_hair_style_index


func set_hair_gender(new_gender: String) -> void:
    hair_gender = "Boy" if new_gender.to_lower() == "boy" else "Girl"
    _remove_disallowed_modular_equipment()
    set_human_hair_style(human_hair_style_index)
    set_elf_hair_style(elf_hair_style_index)
    if not bool(pocket_inventory.call("can_wear_outfit", tshirt_style, hair_gender)):
        set_tshirt_style("01_red")
    else:
        pocket_inventory.call("equip_outfit", tshirt_style, hair_gender)
    _refresh_equipment_capacity()
    _update_diaper_visibility()


func get_human_hair_style_count() -> int:
    return HUMAN_BOY_HAIR_STYLE_COUNT if hair_gender == "Boy" else HUMAN_HAIR_STYLE_COUNT


func set_human_hair_back_view_enabled(enabled: bool) -> void:
    _human_hair_back_view_enabled = enabled
    _update_hair_visibility()


func set_elf_hair_back_view_enabled(enabled: bool) -> void:
    _elf_hair_back_view_enabled = enabled
    _update_hair_visibility()


func next_human_hair_style() -> int:
    if species != "Human":
        return human_hair_style_index
    set_human_hair_style(human_hair_style_index + 1)
    return human_hair_style_index


func previous_human_hair_style() -> int:
    if species != "Human":
        return human_hair_style_index
    set_human_hair_style(human_hair_style_index - 1)
    return human_hair_style_index


func set_elf_hair_style(new_index: int) -> void:
    ToddlerUpdos.reset_palette(self, "Elf")
    if hair_gender == "Boy":
        elf_hair_style_index = int(posmod(new_index, ELF_BOY_HAIR_STYLE_COUNT))
        var boy_definition: Dictionary = _elf_boy_hair_definition(elf_hair_style_index)
        elf_hair_rear.texture = load(String(boy_definition["rear_layer"])) as Texture2D
        elf_hair_front.texture = load(String(boy_definition["front_layer"])) as Texture2D
        elf_hair_back_view.texture = load(String(boy_definition["back_view"])) as Texture2D
        elf_hair_tie_front.texture = null
        elf_hair_tie_back_view.texture = null
        ToddlerUpdos.apply(self, "Elf")
        _update_hair_visibility()
        return
    elf_hair_style_index = int(posmod(new_index, ELF_HAIR_STYLE_COUNT))
    if elf_hair_style_index < ELF_CLASSIC_HAIR_STYLE_COUNT:
        elf_hair_rear.texture = ELF_HAIR_REAR_TEXTURES[elf_hair_style_index]
        elf_hair_front.texture = ELF_HAIR_FRONT_TEXTURES[elf_hair_style_index]
        elf_hair_back_view.texture = ELF_HAIR_REAR_TEXTURES[elf_hair_style_index]
        elf_hair_tie_front.texture = null
        elf_hair_tie_back_view.texture = null
    elif elf_hair_style_index < ELF_UPDO_HAIR_START_INDEX:
        var medium_index: int = elf_hair_style_index - ELF_MEDIUM_HAIR_START_INDEX
        var medium_definition: Dictionary = _elf_medium_hair_definition(medium_index)
        elf_hair_rear.texture = load(String(medium_definition["rear_layer"])) as Texture2D
        elf_hair_front.texture = load(String(medium_definition["front_layer"])) as Texture2D
        elf_hair_back_view.texture = load(String(medium_definition["back_view"])) as Texture2D
        elf_hair_tie_front.texture = null
        elf_hair_tie_back_view.texture = null
    else:
        var updo_index: int = elf_hair_style_index - ELF_UPDO_HAIR_START_INDEX
        var updo_definition: Dictionary = _elf_updo_hair_definition(updo_index)
        elf_hair_rear.texture = load(String(updo_definition["rear_layer"])) as Texture2D
        elf_hair_front.texture = load(String(updo_definition["front_layer"])) as Texture2D
        elf_hair_back_view.texture = load(String(updo_definition["back_view"])) as Texture2D
        elf_hair_tie_front.texture = load(String(updo_definition["tie_front_layer"])) as Texture2D
        elf_hair_tie_back_view.texture = load(String(updo_definition["tie_back_view"])) as Texture2D
    ToddlerUpdos.apply(self, "Elf")
    _update_hair_visibility()


func get_elf_hair_style_label() -> String:
    if hair_gender == "Boy":
        var boy_definition: Dictionary = _elf_boy_hair_definition(elf_hair_style_index)
        return (
            "BOY %s %02d/%02d"
            % [
                String(boy_definition["category"]).to_upper(),
                int(boy_definition["style_number"]),
                int(boy_definition["category_count"]),
            ]
        )
    if elf_hair_style_index < ELF_CLASSIC_HAIR_STYLE_COUNT:
        return "CLASSIC %02d" % [elf_hair_style_index + 1]
    if elf_hair_style_index < ELF_UPDO_HAIR_START_INDEX:
        var medium_definition: Dictionary = _elf_medium_hair_definition(
            elf_hair_style_index - ELF_MEDIUM_HAIR_START_INDEX
        )
        return (
            "MEDIUM %s %02d/%02d"
            % [
                String(medium_definition["category"]).to_upper(),
                int(medium_definition["style_number"]),
                int(medium_definition["category_count"]),
            ]
        )
    var definition: Dictionary = _elf_updo_hair_definition(
        elf_hair_style_index - ELF_UPDO_HAIR_START_INDEX
    )
    return (
        "UPDO %s %02d/%02d"
        % [
            String(definition["category"]).to_upper(),
            int(definition["style_number"]),
            int(definition["category_count"]),
        ]
    )


func next_elf_hair_category() -> int:
    if species != "Elf":
        return elf_hair_style_index
    if hair_gender == "Boy":
        for category_index in range(ELF_BOY_HAIR_CATEGORY_STARTS.size()):
            var category_start: int = ELF_BOY_HAIR_CATEGORY_STARTS[category_index]
            var category_count: int = ELF_BOY_HAIR_CATEGORY_COUNTS[category_index]
            if elf_hair_style_index < category_start + category_count:
                var next_category: int = (category_index + 1) % ELF_BOY_HAIR_CATEGORY_STARTS.size()
                set_elf_hair_style(ELF_BOY_HAIR_CATEGORY_STARTS[next_category])
                return elf_hair_style_index
        return elf_hair_style_index
    for category_index in range(ELF_HAIR_CATEGORY_STARTS.size()):
        var category_start: int = ELF_HAIR_CATEGORY_STARTS[category_index]
        var category_count: int = ELF_HAIR_CATEGORY_COUNTS[category_index]
        if elf_hair_style_index < category_start + category_count:
            var next_category: int = (category_index + 1) % ELF_HAIR_CATEGORY_STARTS.size()
            set_elf_hair_style(ELF_HAIR_CATEGORY_STARTS[next_category])
            return elf_hair_style_index
    return elf_hair_style_index


func get_elf_hair_style_count() -> int:
    return ELF_BOY_HAIR_STYLE_COUNT if hair_gender == "Boy" else ELF_HAIR_STYLE_COUNT


func next_elf_hair_style() -> int:
    if species != "Elf":
        return elf_hair_style_index
    set_elf_hair_style(elf_hair_style_index + 1)
    return elf_hair_style_index


func previous_elf_hair_style() -> int:
    if species != "Elf":
        return elf_hair_style_index
    set_elf_hair_style(elf_hair_style_index - 1)
    return elf_hair_style_index


func set_ear_type(value: String) -> bool:
    if value not in EarAppearance.TYPES:
        return false
    _ear_type = value
    independent_ears = true
    if is_node_ready():
        _update_hair_visibility()
    return true


func set_species(new_species: String) -> void:
    # Legacy creator and saved characters retain their approved head/hair switch.
    independent_ears = false
    ear_appearance.hide()
    species = "Elf" if new_species.to_lower() == "elf" else "Human"
    var is_elf: bool = species == "Elf"
    human_head.visible = not is_elf
    ear_left.visible = not is_elf
    ear_right.visible = not is_elf
    elf_head.visible = is_elf
    _update_hair_visibility()


func _update_hair_visibility() -> void:
    var is_elf: bool = species == "Elf"
    var show_back_view: bool = (
        (not is_elf and _human_hair_back_view_enabled) or (is_elf and _elf_hair_back_view_enabled)
    )
    var hide_head_stack_for_rear_hood: bool = show_back_view and _hood_is_up
    var show_hood_bangs: bool = _hood_is_up and not show_back_view
    var hood_face_mask: float = 1.0 if _hood_is_up else 0.0
    human_head.set_instance_shader_parameter(&"hood_face_mask", hood_face_mask)
    elf_head.set_instance_shader_parameter(&"hood_face_mask", hood_face_mask)
    human_hair_front.set_instance_shader_parameter(
        &"hood_bangs_only", 1.0 if show_hood_bangs else 0.0
    )
    elf_hair_front.set_instance_shader_parameter(
        &"hood_bangs_only", 1.0 if show_hood_bangs else 0.0
    )
    human_head.visible = not is_elf and not hide_head_stack_for_rear_hood
    elf_head.visible = is_elf and not hide_head_stack_for_rear_hood
    ear_left.visible = (not is_elf and not _hood_is_up and not hide_head_stack_for_rear_hood)
    ear_right.visible = (not is_elf and not _hood_is_up and not hide_head_stack_for_rear_hood)
    eye_skin.visible = not hide_head_stack_for_rear_hood
    eyes.visible = not hide_head_stack_for_rear_hood
    mouth_skin.visible = not hide_head_stack_for_rear_hood
    mouth.visible = not hide_head_stack_for_rear_hood
    var show_human_back_view: bool = not is_elf and _human_hair_back_view_enabled
    var show_elf_back_view: bool = is_elf and _elf_hair_back_view_enabled
    human_hair_back.visible = (not is_elf and not show_human_back_view and not _hood_is_up)
    human_hair_front.visible = (
        not is_elf and not show_human_back_view and (not _hood_is_up or show_hood_bangs)
    )
    human_hair_back_view.visible = show_human_back_view and not _hood_is_up
    human_hair_tie_front.visible = (
        not is_elf
        and not show_human_back_view
        and not _hood_is_up
        and human_hair_tie_front.texture != null
    )
    human_hair_tie_back_view.visible = (
        show_human_back_view and not _hood_is_up and human_hair_tie_back_view.texture != null
    )
    elf_hair_rear.visible = (is_elf and not show_elf_back_view and not _hood_is_up)
    elf_hair_front.visible = (
        is_elf and not show_elf_back_view and (not _hood_is_up or show_hood_bangs)
    )
    elf_hair_back_view.visible = show_elf_back_view and not _hood_is_up
    elf_hair_tie_front.visible = (
        is_elf and not show_elf_back_view and not _hood_is_up and elf_hair_tie_front.texture != null
    )
    elf_hair_tie_back_view.visible = (
        show_elf_back_view and not _hood_is_up and elf_hair_tie_back_view.texture != null
    )
    if independent_ears:
        ear_appearance.apply(self, _ear_type)
    _refresh_face_markings()
    _update_diaper_visibility()
    var jewelry := get_node_or_null("Jewelry")
    if jewelry != null:
        jewelry.request_refresh()


func _update_diaper_visibility() -> void:
    var show_back_view: bool = (
        (species == "Human" and _human_hair_back_view_enabled)
        or (species == "Elf" and _elf_hair_back_view_enabled)
    )
    clothing_equipment.set_body_visible(toddler_body_animation.visible)
    clothing_equipment.set_back_view(show_back_view)
    # Hooded coats sit one native pixel lower so their shoulders do not climb
    # into the chin. Every garment slot remains below the complete moving head.
    clothing_equipment.set_active_outfit_offset(
        Vector2(0.0, 1.0) if _current_outfit_is_hooded else Vector2.ZERO
    )
    hood_layer.visible = toddler_body_animation.visible and _current_outfit_is_hooded
    hood_front.visible = hood_layer.visible and not show_back_view
    hood_back.visible = hood_layer.visible and show_back_view
    # Front hoods sit behind the face; rear hoods sit over the coat and rear
    # head. These are different depth states, not the same ring reversed.
    hood_layer.z_index = 3 if show_back_view else -3


func set_tshirt_style(new_style: String) -> void:
    var normalized: String = new_style.strip_edges().to_lower()
    var outfit_data: Dictionary = pocket_inventory.call("get_outfit_data", normalized)
    if (
        outfit_data.is_empty()
        or not bool(pocket_inventory.call("can_wear_outfit", normalized, hair_gender))
    ):
        normalized = "01_red"
        outfit_data = pocket_inventory.call("get_outfit_data", normalized)
    if not clothing_equipment.can_equip_capacity(outfit_data, true):
        return
    if _hood_transition_active:
        # Outfit changes cancel a half-finished hood motion safely and resume
        # the exact body pose that was paused for the transition.
        _hood_transition_id += 1
        _hood_transition_active = false
        var interrupted_animation: StringName = toddler_body_animation.animation
        var interrupted_frame: int = toddler_body_animation.frame
        toddler_body_animation.play(interrupted_animation)
        toddler_body_animation.frame = interrupted_frame
    tshirt_style = normalized
    pocket_inventory.call("equip_outfit", tshirt_style, hair_gender)
    var category: String = String(outfit_data.get("category", "tshirt"))
    var clothing_folder: String = "tshirts"
    if category == "dress":
        clothing_folder = "dresses"
    elif category == "seasonal":
        clothing_folder = "seasonal"
    var style_root: String = "res://assets/clothing/%s/%s" % [clothing_folder, normalized]
    var front_frames: SpriteFrames = load("%s/front_frames.tres" % style_root) as SpriteFrames
    var back_frames: SpriteFrames = load("%s/back_frames.tres" % style_root) as SpriteFrames
    outfit_data["id"] = normalized
    if bool(outfit_data.get("hooded", false)):
        outfit_data["hood_front_frames"] = ("%s/hood/front_hood_frames.tres" % style_root)
        outfit_data["hood_back_frames"] = ("%s/hood/back_hood_frames.tres" % style_root)
    if category == "tshirt":
        # The base shirt keeps its approved silhouette.  Small hem overlays are
        # selected by the equipped bottom so pants/jeans get two pixels of waist
        # overlap while shorts/skirts get only one.
        outfit_data["hem_frame_sets"] = {
            "waist_1px":
            {
                "front": "%s/hem_1/front_frames.tres" % style_root,
                "back": "%s/hem_1/back_frames.tres" % style_root,
            },
            "waist_2px":
            {
                "front": "%s/hem_2/front_frames.tres" % style_root,
                "back": "%s/hem_2/back_frames.tres" % style_root,
            },
        }
    if not clothing_equipment.equip_legacy_outfit(outfit_data, front_frames, back_frames):
        push_error("Unable to equip outfit sheet '%s'." % normalized)
    _refresh_equipment_capacity()
    _refresh_hood_from_equipment()
    _sync_diaper_animation()


func is_hooded_outfit() -> bool:
    return _current_outfit_is_hooded


func is_hood_transition_active() -> bool:
    return _hood_transition_active


func is_hood_up() -> bool:
    return _hood_is_up


func get_hood_state_label() -> String:
    if not _current_outfit_is_hooded:
        return "NO HOOD"
    if _hood_transition_active:
        return "HOOD MOVING"
    return "HOOD UP" if _hood_is_up else "HOOD DOWN"


func toggle_hood() -> void:
    if not _current_outfit_is_hooded or _hood_transition_active:
        return
    await set_hood_state(not _hood_is_up)


func set_hood_state(hood_up: bool) -> void:
    if not _current_outfit_is_hooded or _hood_transition_active:
        return
    if hood_up == _hood_is_up:
        return
    _hood_transition_id += 1
    var transition_id: int = _hood_transition_id
    _hood_transition_active = true
    var saved_animation: StringName = toddler_body_animation.animation
    var saved_frame: int = toddler_body_animation.frame
    var body_was_playing: bool = toddler_body_animation.is_playing()
    toddler_body_animation.pause()
    _sync_diaper_animation()

    var animation_name: StringName = &"hood_up" if hood_up else &"hood_down"
    hood_front.play(animation_name)
    hood_back.play(animation_name)
    # The first two frames lift the attached back panel. At frame three the
    # fabric passes the crown, so the hairstyle and rear head silhouette switch
    # together; this also reverses cleanly when the hood comes down.
    await get_tree().create_timer(0.25).timeout
    if transition_id != _hood_transition_id or not is_inside_tree():
        return
    _apply_hood_hair_visibility(hood_up)
    await get_tree().create_timer(0.25).timeout
    if transition_id != _hood_transition_id or not is_inside_tree():
        return
    _apply_hood_hair_visibility(hood_up)
    _set_hood_endpoint(_hood_is_up)
    _hood_transition_active = false
    if body_was_playing:
        toddler_body_animation.play(saved_animation)
        toddler_body_animation.frame = saved_frame
    else:
        toddler_body_animation.animation = saved_animation
        toddler_body_animation.frame = saved_frame
    _sync_diaper_animation()
    hood_state_changed.emit(_hood_is_up)


func _apply_hood_hair_visibility(hood_up: bool) -> void:
    _hood_is_up = hood_up
    # hood_up hides the crown, bulky rear, side, back-view, and tie layers. Only
    # selected front hair stays inside both hood borders and above both eyes
    # opening. The complete hairstyle returns when the hood comes down.
    _update_hair_visibility()


func _set_hood_endpoint(hood_up: bool) -> void:
    var endpoint_animation: StringName = &"hood_up" if hood_up else &"hood_down"
    for hood_sprite: AnimatedSprite2D in [hood_front, hood_back]:
        hood_sprite.stop()
        hood_sprite.animation = endpoint_animation
        hood_sprite.frame = 3


func next_tshirt_style() -> String:
    var available_styles: Array = pocket_inventory.call("get_available_outfit_ids", hair_gender)
    if available_styles.is_empty():
        return tshirt_style
    var current_index: int = available_styles.find(tshirt_style)
    if current_index < 0:
        current_index = 0
    set_tshirt_style(available_styles[(current_index + 1) % available_styles.size()])
    return tshirt_style


func previous_tshirt_style() -> String:
    var available_styles: Array = pocket_inventory.call("get_available_outfit_ids", hair_gender)
    if available_styles.is_empty():
        return tshirt_style
    var current_index: int = available_styles.find(tshirt_style)
    if current_index < 0:
        current_index = 0
    set_tshirt_style(available_styles[int(posmod(current_index - 1, available_styles.size()))])
    return tshirt_style


func get_current_outfit_metadata() -> Dictionary:
    var available_styles: Array = pocket_inventory.call("get_available_outfit_ids", hair_gender)
    var metadata: Dictionary = pocket_inventory.call("get_outfit_data", tshirt_style)
    metadata["id"] = tshirt_style
    metadata["index"] = max(0, available_styles.find(tshirt_style))
    metadata["available_count"] = available_styles.size()
    metadata["gender"] = hair_gender
    metadata["species"] = species
    metadata["pocket_summary"] = String(pocket_inventory.call("get_pocket_summary"))
    metadata["hood_state"] = get_hood_state_label()
    metadata["equipped_slots"] = clothing_equipment.get_equipped_items()
    metadata["equipment_capacity"] = (clothing_equipment.get_inventory_capacity())
    metadata["diaper_visible"] = clothing_equipment.is_diaper_visible()
    metadata["bottoms_visible"] = clothing_equipment.are_bottoms_visible()
    metadata["socks_visible"] = clothing_equipment.are_socks_visible()
    return metadata


func equip_modular_clothing_item(item_id: String) -> bool:
    var item: Dictionary = modular_clothing_catalog.call("get_item_data", item_id)
    if item.is_empty():
        push_error("Unknown modular clothing item '%s'." % item_id)
        return false
    if not can_equip_modular_clothing_item(item_id):
        push_warning(
            (
                "%s is not available for %s characters."
                % [String(item.get("label", item_id)), hair_gender]
            )
        )
        return false
    var equipped: bool = equip_clothing_item(item)
    if equipped:
        _refresh_hood_from_equipment()
    return equipped


func unequip_modular_clothing_slot(slot: String) -> bool:
    var removed: bool = unequip_clothing_slot(slot)
    if removed:
        _refresh_hood_from_equipment()
    return removed


func get_available_modular_item_ids(slot: String, category: String = "") -> Array[String]:
    return modular_clothing_catalog.call(
        "get_available_item_ids", slot, hair_gender, category, uses_toddler_movement
    )


func can_equip_modular_clothing_item(item_id: String) -> bool:
    return bool(modular_clothing_catalog.call(
        "can_equip", item_id, hair_gender, uses_toddler_movement
    ))


func next_modular_clothing_item(slot: String, category: String = "") -> Dictionary:
    var available_ids: Array[String] = get_available_modular_item_ids(slot, category)
    if available_ids.is_empty():
        return {}
    var current_id: String = ""
    for equipped_item: Dictionary in clothing_equipment.get_equipped_items():
        if String(equipped_item.get("slot", "")) == slot:
            current_id = String(equipped_item.get("id", ""))
            break
    var current_index: int = available_ids.find(current_id)
    var next_index: int = 0 if current_index < 0 else (current_index + 1) % available_ids.size()
    var next_id: String = available_ids[next_index]
    if not equip_modular_clothing_item(next_id):
        return {}
    var result: Dictionary = modular_clothing_catalog.call("get_item_data", next_id)
    result["index"] = next_index
    result["available_count"] = available_ids.size()
    return result


func get_modular_equipment_summary() -> Dictionary:
    var result: Dictionary = {
        "shirt": "NO MODULAR TOP",
        "bottoms": "NO PANTS",
        "socks": "NO SOCKS",
        "footwear": "NO SHOES",
        "one_piece": "NO PAJAMAS",
        "outerwear": "NO COAT",
        "bottoms_visible": clothing_equipment.are_bottoms_visible(),
        "socks_visible": clothing_equipment.are_socks_visible(),
    }
    for item: Dictionary in clothing_equipment.get_equipped_items():
        var slot: String = String(item.get("slot", ""))
        if result.has(slot):
            result[slot] = String(item.get("label", item.get("id", slot)))
    return result


func _remove_disallowed_modular_equipment() -> void:
    var slots_to_remove: Array[String] = []
    for item: Dictionary in clothing_equipment.get_equipped_items():
        var item_id: String = String(item.get("id", ""))
        if not bool(modular_clothing_catalog.call("has_item", item_id)):
            continue
        if can_equip_modular_clothing_item(item_id):
            continue
        slots_to_remove.append(String(item.get("slot", "")))
    for slot: String in slots_to_remove:
        clothing_equipment.unequip_slot(slot)
    if not slots_to_remove.is_empty():
        _refresh_hood_from_equipment()


func _resolve_hood_frames(value: Variant) -> SpriteFrames:
    if value is SpriteFrames:
        return value as SpriteFrames
    if value is String and not String(value).is_empty():
        return load(String(value)) as SpriteFrames
    return null


func _clear_hood_assets() -> void:
    _hood_transition_id += 1
    _hood_transition_active = false
    _hood_is_up = false
    _current_outfit_is_hooded = false
    _active_hood_slot = ""
    _active_hood_item_id = ""
    hood_front.stop()
    hood_back.stop()
    hood_front.sprite_frames = null
    hood_back.sprite_frames = null
    _update_hair_visibility()
    _update_diaper_visibility()
    hood_state_changed.emit(false)


func _refresh_hood_from_equipment() -> void:
    if clothing_equipment.wears_complete_outfit():
        _clear_hood_assets()
        return
    # Select the highest visible hood-bearing garment. Outerwear takes priority
    # over one-piece pajamas, which take priority over a hooded shirt. Pants,
    # socks and shoes can never replace or clear the active hood.
    var hood_item: Dictionary = {}
    for slot: String in ["outerwear", "one_piece", "shirt"]:
        for item: Dictionary in clothing_equipment.get_equipped_items():
            if String(item.get("slot", "")) != slot:
                continue
            if bool(item.get("hooded", false)):
                hood_item = item
                break
        if not hood_item.is_empty():
            break
    if hood_item.is_empty():
        _clear_hood_assets()
        return
    var selected_item_id: String = String(hood_item.get("id", ""))
    if (
        _current_outfit_is_hooded
        and selected_item_id == _active_hood_item_id
        and hood_front.sprite_frames != null
        and hood_back.sprite_frames != null
    ):
        # Equipping pants, socks, or shoes must not restart an unchanged hood
        # or force an already raised hood back down.
        _update_diaper_visibility()
        return
    var selected_front: SpriteFrames = _resolve_hood_frames(hood_item.get("hood_front_frames"))
    var selected_back: SpriteFrames = _resolve_hood_frames(hood_item.get("hood_back_frames"))
    if selected_front == null or selected_back == null:
        push_error(
            (
                "Hooded clothing '%s' is missing front/back hood frames."
                % String(hood_item.get("id", "unknown"))
            )
        )
        _clear_hood_assets()
        return
    _hood_transition_id += 1
    _hood_transition_active = false
    _hood_is_up = false
    _current_outfit_is_hooded = true
    _active_hood_slot = String(hood_item.get("slot", ""))
    _active_hood_item_id = selected_item_id
    hood_front.sprite_frames = selected_front
    hood_back.sprite_frames = selected_back
    _set_hood_endpoint(false)
    _update_hair_visibility()
    _update_diaper_visibility()
    hood_state_changed.emit(false)


func equip_clothing_item(item: Dictionary) -> bool:
    var equipped: bool = clothing_equipment.equip_item(item)
    if not equipped:
        return false
    _refresh_equipment_capacity()
    _update_diaper_visibility()
    _sync_diaper_animation()
    return true


func unequip_clothing_slot(slot: String) -> bool:
    var removed: bool = clothing_equipment.unequip_slot(slot)
    if not removed:
        return false
    _refresh_equipment_capacity()
    _update_diaper_visibility()
    return true


func get_equipped_clothing_items() -> Array[Dictionary]:
    return clothing_equipment.get_equipped_items()


func get_clothing_inventory_capacity() -> Dictionary:
    return clothing_equipment.get_inventory_capacity()


func _refresh_equipment_capacity() -> void:
    if clothing_equipment.is_capacity_change_active():
        return
    pocket_inventory.call("set_equipment_capacity", clothing_equipment.get_inventory_capacity())


func try_pick_up_item(item_id: String) -> bool:
    return bool(pocket_inventory.call("try_pick_up_item", item_id))


func remove_item_from_pocket(item_id: String) -> bool:
    return bool(pocket_inventory.call("remove_item_from_pocket", item_id))


func set_eye_color(new_eye_color: String) -> void:
    var normalized: String = new_eye_color.strip_edges().to_lower().replace(" ", "_")
    var selected_frames: SpriteFrames = EYE_FRAMES_BLUE
    match normalized:
        "brown":
            selected_frames = EYE_FRAMES_BROWN
        "dark_brown":
            selected_frames = EYE_FRAMES_DARK_BROWN
        "green":
            selected_frames = EYE_FRAMES_GREEN
        "hazel":
            selected_frames = EYE_FRAMES_HAZEL
        _:
            normalized = "blue"

    eye_color = normalized.replace("_", " ").capitalize()
    blink_timer.stop()
    eyes.sprite_frames = selected_frames
    if _eyes_forced_closed:
        _freeze_closed_eyes()
        return
    eye_skin.play(&"idle")
    eyes.play(&"idle")
    if is_inside_tree():
        _schedule_next_blink()


func blink_now() -> void:
    if _eyes_forced_closed:
        return
    blink_timer.stop()
    eye_skin.play(&"blink")
    eyes.play(&"blink")


func _on_blink_timer_timeout() -> void:
    blink_now()


func _on_eye_animation_finished() -> void:
    if _eyes_forced_closed:
        _freeze_closed_eyes()
        return
    if eyes.animation == &"blink":
        eye_skin.play(&"idle")
        eyes.play(&"idle")
        _schedule_next_blink()


func _set_eyes_closed(closed: bool) -> void:
    _eyes_forced_closed = closed
    if closed:
        _freeze_closed_eyes()
        return
    eye_skin.play(&"idle")
    eyes.play(&"idle")
    if is_inside_tree():
        _schedule_next_blink()


func _freeze_closed_eyes() -> void:
    blink_timer.stop()
    for sprite in [eyes, eye_skin]:
        if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(&"blink"):
            continue
        sprite.play(&"blink")
        # Blink animations return to the open-eye drawing on their final frame.
        # Freeze the center frame instead, where both eyelids are fully closed.
        # Cast inline so Godot never needs to infer a local Variant's type.
        sprite.frame = maxi(int(sprite.sprite_frames.get_frame_count(&"blink")) >> 1, 0)
        sprite.pause()


func _schedule_next_blink() -> void:
    var low: float = minf(blink_interval_min, blink_interval_max)
    var high: float = maxf(blink_interval_min, blink_interval_max)
    blink_timer.wait_time = randf_range(low, high)
    blink_timer.start()


func set_mouth_index(new_index: int) -> void:
    mouth_index = int(posmod(new_index, MOUTH_COUNT))
    _is_talking = false
    mouth_skin.stop()
    mouth.stop()
    mouth_skin.animation = &"expressions"
    mouth.animation = &"expressions"
    mouth_skin.frame = mouth_index
    mouth.frame = mouth_index


func next_mouth() -> int:
    set_mouth_index(mouth_index + 1)
    return mouth_index


func previous_mouth() -> int:
    set_mouth_index(mouth_index - 1)
    return mouth_index


func set_talking(enabled: bool) -> void:
    if enabled:
        start_talking()
    else:
        stop_talking()


func start_talking() -> void:
    _is_talking = true
    mouth_skin.play(&"babble")
    mouth.play(&"babble")


func stop_talking() -> void:
    _is_talking = false
    mouth_skin.stop()
    mouth.stop()
    mouth_skin.animation = &"expressions"
    mouth.animation = &"expressions"
    mouth_skin.frame = mouth_index
    mouth.frame = mouth_index


func is_talking() -> bool:
    return _is_talking


func _animate_walk(delta: float) -> void:
    if toddler_body_animation.visible:
        if velocity.length_squared() <= 1.0:
            if toddler_body_animation.animation != &"idle":
                toddler_body_animation.play(&"idle")
        else:
            toddler_body_animation.play(&"walk")
        return

    if velocity.length_squared() <= 1.0:
        _walk_phase = 0.0
        _reset_pose(delta)
        return

    _walk_phase += delta * swing_speed
    var wave: float = sin(_walk_phase)
    var opposite_wave: float = -wave
    var arm_angle: float = deg_to_rad(arm_swing_degrees)
    var leg_angle: float = deg_to_rad(leg_swing_degrees)

    left_shoulder.rotation = wave * arm_angle
    right_shoulder.rotation = opposite_wave * arm_angle
    left_elbow.rotation = maxf(0.0, -wave) * arm_angle * 0.3
    right_elbow.rotation = maxf(0.0, wave) * arm_angle * 0.3

    left_hip.rotation = opposite_wave * leg_angle
    right_hip.rotation = wave * leg_angle
    left_knee.rotation = maxf(0.0, wave) * leg_angle * 0.35
    right_knee.rotation = maxf(0.0, opposite_wave) * leg_angle * 0.35

    skeleton.position.y = SKELETON_REST_Y + absf(sin(_walk_phase * 2.0)) * 0.35


func _reset_pose(delta: float) -> void:
    if toddler_body_animation.visible:
        if not is_fallen and not _is_resting and toddler_body_animation.animation != &"idle":
            toddler_body_animation.play(&"idle")
        return

    var weight: float = minf(delta * 14.0, 1.0)
    left_shoulder.rotation = lerp_angle(left_shoulder.rotation, 0.0, weight)
    left_elbow.rotation = lerp_angle(left_elbow.rotation, 0.0, weight)
    right_shoulder.rotation = lerp_angle(right_shoulder.rotation, 0.0, weight)
    right_elbow.rotation = lerp_angle(right_elbow.rotation, 0.0, weight)
    left_hip.rotation = lerp_angle(left_hip.rotation, 0.0, weight)
    left_knee.rotation = lerp_angle(left_knee.rotation, 0.0, weight)
    right_hip.rotation = lerp_angle(right_hip.rotation, 0.0, weight)
    right_knee.rotation = lerp_angle(right_knee.rotation, 0.0, weight)
    skeleton.position.y = lerpf(skeleton.position.y, SKELETON_REST_Y, weight)


func _set_toddler_animation_for_age() -> void:
    var use_toddler_animation: bool = uses_toddler_movement
    toddler_body_animation.visible = use_toddler_animation
    for sprite_path in MODULAR_BODY_SPRITES:
        var body_sprite: Sprite2D = get_node_or_null(sprite_path) as Sprite2D
        if body_sprite != null:
            body_sprite.visible = not use_toddler_animation

    if use_toddler_animation:
        toddler_body_animation.play(&"idle")
        _apply_current_toddler_head_pose()
    else:
        toddler_body_animation.stop()
        head_joint.position = HEAD_JOINT_REST_POSITION
        head_joint.rotation = 0.0
    _update_diaper_visibility()
    _sync_diaper_animation()


func _on_toddler_body_frame_changed() -> void:
    _apply_current_toddler_head_pose()
    _sync_diaper_animation()


func _on_toddler_body_animation_changed() -> void:
    _apply_current_toddler_head_pose()
    _sync_diaper_animation()


func _sync_diaper_animation() -> void:
    if not toddler_body_animation.visible:
        return
    clothing_equipment.sync_animation(
        toddler_body_animation.animation, toddler_body_animation.frame
    )
    # Hood animation is independent while it moves. At either endpoint the
    # full 64x64 hood layer follows the same body pose as the coat below it.
    if not _hood_transition_active and _current_outfit_is_hooded:
        _set_hood_endpoint(_hood_is_up)


func _apply_current_toddler_head_pose() -> void:
    if not toddler_body_animation.visible:
        return

    var pose_index: int = 1
    match String(toddler_body_animation.animation):
        "walk":
            var walk_frame: int = clampi(
                toddler_body_animation.frame, 0, TODDLER_WALK_POSE_INDICES.size() - 1
            )
            pose_index = TODDLER_WALK_POSE_INDICES[walk_frame]
        "fall":
            pose_index = clampi(toddler_body_animation.frame + 3, 3, 7)

    head_joint.position = TODDLER_HEAD_POSE_POSITIONS[pose_index]
    head_joint.rotation_degrees = TODDLER_HEAD_POSE_ROTATIONS[pose_index]
    if uses_toddler_movement:
        head_joint.position.y += ToddlerVisuals.head_offset(
            toddler_body_animation.animation, toddler_body_animation.frame
        )
    # The hood sprites are offset from this joint in the scene, so
    # idle remains aligned to the 64x64 clothing layer while rotation happens
    # around the same joint as the modular head.
    hood_layer.position = skeleton.position + head_joint.position - _toddler_visual_offset
    hood_layer.rotation = head_joint.rotation
