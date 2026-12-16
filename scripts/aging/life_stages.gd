extends RefCounted
## These are wire IDs. "infant" is the Phase 5B character called Baby in the UI.
const IDS := ["newborn", "infant", "toddler", "child", "teen", "adult", "middle_aged", "elder"]
const LABELS := ["Newborn", "Baby", "Toddler", "Child", "Teen", "Adult", "Middle-aged", "Elder"]
const STARTS := [0, 1, 2, 5, 13, 20, 40, 65]

static func stage(age: int) -> String:
    for i in range(STARTS.size() - 1, 0, -1):
        if age >= STARTS[i]:
            return IDS[i]
    return IDS[0]

static func label(id: String) -> String:
    var i := IDS.find(id)
    return LABELS[i] if i >= 0 else id.capitalize()

static func adjacent(id: String, direction: int) -> String:
    var i := IDS.find(id) + direction
    return LABELS[i] if IDS.has(id) and i >= 0 and i < IDS.size() else "—"

static func crossed(old_age: int, new_age: int) -> Array[String]:
    var result: Array[String] = []
    for i in STARTS.size():
        if old_age < STARTS[i] and STARTS[i] <= new_age:
            result.append(IDS[i])
    return result
