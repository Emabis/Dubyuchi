extends RefCounted
## Convert only copies during staged loading. Never mutate a frozen checkpoint.
const Dates = preload("res://scripts/aging/civil_date.gd")
const Stages = preload("res://scripts/aging/life_stages.gd")

static func clock_for(data: Dictionary) -> Dictionary:
    if data.has("world_clock"):
        var clock: Variant = data.world_clock
        if not clock is Dictionary or Dates.normalize(clock.get("date")).is_empty() or clock.get("leap_policy") not in Dates.POLICIES:
            return {}
        var result := {"date":Dates.normalize(clock.date),"leap_policy":clock.leap_policy}
        if clock.has("calendar"):
            result.calendar = clock.calendar
        return result
    # V35 created age-zero players on a signed Year 0 axis. Anchor legacy
    # worlds to the player's last birthday, keeping other newborns in the past.
    var anchor := {}
    var latest := {}
    var fallback := {}
    for row in data.characters:
        if not row is Dictionary:
            return {}
        var b := Dates.normalize(row.get("birthday"))
        if b.is_empty():
            continue
        if latest.is_empty() or Dates.key(b) > Dates.key(latest):
            latest = b
        var known_age: Variant = row.get("age",0)
        if (known_age is int or known_age is float) and known_age >= 0 and known_age <= 2 * Dates.LIMIT and int(known_age) == known_age:
            var implied := Dates.anniversary(b,b.year+int(known_age),Dates.DEFAULT_POLICY)
            if fallback.is_empty() or Dates.key(implied) > Dates.key(fallback):
                fallback = implied
        if row.get("character_id") == data.current_player_id:
            var n: Variant = row.get("age",0)
            if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n > 2 * Dates.LIMIT or int(n) != n:
                return {}
            anchor = Dates.anniversary(b,b.year+int(n),Dates.DEFAULT_POLICY)
    if anchor.is_empty():
        anchor = fallback if not fallback.is_empty() else Dates.make(0,1,1)
    if not latest.is_empty() and Dates.key(latest) > Dates.key(anchor):
        if latest.year > anchor.year:
            return {}
        anchor = latest
    return {"date":Dates.normalize(anchor),"leap_policy":Dates.DEFAULT_POLICY}

static func prepare(source: Variant, clock: Dictionary, legacy: bool) -> Dictionary:
    if not source is Dictionary or not source.get("metadata") is Dictionary:
        return {}
    var row: Dictionary = source.duplicate(true)
    var n: Variant = row.get("age")
    if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n > 2 * Dates.LIMIT or int(n) != n:
        return {}
    if not row.get("life_stage") is String:
        return {}
    var stage: String = row.life_stage
    if stage == "baby":
        stage = "infant"
    if stage not in Stages.IDS:
        return {}
    var today: Dictionary = clock.date
    if legacy and (row.get("birthday") == null or (row.birthday is Dictionary and row.birthday.is_empty())):
        var i := Stages.IDS.find(stage)
        var age := maxi(int(n),Stages.STARTS[i])
        if i+1 < Stages.STARTS.size():
            age = mini(age,Stages.STARTS[i+1]-1)
        row.birthday = Dates.anniversary(today,today.year-age,"feb_28")
        row.metadata["age_migration"] = {"estimated":true,"previous_age":n,"previous_stage":row.life_stage,"as_of":today.duplicate()}
    var dob := Dates.normalize(row.get("birthday"))
    if dob.is_empty() or Dates.key(dob) > Dates.key(today):
        return {}
    var actual := Dates.completed(dob,today,clock.leap_policy)
    var new_stage := Stages.stage(actual)
    if legacy and (actual != n or row.life_stage != new_stage) and not row.metadata.has("age_migration"):
        row.metadata["age_migration"] = {"estimated":false,"previous_age":n,"previous_stage":row.life_stage,"as_of":today.duplicate()}
    row.birthday = dob
    row.age = actual
    row.life_stage = new_stage
    return row
