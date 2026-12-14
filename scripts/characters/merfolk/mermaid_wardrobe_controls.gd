extends PopupPanel

var _wardrobes: Array = []
var _wearer: OptionButton
var _outfit: OptionButton
var _status: Label


func setup(wardrobes: Array) -> void:
    _wardrobes = wardrobes
    title = "Mermaid Clan wardrobe"
    var box := VBoxContainer.new()
    box.name = "MermaidOptions"
    box.position = Vector2(12, 12)
    box.custom_minimum_size = Vector2(326, 0)
    add_child(box)
    var heading := Label.new()
    heading.text = "Mermaid Clan wardrobe"
    box.add_child(heading)
    _wearer = OptionButton.new()
    _wearer.tooltip_text = "Life stage"
    for wardrobe in _wardrobes:
        var stage: String = wardrobe.get_parent().life_stage
        _wearer.add_item(stage.capitalize())
    box.add_child(_wearer)
    _wearer.visible = _wardrobes.size() > 1
    _wearer.item_selected.connect(func(_index: int): _update_choices())
    _outfit = OptionButton.new()
    _outfit.name = "MermaidOutfit"
    _outfit.tooltip_text = "Mermaid Clan outfit"
    box.add_child(_outfit)
    _outfit.item_selected.connect(_equip_selected)
    var directions := HBoxContainer.new()
    box.add_child(directions)
    for back in [false, true]:
        var button := Button.new()
        button.text = "Back" if back else "Front"
        button.pressed.connect(func(): _selected_wardrobe().set_back_view(back))
        directions.add_child(button)
    var close := Button.new()
    close.text = "Close"
    close.pressed.connect(hide)
    directions.add_child(close)
    _status = Label.new()
    _status.custom_minimum_size = Vector2(312, 32)
    _status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(_status)
    _update_choices()


func open_wardrobe() -> void:
    _update_choices()
    var screen := get_parent().get_viewport().get_visible_rect().size
    popup(Rect2i(maxi(0, int(screen.x) - 382), 148, 350, 198))


func _selected_wardrobe() -> Node:
    return _wardrobes[maxi(0, _wearer.selected)]


func _update_choices() -> void:
    var wardrobe := _selected_wardrobe()
    _outfit.clear()
    _outfit.add_item("No Mermaid outfit")
    _outfit.set_item_metadata(0, "")
    var selected := 0
    for item: Dictionary in wardrobe.outfits():
        var caption: String = item.name
        if item.collection == "Coming of Age":
            caption += " · Coming of Age"
        _outfit.add_item(caption)
        var index := _outfit.item_count - 1
        _outfit.set_item_metadata(index, item.id)
        if item.id == wardrobe.equipped_id:
            selected = index
    _outfit.select(selected)
    _status.text = ""


func _equip_selected(index: int) -> void:
    var wardrobe := _selected_wardrobe()
    if wardrobe.equip(str(_outfit.get_item_metadata(index))):
        _status.text = ""
    else:
        var failure: String = wardrobe.error_message
        _update_choices()
        _status.text = failure
