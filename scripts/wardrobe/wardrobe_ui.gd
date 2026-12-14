extends CanvasLayer
## Dresser-only view/session, using the Universal Interaction entry point and
## the player's existing external-interaction lock. No independent inventory.
signal wardrobe_closed
const Outfits = preload("res://scripts/wardrobe/outfit_slots.gd")
const SlotShortcut = preload("res://scripts/interaction/slot_shortcut.gd")
const PANEL = preload("res://assets/ui/dubyuchi_needs/panel.png")
const NORMAL = preload("res://assets/ui/dubyuchi_inventory/button_normal.png")
const HOVER = preload("res://assets/ui/dubyuchi_inventory/button_hover.png")
const PRESSED = preload("res://assets/ui/dubyuchi_inventory/button_pressed.png")
const SLOT = preload("res://assets/ui/dubyuchi_inventory/slot_empty.png")
const JewelryControls = preload("res://scripts/characters/jewelry/jewelry_controls.gd")
const CATEGORIES := ["OUTFITS", "CLOTHES", "PANTS", "DRESSES", "SOCKS", "MERFOLK"]
@export var approach_speed := 100.0
var actor: CharacterBody2D
var dresser: Node2D
var outfits = Outfits.new()
var phase := "closed"
var category := "CLOTHES"
var opening_category := "CLOTHES"
var page := 0
var selected_slot := -1
var owns_lock := false
var approach_elapsed := 0.0
var target := Vector2.ZERO
var hidden_controls: Dictionary = {}
var tabs: Dictionary = {}
var cards: Array[Button] = []
var entries: Array[Dictionary] = []
var _walk_elapsed := 0.0
@onready var root: Control = $Root
var panel: NinePatchRect
var grid: GridContainer
var message: Label
var pager: Label
var previous: Button
var next: Button
var slot_menu: NinePatchRect
var slot_menu_title: Label
var save_button: Button
var wear_button: Button
var replace_button: Button
var clear_button: Button
var close_button: Button
var remove_merfolk_button: Button
var jewelry_picker: PopupPanel


