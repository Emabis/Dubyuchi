extends PopupPanel
## Shared equipment picker for wardrobe, hospital, and character test rooms.
const Catalog = preload("res://scripts/characters/jewelry/jewelry_catalog.gd")
const SLOTS = ["face", "eye", "mask"] + Catalog.SLOTS
var _labels := {}
var _availability: Label
var _targets: Array[Dictionary] = []
var _equipment: Node
var _pickers := {}
var _right: Vector2i


static func install(parent: Node) -> PopupPanel:
    var panel = load("res://scripts/characters/jewelry/jewelry_controls.gd").new()
    panel.name = "JewelryPicker"
    parent.add_child(panel)
    return panel


static func target(label: String, equipment: Node) -> Dictionary:
    return {"name": label, "equipment": equipment}


func _ready() -> void:
    popup_hide.connect(func():
        _targets.clear()
        _equipment = null
    )


func show_targets(entries: Array, at := Vector2i(850, 112)) -> void:
    if entries.is_empty():
        return
    _targets.assign(entries)
    _right = at
    for child in get_children():
        child.free()
    _pickers.clear()
    _labels.clear()

    var margin := MarginContainer.new()
    add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["top", "left", "bottom", "right"]:
        margin.add_theme_constant_override("margin_" + side, 15)
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation", 8)
    margin.add_child(stack)
    var title := Label.new()
    title.text = "Accessories"
    title.add_theme_font_size_override("font_size", 22)
    stack.add_child(title)
    if _targets.size() > 1:
        var menu := OptionButton.new()
        menu.name = "JewelryCharacter"
        for entry in _targets:
            menu.add_item(entry.name)
        menu.select(0)
        menu.item_selected.connect(_select_character)
        stack.add_child(menu)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 7)
    stack.add_child(grid)
    for slot: String in SLOTS:
        var label := Label.new()
        label.text = Catalog.LABELS.get(slot, {"face":"Face accessory", "eye":"Eye", "mask":"Medical mask"}.get(slot, ""))
        _labels[slot] = label
        grid.add_child(label)
        var menu := OptionButton.new()
        menu.name = slot
        menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        menu.item_selected.connect(_equip.bind(slot, menu))
        _pickers[slot] = menu
        grid.add_child(menu)
    _availability = Label.new()
    _availability.text = "Accessories are available from Toddler onward."
    _availability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    stack.add_child(_availability)
    var done := Button.new()
    done.text = "Done"
    done.pressed.connect(hide)
    stack.add_child(done)
    _select_character(0)
    popup(Rect2i(at, Vector2i(410, 440 if _targets.size() > 1 else 405)))


func _select_character(index: int) -> void:
    _equipment = _targets[index].equipment
    if visible and _targets.size() > 1:
        position.x = 22 if index >= _targets.size() - 2 else _right.x
    _sync()


func _sync() -> void:
    var age: String = _equipment.stage()
    var worn: Dictionary = _equipment.selections()
    var face := Catalog.item(worn.get("face", ""))
    _availability.visible = age == "swaddle"
    for slot: String in SLOTS:
        var menu: OptionButton = _pickers[slot]
        var show_slot := age != "swaddle"
        if slot == "eye":
            show_slot = show_slot and face.get("kind") in ["patch", "mono"]
        elif slot == "mask":
            show_slot = show_slot and face.has("group") and face.group != "Other"
        _labels[slot].visible = show_slot
        menu.visible = show_slot
        if not show_slot:
            continue
        menu.clear()
        if slot == "eye":
            _add_option(menu, "Wearer's left", "left")
            _add_option(menu, "Wearer's right", "right")
            menu.select(1 if worn.get("eye") == "right" else 0)
        elif slot == "mask":
            _add_option(menu, "Off", false)
            _add_option(menu, "On", true)
            menu.select(1 if worn.get("mask", false) else 0)
        else:
            _add_option(menu, "None", "")
            menu.select(0)
            for row: Dictionary in Catalog.items_for(age, slot):
                _add_option(menu, row.name, row.id)
                if worn.get(slot) == row.id:
                    menu.select(menu.item_count - 1)


func _add_option(menu: OptionButton, label: String, id: Variant) -> void:
    menu.add_item(label)
    menu.set_item_metadata(menu.item_count - 1, id)


func _equip(index: int, slot: String, menu: OptionButton) -> void:
    if not is_instance_valid(_equipment):
        hide()
        return
    var item: Variant = menu.get_item_metadata(index)
    if slot == "eye":
        _equipment.set_eye(item)
    elif slot == "mask":
        _equipment.set_mask(item)
    elif item == "":
        _equipment.unequip(slot)
    else:
        _equipment.equip(item)
    if slot == "face":
        _sync()
