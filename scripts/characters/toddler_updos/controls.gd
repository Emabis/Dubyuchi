extends CanvasLayer
const Updos = preload("res://scripts/characters/toddler_straight_updos.gd")
var actor: Node
var selector: OptionButton

func _ready() -> void:
    layer = 24
    selector = OptionButton.new()
    selector.name = "FasteningOptions"
    selector.position = Vector2(950, 64)
    selector.custom_minimum_size = Vector2(310, 36)
    selector.tooltip_text = "Fastening for this toddler updo"
    for title in Updos.NAMES:
        selector.add_item(title)
    selector.item_selected.connect(func(index: int): Updos.equip(actor, Updos.OPTIONS[index]))
    add_child(selector)

func _process(_delta: float) -> void:
    var n := Updos.active_number(actor, actor.species)
    selector.visible = n > 0
    if n > 0:
        var choice := Updos.active_choice(actor, actor.species)
        var index := Updos.OPTIONS.find(choice)
        selector.select(maxi(index, 0))