func _ready() -> void:
    layer = 30
    process_priority = 50
    panel = _panel(root, "WardrobePanel", Vector2(456, 384))
    panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    panel.offset_left = -472
    panel.offset_right = -16
    panel.offset_top = 142
    panel.offset_bottom = 526
    _label(panel, "WARDROBE", Vector2(22, 16), Vector2(300, 26), 18)
    close_button = _button(panel, "X", Vector2(396, 16), Vector2(36, 26))
    close_button.pressed.connect(close)
    remove_merfolk_button = _button(panel, "REMOVE OUTFIT", Vector2(146, 16), Vector2(130, 26))
    remove_merfolk_button.hide()
    remove_merfolk_button.pressed.connect(_remove_merfolk_outfit)
    jewelry_picker = JewelryControls.install(self)
    var jewelry := _button(panel, "JEWELRY", Vector2(288, 16), Vector2(100, 26))
    jewelry.pressed.connect(func():
        var equipment := actor.get_node_or_null("Jewelry") if is_instance_valid(actor) else null
        if equipment != null:
            jewelry_picker.show_targets([JewelryControls.target("Toddler", equipment)], Vector2i(410, 112))
    )
    for i in CATEGORIES.size():
        var tab := _button(panel, CATEGORIES[i], Vector2(22 + i * 69, 52), Vector2(66, 28))
        tab.add_theme_font_size_override("font_size", 12)
        tab.pressed.connect(show_category.bind(CATEGORIES[i]))
        tabs[CATEGORIES[i]] = tab
    grid = GridContainer.new()
    grid.name = "WardrobeGrid"
    grid.position = Vector2(22, 92)
    grid.columns = 3
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    panel.add_child(grid)
    previous = _button(panel, "<", Vector2(22, 320), Vector2(40, 26))
    next = _button(panel, ">", Vector2(394, 320), Vector2(40, 26))
    pager = _label(panel, "", Vector2(70, 320), Vector2(316, 26))
    pager.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    previous.pressed.connect(
        func():
            page = maxi(0, page - 1)
            refresh()
    )
    next.pressed.connect(
        func():
            page += 1
            refresh()
    )
    message = _label(
        panel, "Changes apply to your current clothing.", Vector2(22, 350), Vector2(412, 20), 12
    )
    slot_menu = _panel(panel, "OutfitActions", Vector2(254, 196))
    slot_menu.position = Vector2(102, 112)
    slot_menu.z_index = 10
    slot_menu_title = _label(slot_menu, "", Vector2(18, 12), Vector2(174, 26))
    var dismiss := _button(slot_menu, "X", Vector2(206, 12), Vector2(28, 26))
    dismiss.pressed.connect(func(): slot_menu.hide())
    save_button = _button(slot_menu, "SAVE CURRENT OUTFIT", Vector2(18, 52), Vector2(218, 32))
    wear_button = _button(slot_menu, "WEAR OUTFIT", Vector2(18, 52), Vector2(218, 32))
    replace_button = _button(slot_menu, "REPLACE OUTFIT", Vector2(18, 94), Vector2(218, 32))
    clear_button = _button(slot_menu, "CLEAR SLOT", Vector2(18, 136), Vector2(218, 32))
    save_button.pressed.connect(_save_selected)
    replace_button.pressed.connect(_save_selected)
    wear_button.pressed.connect(_wear_selected)
    clear_button.pressed.connect(_clear_selected)
    slot_menu.hide()
    panel.hide()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func open_for(player: Node, source: Node2D) -> bool:
    if phase != "closed" or not player is CharacterBody2D:
        return false
    if (
        not player.has_method("get_equipped_clothing_items")
        or player.is_external_interaction_locked()
        or not player.can_start_toddler_interaction()
    ):
        return false
    actor = player
    opening_category = "CLOTHES"
    dresser = source
    outfits.bind_player(actor)
    target = dresser.get_interaction_anchor_global_position(actor)
    var distance := actor.global_position.distance_to(target)
    # Universal proximity chooses the dresser. Never teleport through furniture.
    if distance > 150.0 or actor.test_move(actor.global_transform, target - actor.global_position):
        return false
    actor.begin_external_interaction()
    owns_lock = true
    phase = "approaching"
    approach_elapsed = 0.0
    _walk_elapsed = 0.0
    actor.tree_exiting.connect(_actor_exiting, CONNECT_ONE_SHOT)
    var room := actor.get_parent()
    for path in ["Interface/DebugPanel", "Interface/FurnitureControls", "Interface/InteractionUI"]:
        var control := room.get_node_or_null(path) as CanvasItem
        if control != null:
            hidden_controls[control] = control.visible
            control.hide()
    return true


func _physics_process(delta: float) -> void:
    if phase != "approaching":
        return
    if not is_instance_valid(actor) or not is_instance_valid(dresser):
        close()
        return
    approach_elapsed += delta
    if approach_elapsed > 3.0:
        close()
        return
    var remaining := target - actor.global_position
    if remaining.length() <= 0.5:
        actor.velocity = Vector2.ZERO
        dresser.set_drawer_state(dresser.STATE_OPEN)
        phase = "open"
        panel.show()
        show_category(opening_category)
        return
    var movement := remaining.limit_length(approach_speed * delta)
    var collision := actor.move_and_collide(movement)
    if collision != null:
        close()
        return
    # Select existing walk frames; synchronize the same clothing via its normal signal.
    _walk_elapsed += delta
    var body: AnimatedSprite2D = actor.toddler_body_animation
    if body.sprite_frames.has_animation(&"walk"):
        body.animation = &"walk"
        body.frame = int(_walk_elapsed * 8.0) % body.sprite_frames.get_frame_count(&"walk")
        body.pause()


