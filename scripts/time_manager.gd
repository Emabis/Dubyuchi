extends Node

signal birthday_arrived(new_age: int)

@export_range(0, 160, 1) var current_age: int = 0


func _ready() -> void:
    var player := CharacterRegistry.get_current_player()
    if player != null:
        current_age = player.age


func set_age(new_age: int) -> void:
    var clamped_age: int = maxi(new_age, 0)
    if clamped_age == current_age:
        return

    current_age = clamped_age
    if CharacterRegistry.has_current_player():
        CharacterRegistry.set_character_age(CharacterRegistry.current_player_id, current_age)
    birthday_arrived.emit(current_age)


func advance_one_year() -> void:
    set_age(current_age + 1)
