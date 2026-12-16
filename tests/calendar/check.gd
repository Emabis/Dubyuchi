extends SceneTree
const Calendar = preload("res://scripts/calendar/world_calendar.gd")
const Record = preload("res://scripts/data/character_data.gd")
const D = Calendar.Dates
const R = Calendar.Rules
var total:=0
var failures:=0
var c:=Calendar.new()
var history:Array=[]
func _initialize(): run.call_deferred()
func test(ok:bool,name:String):
    total+=1
    if not ok:
        failures+=1
        push_error(name)
func ids(d:Dictionary,ctx:Dictionary={}) -> Array:
    return c.events_on(d,ctx).map(func(x):return x.id)
func who(id:String,y:int,home:String):
    var p:=Record.new()
    p.character_id=id
    p.name=id
    p.household_id=home
    p.birthday=D.make(y,10,31)
    test(c.bind(p),"bind "+id)
    return p
func run():
    test(c.restore({"date":D.make(2026,10,30)}),"start")
    test(c.annual.size()==38 and c.settings.nations.size()==9 and c.settings.clans.size()==13,"records")
    for y in [1900,2000,2024,2025,2100]:
        var months:=[31,29 if y in [2000,2024] else 28,31,30,31,30,31,31,30,31,30,31]
        for i in 12:
            test(D.days(y,i+1)==months[i],"month length")
            test(D.normalize(D.make(y,i+1,months[i]+1)).is_empty(),"invalid date")
        test(R.difference(D.make(y,1,1),D.make(y+1,1,1))==337+months[1],"year length")
    test(R.weekday(D.make(2000,1,1))==5 and R.weekday(D.make(2026,6,1))==0,"weekday")
    test(R.compare(D.make(0,12,31),D.make(1,1,1))==-1 and R.difference(D.make(-1,1,1),D.make(1,1,1))==731,"epoch")
    test(R.shift_month(D.make(2024,1,31),1)==D.make(2024,2,29),"month clamp")
    for d in [D.make(2026,4,6),D.make(2026,5,10),D.make(2026,6,21),D.make(2026,8,3),D.make(2026,9,7)]:
        test(["spring_bank","mother","father","summer_bank","labor"][ [4,5,6,8,9].find(d.month)] in ids(d),"weekday holiday")
    test(ids(D.make(2026,8,3))==["summer_bank","august_3"],"same day holidays")
    test(c.configure({"tables":{"easter":{"2026":[4,5]}}}) and "easter" in ids(D.make(2026,4,5)) and "easter" not in ids(D.make(2027,4,5)),"variable table")
    test(not c.configure({"tables":{"easter":{"2026":[2,29]}}}),"invalid table")
    var found:={}
    for m in range(1,13):
        for day in range(1,D.days(2026,m)+1):
            for e in c.events_on(D.make(2026,m,day)):
                test(not found.has(e.id) and e.description.length()>20,"unique "+e.id)
                found[e.id]=true
    test(found.size()==38,"resolved full year with test fixture")
    for level in ["pre_k","elementary","middle","high"]:
        test(c.school_on(D.make(2026,8,15),level)[0].link=="knowledge" and ids(D.make(2026,8,15))==["knowledge"],"one opening")
        var closures=c.effects_on(D.make(2026,11,20),{"level":level})
        test(closures[0].effects.has("schools")==(level=="elementary"),"level-specific")
    for d in [D.make(2026,3,20),D.make(2026,6,21),D.make(2026,9,23),D.make(2026,12,4)]:
        var fx=c.effects_on(d)[0].effects
        test(fx.schools=="closed" and fx.food_stalls=="open" and fx.shops==("most closed" if d.month==9 else "closed"),"festival effects")
        test(fx.has("workplaces")==(d.month!=12),"no invented closures")
    var data={"self":who("self",2006,"a"),"other":who("other",2013,"b"),"family":who("family",2025,"a")}
    c.observe(data,"self")
    var d:=D.make(2026,10,31)
    var signals:=[]
    c.personal_registered.connect(func(e): signals.append("add:"+e.id))
    c.personal_modified.connect(func(e): signals.append("edit:"+e.id))
    c.personal_cancelled.connect(func(e): signals.append("cancel:"+e.id))
    var id:=c.register_event({"id":"a","name":"Test","start":d,"kind":"wedding","icon":"rings"})
    test(id=="a" and not c.register_event({"id":"a","start":d,"name":"duplicate"}),"unique ID")
    test(ids(d)==["halloween","spirits","birth:self","birth:family","a"],"birthday scope and all events")
    test(id not in ids(d,{"id":"other"}),"private")
    test(c.update_event(id,{"visibility":"invited","invitations":["other"]}) and id in ids(d,{"id":"other"}),"invite")
    test(c.cancel_event(id) and not c.cancel_event(id) and id not in ids(d) and signals==["add:a","edit:a","cancel:a"],"lifecycle")
    var local:=c.register_event({"name":"Test local","start":d,"visibility":"public","clans":["elf"],"nations":["hupt"],"regions":["x"],"cities":["y"],"religions":["z"]})
    var view:={"id":"other","clan":"elf","nation":"hupt","region":"x","city":"y","religion":"z"}
    test(local!="" and local in ids(d,view),"applicability")
    for key in ["clan","nation","region","city","religion"]:
        var missing:=view.duplicate()
        missing.erase(key)
        test(local not in ids(d,missing),"scope "+key)
    test(c.register_event({"name":"bad","start":D.make(2025,2,29)})=="" and c.register_event({"name":"bad","start":d,"start_minute":700,"end_minute":10})=="","validation")
    var multi:=c.register_event({"name":"visit","start":D.make(2026,12,30),"end":D.make(2027,1,2),"recurrence":{"type":"annual"},"visibility":"household"})
    test(multi in ids(D.make(2031,1,1),{"id":"family","household":"a"}) and multi not in ids(D.make(2027,1,3)),"year span")
    var alarm:=c.register_event({"name":"appointment","start":d,"start_minute":5,"end_minute":15,"category":"medical"})
    c.event_started.connect(func(e):history.append("+"+e.id))
    c.event_ended.connect(func(e):history.append("-"+e.id))
    c.new_day.connect(func(_x,n):history.append("day"+str(n)))
    c.new_month.connect(func(_x,n):history.append("month"+str(n)))
    c.new_week.connect(func(_x,n):history.append("week"+str(n)))
    c.new_year.connect(func(_x,n):history.append("year"+str(n)))
    c.season_changed.connect(func(_x,n):history.append(n))
    test(c.advance_minutes(959,data) and c.minute==1439 and c.advance_minutes(1,data) and c.minute==0 and c.current_date==d,"midnight")
    test(data.self.life_stage=="adult" and data.other.life_stage=="teen" and data.family.life_stage=="infant","NPC and birthday")
    test(history.count("+halloween")==1 and history.count("+spirits")==1 and history.count("day1")==1,"midnight events")
    test(c.advance_minutes(5,data) and c.advance_minutes(10,data) and history.has("+"+alarm) and history.has("-"+alarm),"timed events")
    test(c.advance_to(D.make(2027,1,1),data) and "+christmas" not in history and history.has("Winter") and history.has("month3") and history.has("year1") and history.has("week9"),"skip dispatch")
    var n:=history.size()
    var saved:Dictionary=JSON.parse_string(JSON.stringify(c.snapshot()))
    test(c.restore(saved) and c.minute==15 and c.get_event("a").status=="cancelled" and c.get_event(alarm).name=="appointment" and history.size()==n,"restore silence")
    saved.calendar.minute=1440
    test(not c.restore(saved) and c.minute==15,"refuse invalid clock")
    test(c.advance_months(1,data) and c.advance_years(3,data) and c.current_date==D.make(2030,2,1),"month + year")
    var reg=root.get_node("CharacterRegistry")
    reg.persistence_path="user://v37_clock_trial.json"
    reg.characters={}
    reg.households={}
    reg.manual_slot={}
    reg.current_player_id=""
    var world=reg.world_calendar
    test(world==reg.age_system and world.configure({"start_date":d}),"single authority")
    var player=root.get_node("GlobalData").start_new_life(472)
    test(player.birthday==d and world.current_date==d,"configured start")
    var key=world.register_event({"name":"save me","start":d})
    # The public build has no Bedroom. Exercise the on-disk registry and its manual-save decoder.
    var tm=root.get_node("TimeManager")
    test(tm.advance_minutes(45,false) and reg.save_to_disk(),"save public registry")
    var frozen=reg.registry_snapshot()
    test(world.cancel_event(key) and tm.midnight(false) and tm.current_date==D.make(2026,11,1),"mutate memory")
    test(reg.load_from_disk() and world.minute==525 and world.current_date==d and world.get_event(key).status=="scheduled","restore clock and event")
    var decoded_slot=reg.gameplay_persistence._decode_registry(frozen)
    test(not decoded_slot.is_empty() and decoded_slot.clock.calendar.minute==525,"checkpoint data")
    test(world.cancel_event(key) and reg.save_to_disk() and reg.load_from_disk() and world.get_event(key).status=="cancelled","disk restore cancellation")
    var v36=reg.registry_snapshot()
    v36.world_clock.erase("calendar")
    var decoded=reg.gameplay_persistence._decode_registry(v36)
    test(not decoded.is_empty() and decoded.clock.date==d,"undated calendar fields in v36")
    var leap=Calendar.new()
    var fixture=Record.new()
    fixture.character_id="known"
    fixture.name="Casey"
    fixture.birthday=D.make(2024,2,29)
    var leappeople={"known":fixture}
    test(leap.restore({"date":D.make(2025,2,27),"leap_policy":"mar_01"}) and leap.bind(fixture),"leap fixture")
    leap.observe(leappeople,"known")
    test(leap.events_on(D.make(2025,2,28)).is_empty() and leap.events_on(D.make(2025,3,1))[0].turning==1,"March birthday")
    test(leap.advance_days(2,leappeople) and fixture.life_stage=="infant","March age transition")
    test(leap.year_length(2100)==365 and leap.month_length(2000,2)==29 and leap.is_leap_year(2400),"lengths")
    test(leap.register_event({"id":"spirits","name":"Collision","start":d})=="","reserve annual IDs")
    test(not leap.configure({"event_overrides":{"dragon":{"clans":["missing"]}}}),"reject unknown grouping")
    test(leap.configure({"event_overrides":{"dragon":{"recurrence":{"type":"fixed","month":8,"day":18},"provisional":false}}}),"move provisional date")
    test(leap.events_on(D.make(2026,8,17)).is_empty() and leap.events_on(D.make(2026,8,18))[0].id=="dragon","date override")
    var opt={"nation_effects":{"hupt":{"winter":{"schools":"closed","shops":"reduced hours"}}}}
    test(leap.configure(opt),"nation test overlay")
    var win=D.make(2026,12,4)
    test(leap.effects_on(win,{"nation":"hupt"})[0].authority=="nation" and leap.effects_on(win,{"nation":"neri"})[0].effects.shops=="closed","nation effect isolation")
    var family=leap.register_event({"name":"Old title","start":d,"end":D.make(2026,11,2)})
    test(leap.update_event(family,{"name":"Reunion","location":"Park"}),"edit event")
    var loaded=Calendar.new()
    test(loaded.restore(JSON.parse_string(JSON.stringify(leap.snapshot()))) and loaded.get_event(family).name=="Reunion" and loaded.get_event(family).location=="Park","persist edit")
    test(loaded.effects_on(win,{"nation":"hupt"})[0].effects.shops=="reduced hours","override persists")
    test(loaded.events_on(D.make(2026,11,2),{"id":"known"}).size()==1 and loaded.events_on(D.make(2026,11,3),{"id":"known"}).is_empty(),"end date inclusive")
    print("CALENDAR ",total-failures,"/",total," passed")
    quit(int(failures>0))
