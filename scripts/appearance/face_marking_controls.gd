extends PopupPanel
## Build the selector from the same catalog that supplies the visible layers.
const Patterns = preload("res://scripts/appearance/face_marking_patterns.gd")
const FaceCatalog = preload("res://scripts/appearance/face_feature_catalog.gd")
const WIDTH := 400
var targets: Array[Dictionary] = []
var options: GridContainer
var _features := false


static func target(actor: Node, stage: String) -> Dictionary:
    return {
        "stage": stage,
        "read": actor.get_face_markings,
        "apply": actor.set_face_markings,
    }


static func feature_target(actor: Node) -> Dictionary:
    return {
        "stage": actor.life_stage,
        "read": actor.get_face_features,
        "apply": actor.set_face_features,
    }


func show_features(values: Array, at := Vector2i(858, 110)) -> void:
    show_targets(values, at, true)


func show_targets(values: Array, at := Vector2i(858, 110), features := false) -> void:
    _features = features
    targets.assign(values)
    if targets.is_empty():
        return
    for child in get_children():
        child.free()

    var margin := MarginContainer.new()
    for side in ["left", "top", "right", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 12)
    add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation", 6)
    margin.add_child(stack)

    var title_label := Label.new()
    title_label.text = "Eyes, brows and mouth" if _features else "Facial markings"
    title_label.add_theme_font_size_override("font_size", 20)
    stack.add_child(title_label)

    if targets.size() > 1:
        var ages := OptionButton.new()
        ages.name = "FaceStage" if _features else "MarkingStage"
        for entry in targets:
            ages.add_item(str(entry.stage).replace("_", " ").capitalize())
        ages.item_selected.connect(_select_target)
        stack.add_child(ages)

    options = GridContainer.new()
    options.columns = 2
    options.add_theme_constant_override("h_separation", 10)
    options.add_theme_constant_override("v_separation", 6)
    stack.add_child(options)
    var close := Button.new()
    close.text = "Done"
    close.pressed.connect(hide)
    stack.add_child(close)
    _select_target(0)
    var height := (300 if targets.size() > 1 else 264) if _features else (414 if targets.size() > 1 else 392)
    popup(Rect2i(at, Vector2i(WIDTH, height)))


func _select_target(index: int) -> void:
    for child in options.get_children():
        child.free()
    var entry := targets[index]
    var stage: String = entry.stage
    if visible and targets.size() > 1:
        # Keep the selected character in view while its options are open.
        position.x = 20 if stage in ["middle_aged", "elder"] else 858
    var read: Callable = entry.read
    var apply: Callable = entry.apply
    var selections: Dictionary = read.call()
    var labels: Dictionary = FaceCatalog.LABELS if _features else Patterns.LABELS
    for group: String in labels:
        var available: Dictionary = FaceCatalog.OPTIONS[group] if _features else Patterns.STAGES[stage].get(group, {})
        if available.is_empty():
            continue
        var label := Label.new()
        label.text = labels[group]
        label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        label.custom_minimum_size.x = 112
        options.add_child(label)
        var picker := OptionButton.new()
        picker.name = group
        picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if not _features or group in ["brow", "mouth"]:
            picker.add_item("From expression" if _features else "None")
            picker.set_item_metadata(0, "")
        var item_labels: Dictionary = FaceCatalog.OPTIONS[group] if _features else Patterns.OPTIONS[group]
        for id: String in item_labels:
            if available.has(id):
                picker.add_item(id if _features else item_labels[id])
                var item := picker.item_count - 1
                picker.set_item_metadata(item, id)
                if selections.get(group) == id:
                    picker.select(item)
        picker.item_selected.connect(_choose.bind(read, apply, group, picker))
        options.add_child(picker)


func _choose(index: int, read: Callable, apply: Callable, group: String, picker: OptionButton) -> void:
    if not read.is_valid() or not apply.is_valid():
        hide()
        return
    var selections: Dictionary = read.call()
    var choice: String = picker.get_item_metadata(index)
    if choice.is_empty() and not _features:
        selections.erase(group)
    else:
        selections[group] = choice
    if _features and group == "expression":
        for field in ["brow", "mouth"]:
            selections[field] = ""
            options.get_node(field).select(0)
    apply.call(selections)
