extends "res://scripts/aging/age_system.gd"
## The registry owns one instance. The inherited date is the only world date.
const Rules = preload("res://scripts/calendar/rules.gd")
const ROOT = "res://data/calendar/"
signal new_day(date:Dictionary, elapsed_days:int)
signal new_week(date:Dictionary, count:int)
signal new_month(date:Dictionary, count:int)
signal new_year(date:Dictionary, count:int)
signal season_changed(previous:String, current:String)
signal event_started(event:Dictionary)
signal event_ended(event:Dictionary)
signal personal_registered(event:Dictionary)
signal personal_modified(event:Dictionary)
signal personal_cancelled(event:Dictionary)
signal time_changed(minute:int)
signal schedule_refreshed
var defaults:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"settings.json"))
var annual:Array = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"annual.json"))
var academic:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"academic.json"))
var settings:Dictionary = defaults.duplicate(true)
var _events:Dictionary={}
var _minute:int=int(defaults.minute)
var minute:int:
    get: return _minute
var _prior_minute:int = -1
var _people:Dictionary={}
var _viewer:String=""
var _sequence:int=0
var context_overrides:Dictionary={}

func _init():
    date_changed.connect(_on_date)

func observe(records:Dictionary,viewer:String) -> void:
    _people=records
    _viewer=viewer
    schedule_refreshed.emit()

func context() -> Dictionary:
    var ctx:Dictionary={"id":_viewer,"known":[]}
    var p = _people.get(_viewer)
    if p:
        ctx.merge({"household":p.household_id,"nation":p.nation_id,"city":p.city_id,"region":p.metadata.get("region_id",""),
            "clan":p.metadata.get("clan_id",""),"religion":p.metadata.get("religion_id",""),"level":p.metadata.get("school_level","")})
        ctx.known.append_array(p.parent_ids)
        ctx.known.append_array(p.sibling_ids)
        for k in ["known_ids","relative_ids","friend_ids","partner_ids"]:
            if p.metadata.get(k) is Array: ctx.known.append_array(p.metadata[k])
    ctx.merge(context_overrides,true)
    return ctx

func season_for(d:Dictionary) -> String:
    var md:=int(d.month)*100+int(d.day)
    var latest:=-10000
    var name:=""
    for s in settings.season_starts:
        var p:Array=settings.season_starts[s]
        var start:=int(p[0])*100+int(p[1])
        if start>md: start-=1300
        if start>latest:
            latest=start
            name=s
    return name

func today() -> Dictionary:
    var info:=current_date
    info.merge({"weekday":Rules.DAYS[Rules.weekday(info)],"weekday_index":Rules.weekday(info),
        "season":season_for(info),"month_days":Dates.days(info.year,info.month),"leap":Dates.leap(info.year),
        "year_days":366 if Dates.leap(info.year) else 365,"hour":floori(minute/60.0),"minute":minute%60})
    return info

# Public readers never need to retain a mutable clock dictionary.
func month_length(y:int,m:int) -> int: return Dates.days(y,m)
func year_length(y:int) -> int: return 366 if Dates.leap(y) else 365
func is_leap_year(y:int) -> bool: return Dates.leap(y)
func _has_definition(id:String) -> bool:
    return annual.any(func(e):return e.id==id)
func _valid_settings(value:Variant) -> bool:
    if not value is Dictionary: return false
    for k in defaults:
        if not value.has(k): return false
    for k in ["season_starts","tables","event_overrides","nation_effects","start_date"]:
        if not value[k] is Dictionary: return false
    if value.clans!=defaults.clans or value.nations!=defaults.nations or not value.filters is Array: return false
    for f in value.filters:
        if not f is String:return false
    if not value.pause_on_open is bool or not value.daily_turn is bool or not Rules.integer(value.minute,0,1439): return false
    if not value.start_date.is_empty() and Dates.normalize(value.start_date).is_empty(): return false
    var seen:=[]
    if value.season_starts.size()!=4: return false
    for key in defaults.season_starts:
        var pair=value.season_starts.get(key)
        if not Rules.pair(pair,2001) or int(pair[0])*100+int(pair[1]) in seen: return false
        seen.append(int(pair[0])*100+int(pair[1]))
    for table in value.tables.values():
        if not table is Dictionary: return false
        for y in table:
            if not y is String or not y.is_valid_int() or not Rules.pair(table[y],int(y)): return false
    for id in value.event_overrides:
        var patch=value.event_overrides[id]
        if not id is String or not _has_definition(id) or not patch is Dictionary: return false
        for key in patch:
            if key=="recurrence":
                if not Rules.rule_ok(patch[key]) or patch[key].type in ["once","annual"]: return false
            elif key=="name":
                if not patch[key] is String or patch[key].is_empty(): return false
            elif key=="provisional":
                if not patch[key] is bool: return false
            elif key in ["nations","regions","cities","clans","religions"]:
                if not patch[key] is Array: return false
                for token in patch[key]:
                    if not token is String or token.is_empty(): return false
                    if key in ["clans","nations"] and token not in defaults[key]: return false
            else: return false
    for nation in value.nation_effects:
        if nation not in defaults.nations or not value.nation_effects[nation] is Dictionary: return false
        for id in value.nation_effects[nation]:
            if not id is String or not _has_definition(id) or not value.nation_effects[nation][id] is Dictionary: return false
    return true

