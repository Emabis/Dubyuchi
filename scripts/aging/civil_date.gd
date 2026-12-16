extends RefCounted
## Gregorian month rules with the original signed Dubyuchi year axis.
## Year zero, and years before the player's birth, are legitimate game years.
const POLICIES := ["feb_28", "mar_01"]
const DEFAULT_POLICY := "feb_28"
const MONTH_LENGTHS := [31,28,31,30,31,30,31,31,30,31,30,31]
const LIMIT := 999999

static func make(y: int, m: int, d: int) -> Dictionary:
    return {"year":y, "month":m, "day":d}

static func leap(y: int) -> bool:
    return y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)

static func days(y: int, m: int) -> int:
    if m < 1 or m > 12:
        return 0
    return 29 if m == 2 and leap(y) else MONTH_LENGTHS[m - 1]

static func normalize(raw: Variant) -> Dictionary:
    if not raw is Dictionary:
        return {}
    for key in ["year","month","day"]:
        var value: Variant = raw.get(key)
        if not (value is int or value is float) or not is_finite(float(value)) or absf(float(value)) > LIMIT or int(value) != value:
            return {}
    var result := make(int(raw.year),int(raw.month),int(raw.day))
    return result if result.day >= 1 and result.day <= days(result.year,result.month) else {}

static func key(date: Dictionary) -> int:
    return date.year * 10000 + date.month * 100 + date.day

static func anniversary(birth: Dictionary, year: int, policy: String) -> Dictionary:
    if birth.month == 2 and birth.day == 29 and not leap(year):
        return make(year,3,1) if policy == "mar_01" else make(year,2,28)
    return make(year,birth.month,birth.day)

static func completed(birth: Dictionary, today: Dictionary, policy: String) -> int:
    var years: int = today.year - birth.year
    if key(today) < key(anniversary(birth,today.year,policy)):
        years -= 1
    return maxi(0,years)

static func after_days(start: Dictionary, delta: int) -> Dictionary:
    var d := normalize(start)
    if d.is_empty() or delta < 0 or delta > 2 * LIMIT * 366:
        return {}
    # A 400-year block is always exactly 146097 days, including year zero.
    @warning_ignore("integer_division")
    d.year += 400 * (delta / 146097)
    delta %= 146097
    while delta > 0:
        var remaining: int = days(d.year,d.month) - d.day
        if delta <= remaining:
            d.day += delta
            break
        delta -= remaining + 1
        d.day = 1
        d.month += 1
        if d.month > 12:
            d.year += 1
            d.month = 1
    return normalize(d)
