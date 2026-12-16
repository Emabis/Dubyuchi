extends RefCounted
## A registry owns one world clock. No actor or OS clock participates in age math.
const Dates = preload("res://scripts/aging/civil_date.gd")
const Stages = preload("res://scripts/aging/life_stages.gd")
signal birthday_reached(character_id: String, years: int, anniversary: Dictionary)
signal age_changed(character_id: String, old_age: int, new_age: int)
signal life_stage_changed(character_id: String, previous: String, current: String, crossed: Array[String])
signal date_changed(previous: Dictionary, current: Dictionary)
signal clock_restored(current: Dictionary)
var _date := Dates.make(0,1,1)
var _policy := Dates.DEFAULT_POLICY
var _updating := false
var current_date: Dictionary:
    get: return _date.duplicate()
var leap_policy: String:
    get: return _policy

# A future clan rule provider can select the anniversary policy per record.
# No clan changes chronological age, ceremonies or lifespan in this version.
func rules_for(_person: Resource) -> Dictionary:
    return {"leap_policy":_policy}

func age_at(birth: Dictionary, when: Dictionary) -> Variant:
    var b := Dates.normalize(birth)
    var d := Dates.normalize(when)
    if b.is_empty() or d.is_empty() or Dates.key(b) > Dates.key(d):
        return null
    return Dates.completed(b,d,_policy)

func is_birthday(person: Resource) -> bool:
    var b := Dates.normalize(person.birthday)
    return not b.is_empty() and b.year < _date.year and Dates.key(_date) == Dates.key(Dates.anniversary(b,_date.year,rules_for(person).leap_policy))

func snapshot() -> Dictionary:
    return {"date":current_date, "leap_policy":_policy}

func restore(clock: Dictionary) -> bool:
    if _updating:
        return false
    var d := Dates.normalize(clock.get("date"))
    var policy: Variant = clock.get("leap_policy", Dates.DEFAULT_POLICY)
    if d.is_empty() or policy not in Dates.POLICIES:
        return false
    _date = d
    _policy = policy
    clock_restored.emit(current_date)
    return true

func bind(person: Resource) -> bool:
    var b := Dates.normalize(person.birthday)
    if b.is_empty() or Dates.key(b) > Dates.key(_date):
        return false
    person.bind_world_date(b, Dates.completed(b,_date,rules_for(person).leap_policy))
    return true

# Retire selections in CharacterData, even for unloaded NPCs. Preserve the
# current keys too so existing fit-aware controllers can reuse compatible IDs.
const APPEARANCE_KEYS := ["baby_template","baby_worn","toddler_worn_ids","toddler_pockets","toddler_updo_fastenings",
    "child_clothing","child_outerwear","female_clothing","male_clothing","teen_clothing",
    "mermaid_outfits","approved_hat_id","jewelry","updo_fastening_choices",
    "hair_style_id","child_hair_style","crow_horn_default"]
static func _retain_stage(person: Resource, previous: String) -> void:
    var selection := {}
    for key in APPEARANCE_KEYS:
        if person.metadata.has(key):
            selection[key] = person.metadata[key]
    if selection.is_empty():
        return
    var storage: Variant = person.metadata.get("age_stage_storage",{})
    if storage is Dictionary:
        storage[previous] = selection.duplicate(true)
        person.metadata["age_stage_storage"] = storage

func advance_to(target: Dictionary, people: Dictionary) -> bool:
    var next := Dates.normalize(target)
    if _updating or next.is_empty() or Dates.key(next) < Dates.key(_date):
        return false
    if Dates.key(next) == Dates.key(_date):
        return true
    var changes := []
    var ids := people.keys()
    ids.sort()
    # Preflight the complete roster so a bad DOB cannot age only half a family.
    for id in ids:
        var person: Resource = people[id]
        var b := Dates.normalize(person.birthday)
        if b.is_empty() or Dates.key(b) > Dates.key(_date):
            return false
        var policy: String = rules_for(person).leap_policy
        var old := Dates.completed(b,_date,policy)
        var years := Dates.completed(b,next,policy)
        if years != old:
            changes.append({"record":person,"id":id,"old":old,"years":years,"from":Stages.stage(old),
                "to":Stages.stage(years),"birthday":b,"policy":policy})
    _updating = true
    for c in changes:
        if c.from != c.to:
            c.record.stage_will_change.emit(c.from,c.to)
            _retain_stage(c.record,c.from)
    var prior := _date
    _date = next
    for c in changes:
        c.record.bind_world_date(c.birthday,c.years)
    # All numerical ages are coherent before any listener sees the new date.
    for c in changes:
        if c.from != c.to:
            life_stage_changed.emit(c.id,c.from,c.to,Stages.crossed(c.old,c.years))
        age_changed.emit(c.id,c.old,c.years)
        if birthday_reached.has_connections():
            for year in range(c.old+1,c.years+1):
                birthday_reached.emit(c.id,year,Dates.anniversary(c.birthday,c.birthday.year+year,c.policy))
        c.record.emit_changed()
    date_changed.emit(prior.duplicate(),current_date)
    _updating = false
    return true

func advance_days(count: int, people: Dictionary) -> bool:
    return advance_to(Dates.after_days(_date,count),people)
