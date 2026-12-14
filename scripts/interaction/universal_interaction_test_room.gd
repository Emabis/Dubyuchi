extends Node2D

const CreditsRoomScript := preload("res://scripts/ui/credits_room.gd")

@export var debug_enabled: bool = true

@onready var detector: PlayerInteractionDetector = $Player/InteractionDetector
@onready var debug_label: Label = $Interface/DebugPanel/Margin/DebugLabel
@onready var interaction_ui: InteractionPrompt = $Interface/InteractionUI
@onready var furniture_controls: TestRoomFurnitureControls = $Interface/FurnitureControls
@onready var debug_panel: Control = $Interface/DebugPanel
@onready var beds: Node2D = $Interactables/Beds
@onready var storage: Node2D = $Interactables/Storage
@onready var building_blocks_toy: BuildingBlocksToy = $Interactables/Toys/BuildingBlocks
@onready var building_blocks_minigame: BuildingBlocksMinigame = $BuildingBlocksMinigame
@onready var modular_bed: BedInteractable = $Interactables/Beds/ApprovedModularToddlerBed

@onready var chalkboard_minigame = $ChalkboardMinigame

var _last_event := "Walk near the approved modular bed."


func _ready() -> void:
	call_deferred("_install_character_needs")
	call_deferred("_install_inventory_ui")
	_apply_runtime_room_layout()
	detector.debug_enabled = debug_enabled
	detector.target_changed.connect(_on_target_changed)
	detector.interactions_changed.connect(_on_interactions_changed)
	detector.interaction_executed.connect(_on_interaction_executed)
	for child in beds.get_children():
		var bed := child as BedInteractable
		if bed == null:
			continue
		bed.debug_enabled = debug_enabled
		bed.bed_state_changed.connect(_on_bed_state_changed)
		bed.bed_variant_changed.connect(_on_bed_variant_changed)
		bed.bed_animation_phase_changed.connect(_on_bed_animation_phase_changed)
	for child in storage.get_children():
		var dresser := child as DresserInteractable
		if dresser == null:
			continue
		dresser.debug_enabled = debug_enabled
		dresser.drawer_state_changed.connect(_on_drawer_state_changed)
	$Interactables/Toys/Chalkboard.draw_requested.connect(
		func(_toy, actor): chalkboard_minigame.open_for(actor)
	)
	chalkboard_minigame.minigame_opened.connect(_on_blocks_minigame_opened)
	chalkboard_minigame.minigame_closed.connect(_on_chalkboard_closed)
	building_blocks_toy.play_requested.connect(_on_blocks_play_requested)
	building_blocks_minigame.minigame_opened.connect(_on_blocks_minigame_opened)
	building_blocks_minigame.minigame_closed.connect(_on_blocks_minigame_closed)
	building_blocks_minigame.block_placed.connect(_on_block_placed)
	building_blocks_minigame.play_progress.connect(_on_block_play_progress)
	furniture_controls.credits_requested.connect(_on_credits_requested)
	_update_debug_panel()


func _apply_runtime_room_layout() -> void:
	var background := get_node_or_null("Background") as ColorRect
	if background != null:
		background.color = Color(0.76, 0.61, 0.43, 1.0)
	var floor := get_node_or_null("Floor") as Polygon2D
	if floor != null:
		floor.polygon = PackedVector2Array(
			[
				Vector2(0, 170),
				Vector2(1280, 170),
				Vector2(1280, 720),
				Vector2(0, 720),
			]
		)
		floor.color = Color(0.76, 0.61, 0.43, 1.0)
	var approved_bed := get_node_or_null("Interactables/Beds/ApprovedModularToddlerBed") as Node2D
	if approved_bed != null:
		approved_bed.position = Vector2(640, 370)


func _unhandled_input(event: InputEvent) -> void:
	if building_blocks_minigame.is_minigame_open() or chalkboard_minigame.is_minigame_open():
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ESCAPE:
			if interaction_ui.is_action_menu_open():
				interaction_ui.cancel_action_menu()
			else:
				get_tree().change_scene_to_file("res://scenes/player_test.tscn")
		KEY_W:
			modular_bed.wake_occupant()
			_last_event = "Requested toddler get-out animation"
		KEY_M:
			modular_bed.preview_clean_to_messy()
			_last_event = "Previewing clean → messy blanket-only transition"
		KEY_Z:
			modular_bed.cycle_frame_variant(-1)
		KEY_X:
			modular_bed.cycle_frame_variant(1)
		KEY_C:
			modular_bed.cycle_pillow_variant(-1)
		KEY_V:
			modular_bed.cycle_pillow_variant(1)
		KEY_B:
			modular_bed.cycle_blanket_variant(-1)
		KEY_N:
			modular_bed.cycle_blanket_variant(1)
		_:
			return
	_update_debug_panel()
	get_viewport().set_input_as_handled()