func configure(patch:Dictionary) -> bool:
    var updated:=settings.duplicate(true)
    updated.merge(patch.duplicate(true),true)
    if not _valid_settings(updated): return false
    settings=updated
    schedule_refreshed.emit()
    return true

func snapshot() -> Dictionary:
    var result:=super.snapshot()
    result.calendar={"version":1,"minute":minute,"settings":settings.duplicate(true),
        "events":_events.duplicate(true),"sequence":_sequence}
    return result

func restore(raw:Dictionary) -> bool:
    if _updating or Dates.normalize(raw.get("date")).is_empty() or raw.get("leap_policy",Dates.DEFAULT_POLICY) not in Dates.POLICIES: return false
    var data=raw.get("calendar",{"version":1,"minute":defaults.minute,"settings":defaults,"events":{},"sequence":0})
    if not data is Dictionary or data.get("version")!=1 or not Rules.integer(data.get("minute"),0,1439) or not Rules.integer(data.get("sequence"),0,2147483647): return false
    if not _valid_settings(data.get("settings")) or not data.get("events") is Dictionary: return false
    var restored:={}
    for id in data.events:
        var e:=Rules.personal(data.events[id],data.settings)
        if e.is_empty() or e.id!=id or _has_definition(id): return false
        restored[id]=e
    _events=restored
    _sequence=int(data.sequence)
    _minute=int(data.minute)
    settings=data.settings.duplicate(true)
    return super.restore(raw)

func register_event(fields:Dictionary) -> String:
    var input:=fields.duplicate(true)
    if not input.has("id"):
        while true:
            _sequence+=1
            input.id="entry_"+str(_sequence)
            if not _events.has(input.id): break
    if not input.has("owner"): input.owner=_viewer
    if input.get("visibility")=="household" and not input.has("household"):
        var owner=_people.get(input.owner)
        if owner: input.household=owner.household_id
    var e:=Rules.personal(input,settings)
    if e.is_empty() or _has_definition(e.id) or _events.has(e.id) or e.status!="scheduled": return ""
    _events[e.id]=e
    personal_registered.emit(e.duplicate(true))
    schedule_refreshed.emit()
    return e.id

func get_event(id:String) -> Dictionary:
    return _events.get(id,{}).duplicate(true)

func update_event(id:String,changes:Dictionary) -> bool:
    var e:=get_event(id)
    if e.is_empty() or e.status=="cancelled" or changes.has("id") or changes.has("status"): return false
    e.merge(changes,true)
    e=Rules.personal(e,settings)
    if e.is_empty(): return false
    _events[id]=e
    personal_modified.emit(e.duplicate(true))
    schedule_refreshed.emit()
    return true

func cancel_event(id:String) -> bool:
    if not _events.has(id) or _events[id].status=="cancelled": return false
    _events[id].status="cancelled"
    personal_cancelled.emit(get_event(id))
    schedule_refreshed.emit()
    return true

func _known(p:Resource,ctx:Dictionary) -> bool:
    var who:String=ctx.get("id","")
    return p.character_id==who or (p.household_id!="" and p.household_id==ctx.get("household")) or p.character_id in ctx.get("known",[]) or (who!="" and (who in p.parent_ids or who in p.sibling_ids))

