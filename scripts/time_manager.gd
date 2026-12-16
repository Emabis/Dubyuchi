extends Node
## Compatibility API for the registry WorldCalendar. Task 15 supplies elapsed game minutes.
signal birthday_arrived(new_age: int)
const Dates = preload("res://scripts/aging/civil_date.gd")
var current_age: int = 0
var current_date: Dictionary:
    get: return CharacterRegistry.age_system.current_date

func _ready() -> void:
    CharacterRegistry.current_player_changed.connect(func(_id): sync_player())
    CharacterRegistry.age_system.clock_restored.connect(func(_date): sync_player())
    CharacterRegistry.age_system.age_changed.connect(_age_changed)
    sync_player()

func sync_player() -> void:
    var player := CharacterRegistry.get_current_player()
    current_age = player.age if player else 0

func _age_changed(id: String, _before: int, years: int) -> void:
    if id == CharacterRegistry.current_player_id:
        current_age = years
        birthday_arrived.emit(years)

func set_age(_new_age: int) -> void:
    # Legacy calls can resync but cannot mutate an individual's birth date.
    sync_player()

func advance_to(date: Dictionary, persist := true) -> bool:
    return CharacterRegistry.advance_to(date,persist)

func advance_days(days: int, persist := true) -> bool:
    return advance_to(Dates.after_days(current_date,days),persist)

func advance_one_year(persist := true) -> bool:
    return advance_years(1,persist)

func advance_months(count:int,persist:=true) -> bool:
    return advance_to(CharacterRegistry.world_calendar.Rules.shift_month(current_date,count),persist) if count>=0 else false

func advance_years(count:int,persist:=true) -> bool:
    if count<0 or count>2*Dates.LIMIT: return false
    return advance_to(Dates.anniversary(current_date,current_date.year+count,CharacterRegistry.age_system.leap_policy),persist)

func advance_minutes(count:int,persist:=true) -> bool:
    if not CharacterRegistry.world_calendar.advance_minutes(count,CharacterRegistry.characters): return false
    return not persist or CharacterRegistry.characters.is_empty() or CharacterRegistry.save_to_disk()

func midnight(persist:=true) -> bool:
    return advance_minutes(1440-CharacterRegistry.world_calendar.minute,persist)