func _on_blocks_play_requested(_toy: BuildingBlocksToy, actor: Node) -> void:
	if building_blocks_minigame.open_for(actor):
		_last_event = "Opened playable building-block free play"
		_update_debug_panel()


func _on_blocks_minigame_opened(_actor: Node) -> void:
	interaction_ui.visible = false
	furniture_controls.visible = false
	debug_panel.visible = false


func _on_blocks_minigame_closed(_actor: Node) -> void:
	interaction_ui.visible = true
	furniture_controls.visible = true
	debug_panel.visible = debug_enabled
	_last_event = "Closed building blocks; normal movement restored"
	_update_debug_panel()


func _on_block_placed(_block: DraggableToyBlock) -> void:
	_last_event = "Placed a building block"
	_update_debug_panel()


func _on_block_play_progress(
	fun_amount: float, creativity_amount: float, motor_amount: float
) -> void:
	# Hooks only: future needs/skills systems can connect here without coupling
	# this first toy to the character data model.
	_last_event = (
        "Block play hooks → Fun %.2f / Creativity %.2f / Motor %.2f"
		% [
			fun_amount,
			creativity_amount,
			motor_amount,
		]
	)
	_update_debug_panel()


func _on_credits_requested() -> void:
	if CreditsRoomScript.open_from(self):
		_last_event = "Opened Credits & Licenses"


func _on_target_changed(target: Interactable) -> void:
	_last_event = (
        "Target → %s"
		% (
            "none"
			if target == null
			else (
                "%s (%s)"
				% [
					target.interaction_name,
					target.object_id,
				]
			)
		)
	)
	_update_debug_panel()


func _on_interactions_changed(_target: Interactable, _interactions: Array[Dictionary]) -> void:
	_update_debug_panel()


func _on_interaction_executed(target: Interactable, action_id: StringName, succeeded: bool) -> void:
	_last_event = (
        "Executed → %s.%s = %s"
		% [
			target.object_id,
			String(action_id),
			"success" if succeeded else "rejected",
		]
	)
	_update_debug_panel()


func _on_bed_state_changed(bed: BedInteractable, old_state: String, new_state: String) -> void:
	_last_event = "State → %s: %s → %s" % [bed.object_id, old_state, new_state]
	_update_debug_panel()


func _on_bed_variant_changed(
	_bed: BedInteractable, frame_name: String, pillow_name: String, blanket_name: String
) -> void:
	_last_event = "Variants → %s / %s / %s" % [frame_name, pillow_name, blanket_name]
	_update_debug_panel()


func _on_bed_animation_phase_changed(_bed: BedInteractable, phase: String) -> void:
	_last_event = "Animation → %s" % phase
	_update_debug_panel()


func _on_drawer_state_changed(
	dresser: DresserInteractable, old_state: String, new_state: String
) -> void:
	_last_event = "Drawers → %s: %s → %s" % [dresser.object_id, old_state, new_state]
	_update_debug_panel()


func _update_debug_panel() -> void:
	if not debug_enabled:
		debug_label.visible = false
		return
	debug_label.visible = true
	var target := detector.get_current_target()
	var target_text := "none"
	if target != null:
		target_text = "%s (%s)" % [target.interaction_name, target.object_id]
	var action_labels: Array[String] = []
	for option in detector.get_current_interactions():
		action_labels.append(String(option.get("label", "unknown")))
	var variants := modular_bed.get_variant_configuration()
	debug_label.text = (
        "MODULAR BED DEBUG\n"
		+ "Candidates: %d\n" % detector.get_candidate_count()
		+ "Target: %s\n" % target_text
		+ "Actions: %s\n" % ("none" if action_labels.is_empty() else ", ".join(action_labels))
		+ (
            "State: %s | Phase: %s\n"
			% [modular_bed.get_bed_state(), modular_bed.get_animation_phase()]
		)
		+ (
            "Frame: %s\nPillow: %s\nBlanket: %s\n"
			% [
				variants.get("frame_variant", "?"),
				variants.get("pillow_variant", "?"),
				variants.get("blanket_variant", "?"),
			]
		)
		+ _occupancy_text()
		+ _last_event
	)


func _occupancy_text() -> String:
	if modular_bed.is_occupied():
		return "Sleeping: yes\nW: play get-out animation\n"
	return "Sleeping: no\n"


func _on_chalkboard_closed(_actor: Node) -> void:
	interaction_ui.visible = true
	furniture_controls.visible = true
	debug_panel.visible = debug_enabled
	_last_event = "Closed chalkboard; drawing kept"
	_update_debug_panel()


func _install_character_needs() -> void:
	preload("res://scripts/needs/needs_integration.gd").install(self)


func _install_inventory_ui() -> void:
	if has_node("InventoryHUD"):
		return
	add_child(preload("res://scenes/ui/inventory/inventory_hud.tscn").instantiate())
	preload("res://scripts/toys/pickup/toy_inventory.gd").install(self)