func open_outfit_slots() -> void:
    if phase == "closed":
        return
    opening_category = "OUTFITS"
    if phase == "open":
        show_category("OUTFITS")


func show_category(value: String) -> void:
    if not CATEGORIES.has(value):
        return
    category = value
    page = 0
    slot_menu.hide()
    refresh()


func refresh() -> void:
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cards.clear()
    remove_merfolk_button.visible = category == "MERFOLK"
    if remove_merfolk_button.visible:
        remove_merfolk_button.disabled = not outfits.is_wearing_merfolk()
    for name_ in tabs:
        tabs[name_].add_theme_stylebox_override(
            "normal", _style(PRESSED if name_ == category else NORMAL, 6)
        )
    if category == "OUTFITS":
        for i in Outfits.SLOT_COUNT:
            var card := _card("OutfitSlot%d" % (i + 1), Vector2(132, 68))
            card.pressed.connect(open_slot.bind(i))
            _label(card, str(i + 1), Vector2(6, 4), Vector2(16, 16), 12)
            if outfits.slots[i] == null:
                _label(card, "Empty", Vector2(24, 24), Vector2(88, 20))
            else:
                var refs: Array = outfits.slots[i].items
                card.tooltip_text = "\n".join(refs.map(func(r): return outfits.label_for(r)))
                var visible_refs: Array = refs.filter(
                    func(r): return r.slot in ["shirt", "one_piece", "bottoms"]
                )
                if visible_refs.is_empty():
                    visible_refs = refs
                for j in mini(2, visible_refs.size()):
                    _icon(
                        card,
                        outfits.thumbnail(visible_refs[j]),
                        Vector2(25 + j * 46, 10),
                        Vector2(44, 50)
                    )
        previous.hide()
        next.hide()
        pager.text = "9 saved outfit slots"
    else:
        entries = outfits.available(category)
        var pages := maxi(1, ceili(entries.size() / 6.0))
        page = clampi(page, 0, pages - 1)
        for i in range(page * 6, mini(entries.size(), (page + 1) * 6)):
            var entry := entries[i]
            var card := _card("Clothing_%s" % entry.id, Vector2(132, 104))
            card.tooltip_text = entry.label
            _icon(card, outfits.thumbnail(entry), Vector2(30, 10), Vector2(72, 58))
            _label(card, entry.label, Vector2(8, 72), Vector2(116, 22), 12)
            card.pressed.connect(_equip.bind(entry))
        previous.show()
        next.show()
        previous.disabled = page == 0
        next.disabled = page == pages - 1
        pager.text = (
            "%d / %d" % [page + 1, pages]
            if not entries.is_empty()
            else "No compatible clothing in this category."
        )
        if category == "MERFOLK" and not entries.is_empty():
            pager.text = entries[0].clan


func _equip(ref: Dictionary) -> void:
    if phase != "open":
        return
    message.text = "Wearing " + ref.label if outfits.equip(ref) else outfits.error_message
    if category == "MERFOLK":
        remove_merfolk_button.disabled = not outfits.is_wearing_merfolk()


func _remove_merfolk_outfit() -> void:
    if phase == "open" and outfits.is_wearing_merfolk():
        if actor.unequip_modular_clothing_slot("one_piece"):
            message.text = "Merfolk outfit removed."
        else:
            message.text = actor.clothing_equipment.last_capacity_error
        remove_merfolk_button.disabled = not outfits.is_wearing_merfolk()


func open_slot(index: int) -> void:
    selected_slot = index
    var filled: bool = outfits.slots[index] != null
    slot_menu_title.text = "OUTFIT %d" % (index + 1)
    save_button.visible = not filled
    wear_button.visible = filled
    replace_button.visible = filled
    clear_button.visible = filled
    slot_menu.show()


func _save_selected() -> void:
    var ok: bool = outfits.save_current(selected_slot)
    message.text = "Outfit %d saved." % (selected_slot + 1) if ok else outfits.error_message
    if ok:
        slot_menu.hide()
        refresh()