func events_on(raw:Dictionary,view:Dictionary={}) -> Array:
    var d:=Dates.normalize(raw)
    if d.is_empty(): return []
    var ctx:=context() if view.is_empty() else view
    var out:=[]
    for item in annual:
        var definition:Dictionary=item
        if settings.event_overrides.has(item.id):
            definition=item.duplicate(true)
            definition.merge(settings.event_overrides[item.id],true)
        if Rules.occurrence(definition.recurrence,d.year,settings.tables)!=d or not Rules.applies(definition,ctx): continue
        var e:=definition.duplicate(true)
        e.merge({"start":d,"end":d,"uid":"annual:"+e.id+":"+str(d.year),"visibility":"public","status":"scheduled"})
        var overrides=settings.nation_effects.get(ctx.get("nation",""),{})
        e["effect_authority"]="nation" if overrides.has(e.id) else "source"
        if overrides.has(e.id): e.effects=overrides[e.id].duplicate(true)
        out.append(e)
    for p in _people.values():
        if not _known(p,ctx): continue
        var b:Dictionary=p.birthday
        if d.year<=b.year or Dates.anniversary(b,d.year,rules_for(p).leap_policy)!=d: continue
        var turning:int=d.year-b.year
        out.append({"id":"birth:"+p.character_id,"uid":"birth:"+p.character_id+":"+str(d.year),
            "name":p.name,"description":p.name+" turns "+str(turning)+".","dob":b,"turning":turning,
            "stage":Stages.stage(turning),"character_id":p.character_id,"icon":"cake","category":"birthday",
            "source":"CharacterData","start":d,"end":d,"participants":[p.character_id]})
    for item in _events.values():
        if Rules.applies(item,ctx):
            var event:=Rules.scheduled(item,d,settings)
            if not event.is_empty(): out.append(event)
    return out

func effects_on(date:Dictionary,ctx:Dictionary={}) -> Array:
    var results:=[]
    var view:=context() if ctx.is_empty() else ctx
    for e in events_on(date,view):
        var effects:Dictionary=e.get("effects",{}).duplicate(true)
        if effects.is_empty(): continue
        var levels:Dictionary=effects.get("school_levels",{})
        if levels.has(view.get("level","")): effects.schools=levels[view.level]
        results.append({"id":e.id,"scope":e.get("scope","unspecified"),"effects":effects,
            "authority":e.get("effect_authority","scheduled")})
    return results

func school_on(d:Dictionary,level:String) -> Array:
    var found:=[]
    if Dates.normalize(d).is_empty(): return found
    for entry in academic.levels.get(level,[]):
        if entry.date[0]==d.month and entry.date[1]==d.day:
            found.append(entry.duplicate(true))
    return found

func _active(d:Dictionary,t:int) -> Dictionary:
    var result:={}
    for e in events_on(d):
        if e.start==d and e.get("start_minute")!=null and t<e.start_minute: continue
        if e.end==d and e.get("end_minute")!=null and t>=e.end_minute: continue
        result[e.uid]=e
    return result

func _dispatch(before:Dictionary,after:Dictionary):
    for id in before:
        if not after.has(id): event_ended.emit(before[id])
    for id in after:
        if not before.has(id): event_started.emit(after[id])

func _on_date(a:Dictionary,b:Dictionary):
    var old:=_active(a,_prior_minute if _prior_minute>=0 else minute)
    var now:=_active(b,minute)
    var weeks:=floori(Rules.serial(b)/7.0)-floori(Rules.serial(a)/7.0)
    var months:int=(b.year-a.year)*12+b.month-a.month
    new_day.emit(b.duplicate(),Rules.serial(b)-Rules.serial(a))
    if weeks: new_week.emit(b.duplicate(),weeks)
    if months: new_month.emit(b.duplicate(),months)
    if b.year!=a.year: new_year.emit(b.duplicate(),b.year-a.year)
    if season_for(a)!=season_for(b): season_changed.emit(season_for(a),season_for(b))
    _dispatch(old,now)

func advance_months(n:int,people:Dictionary) -> bool:
    return n>=0 and advance_to(Rules.shift_month(current_date,n),people)

func advance_years(n:int,people:Dictionary) -> bool:
    return n>=0 and n<=2*Dates.LIMIT and advance_to(Dates.anniversary(current_date,current_date.year+n,leap_policy),people)

func advance_minutes(delta:int,people:Dictionary) -> bool:
    if delta<0 or delta>2*Dates.LIMIT*366*1440 or _updating or _prior_minute!=-1: return false
    if delta==0: return true
    var target:=Dates.after_days(current_date,floori((minute+delta)/1440.0))
    if target.is_empty(): return false
    _prior_minute=minute
    _minute=(minute+delta)%1440
    if target==current_date:
        _dispatch(_active(target,_prior_minute),_active(target,minute))
    elif not advance_to(target,people):
        _minute=_prior_minute
        _prior_minute=-1
        return false
    time_changed.emit(minute)
    _prior_minute=-1
    return true
