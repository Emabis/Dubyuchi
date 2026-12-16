extends RefCounted
## Pure operations. The Monday containing 0001-01-01 starts at serial day zero.
const D = preload("res://scripts/aging/civil_date.gd")
const MONTHS = ["January","February","March","April","May","June","July","August","September","October","November","December"]
const DAYS = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
const TYPES = ["international","national","history","seasonal","cultural","clan","religious","birthday","personal","school","work","medical","community"]

static func serial(day:Dictionary) -> int:
    var y := int(day.year)-1
    var n := y*365+floori(y/4.0)-floori(y/100.0)+floori(y/400.0)+int(day.day)-1
    for m in range(1,int(day.month)):
        n += D.days(day.year,m)
    return n

static func difference(a:Dictionary,b:Dictionary) -> Variant:
    if D.normalize(a).is_empty() or D.normalize(b).is_empty():
        return null
    return serial(b)-serial(a)

static func compare(a:Dictionary,b:Dictionary) -> Variant:
    var n = difference(a,b)
    return null if n == null else -signi(n)

static func weekday(day:Dictionary) -> int:
    if D.normalize(day).is_empty(): return -1
    return posmod(serial(day),7)

static func shift_month(day:Dictionary, offset:int) -> Dictionary:
    if D.normalize(day).is_empty() or absf(float(offset))>24*D.LIMIT: return {}
    var slot := int(day.year)*12+int(day.month)-1+offset
    var y := floori(slot/12.0)
    var m := posmod(slot,12)+1
    return D.normalize(D.make(y,m,mini(day.day,D.days(y,m))))

static func integer(n:Variant,low:int,high:int) -> bool:
    return (n is int or n is float) and n>=low and n<=high and int(n)==n

static func pair(p:Variant, year:=2000) -> bool:
    return p is Array and p.size()==2 and integer(p[0],1,12) and integer(p[1],1,D.days(year,p[0]))

static func rule_ok(r:Variant) -> bool:
    if not r is Dictionary: return false
    match r.get("type"):
        "once","annual": return true
        "fixed": return pair([r.get("month"),r.get("day")])
        "nth": return integer(r.get("ordinal"),1,5) and integer(r.get("month"),1,12) and integer(r.get("weekday"),0,6)
        "variable": return r.get("table") is String and not r.table.is_empty()
    return false

static func occurrence(rule:Dictionary,y:int,tables:Dictionary) -> Dictionary:
    if y < -D.LIMIT or y>D.LIMIT: return {}
    var m := int(rule.get("month",1))
    match rule.type:
        "fixed": return D.normalize(D.make(y,m,rule.day))
        "nth":
            var first := weekday(D.make(y,m,1))
            return D.normalize(D.make(y,m,1+posmod(int(rule.weekday)-first,7)+7*(int(rule.ordinal)-1)))
        "variable":
            var p = tables.get(rule.table,{}).get(str(y))
            if pair(p,y): return D.make(y,p[0],p[1])
    return {}

static func personal(raw:Variant,settings:Dictionary) -> Dictionary:
    if not raw is Dictionary: return {}
    var row:Dictionary = raw.duplicate(true)
    row.merge({"category":"personal","description":"","start_minute":null,"end_minute":null,
        "recurrence":{"type":"once"},"visibility":"private","status":"scheduled","source":"personal",
        "location":"","icon":"note","organizer":"","participants":[],"invitations":[],"effects":{},
        "nations":[],"regions":[],"cities":[],"clans":[],"religions":[],"household":"","kind":"reminder"})
    for key in ["id","name","owner","category","visibility","status","source","location","organizer","icon","description","household","kind"]:
        if not row.get(key) is String: return {}
    if row.id.strip_edges().is_empty() or row.name.strip_edges().is_empty() or row.owner.is_empty() or row.id.contains(":"): return {}
    if row.category not in TYPES or row.category=="birthday" or row.visibility not in ["private","household","invited","public"]: return {}
    if row.status not in ["scheduled","cancelled"] or not row.effects is Dictionary or not rule_ok(row.recurrence): return {}
    if not row.icon.is_valid_identifier(): return {}
    for key in ["nations","regions","cities","clans","religions","participants","invitations"]:
        if not row[key] is Array: return {}
        for token in row[key]:
            if not token is String or token.is_empty(): return {}
            if key in ["nations","clans"] and token not in settings[key]: return {}
    row.start = D.normalize(row.get("start"))
    row.end = D.normalize(row.get("end",row.start))
    if row.start.is_empty() or row.end.is_empty() or D.key(row.start)>D.key(row.end): return {}
    if row.recurrence.type!="once" and serial(row.end)-serial(row.start)>=365: return {}
    for key in ["start_minute","end_minute"]:
        if row[key]!=null and not integer(row[key],0,1439): return {}
    if row.start==row.end and row.start_minute!=null and row.end_minute!=null and row.start_minute>=row.end_minute: return {}
    return row

static func applies(row:Dictionary,ctx:Dictionary) -> bool:
    for key in ["nation","region","city","clan","religion"]:
        var targets = row.get("cities" if key=="city" else key+"s",[])
        if not targets.is_empty() and ctx.get(key,"") not in targets: return false
    var who:String = ctx.get("id","")
    if row.get("visibility","public")=="public" or (who!="" and who==row.get("owner")): return true
    if row.visibility=="private": return false
    if who in row.participants or who in row.invitations: return true
    return row.visibility=="household" and row.household!="" and row.household==ctx.get("household")

static func scheduled(row:Dictionary,d:Dictionary,settings:Dictionary) -> Dictionary:
    if row.status=="cancelled" or D.key(d)<D.key(row.start): return {}
    var rule:Dictionary=row.recurrence
    var span:=serial(row.end)-serial(row.start)
    for y in [d.year,d.year-1]:
        var a:Dictionary
        match rule.type:
            "once": a=row.start
            "annual": a=D.normalize(D.make(y,row.start.month,row.start.day))
            _: a=occurrence(rule,y,settings.tables)
        if not a.is_empty() and D.key(a)>=D.key(row.start) and D.key(a)<=D.key(d) and serial(d)-serial(a)<=span:
            var result:=row.duplicate(true)
            result.start=a
            result.end=D.after_days(a,span)
            if result.end.is_empty(): return {}
            result.uid="scheduled:"+row.id+":"+str(D.key(a))
            return result
        if rule.type=="once": break
    return {}