func _wear_selected() -> void:
    var ok: bool = outfits.wear(selected_slot)
    message.text = "Wearing outfit %d." % (selected_slot + 1) if ok else outfits.error_message
    if ok:
        slot_menu.hide()


func _clear_selected() -> void:
    var ok: bool = outfits.clear_slot(selected_slot)
    message.text = "Outfit slot cleared." if ok else outfits.error_message
    if ok:
        slot_menu.hide()
        refresh()


func close() -> void:
    if phase == "closed":
        return
    phase = "closed"
    jewelry_picker.hide()
    panel.hide()
    slot_menu.hide()
    if is_instance_valid(dresser):
        dresser.set_drawer_state(dresser.STATE_CLOSED)
    if is_instance_valid(actor):
        actor.velocity = Vector2.ZERO
        if owns_lock:
            actor.end_external_interaction()
        if actor.tree_exiting.is_connected(_actor_exiting):
            actor.tree_exiting.disconnect(_actor_exiting)
    owns_lock = false
    for control in hidden_controls:
        if is_instance_valid(control):
            control.visible = hidden_controls[control]
    hidden_controls.clear()
    wardrobe_closed.emit()


func _actor_exiting() -> void:
    close()


func _exit_tree() -> void:
    close()


func _input(event: InputEvent) -> void:
    if phase == "closed":
        return
    if event is InputEventKey:
        if SlotShortcut.pressed(event):
            open_outfit_slots()
        elif event.is_action_pressed(&"ui_cancel") and not event.echo:
            close()
        elif event.pressed and not event.echo and event.is_action_pressed(&"interact"):
            if slot_menu.visible:
                slot_menu.hide()
            else:
                close()
        # Wardrobe context owns keyboard events until closed; no Input Map changes.
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and not panel.get_global_rect().has_point(event.position):
        get_viewport().set_input_as_handled()


func _style(texture: Texture2D, margin: int) -> StyleBoxTexture:
    var style := StyleBoxTexture.new()
    style.texture = texture
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        style.set_texture_margin(side, margin)
    return style


func _panel(parent: Node, node_name: String, dimensions: Vector2) -> NinePatchRect:
    var p := NinePatchRect.new()
    p.name = node_name
    p.texture = PANEL
    p.size = dimensions
    p.patch_margin_left = 26
    p.patch_margin_right = 26
    p.patch_margin_top = 26
    p.patch_margin_bottom = 26
    p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    parent.add_child(p)
    return p


func _button(parent: Node, caption: String, at: Vector2, dimensions: Vector2) -> Button:
    var b := Button.new()
    b.text = caption
    b.position = at
    b.size = dimensions
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 13)
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        b.add_theme_stylebox_override(
            state,
            _style(HOVER if state == "hover" else (PRESSED if state == "pressed" else NORMAL), 6)
        )
    for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
        b.add_theme_color_override(state, Color("403632"))
    parent.add_child(b)
    b.size = dimensions
    return b


func _card(node_name: String, dimensions: Vector2) -> Button:
    var card := _button(grid, "", Vector2.ZERO, dimensions)
    card.name = node_name
    card.custom_minimum_size = dimensions
    card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    card.add_theme_stylebox_override("normal", _style(SLOT, 6))
    cards.append(card)
    return card


func _label(
    parent: Node, caption: String, at: Vector2, dimensions: Vector2, font_size: int = 13
) -> Label:
    var label := Label.new()
    label.text = caption
    label.position = at
    label.size = dimensions
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color("403632"))
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(label)
    label.size = dimensions
    return label


func _icon(parent: Node, texture: Texture2D, at: Vector2, dimensions: Vector2) -> void:
    var icon := TextureRect.new()
    icon.texture = texture
    icon.position = at
    icon.size = dimensions
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
    icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(icon)
