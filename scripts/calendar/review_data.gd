extends RefCounted
## Fixtures for the isolated calendar scene only.
const Clock=preload("res://scripts/calendar/world_calendar.gd")
const Record=preload("res://scripts/data/character_data.gd")
var clock=Clock.new()
var people:Dictionary={}
func _init():
    var fixture=JSON.parse_string(FileAccess.get_file_as_string(Clock.ROOT+"review_sample.json"))
    clock.restore({"date":Clock.Dates.make(2026,10,31)})
    for row in fixture.people:
        var p=Record.new()
        p.character_id=row[0]
        p.name=row[1]
        p.household_id="calendar_lab"
        p.birthday=Clock.Dates.make(row[2],row[3],row[4])
        p.gender=row[5]
        p.genetics={"skin_palette_id":row[6]}
        p.metadata={"hair_color":row[7],"eye_color":row[8],"ear_type":row[9]}
        if row[0]=="liv": p.metadata.child_hair_style=6
        clock.bind(p)
        people[row[0]]=p
    clock.observe(people,"mira")
    for e in fixture.events:
        clock.register_event(e)
    clock.advance_minutes(1438-clock.minute,people)
