extends Control
## Standalone F6 preview. Holds a local world so no interaction affects a real save.
const Lab=preload("res://scripts/calendar/review_data.gd")
const D=Lab.Clock.Dates
const R=Lab.Clock.Rules
const REVIEW="res://docs/Dubyuchi-WorldCalendar-UI-Review.html"
const GROUPS=["Public holidays","Festivals","Birthdays","Personal events","School","Work","Appointments","History"]
const BUTTONS={"prev":[100,39],"next":[241,39],"year_prev":[286,39],"year_next":[395,39],"now":[442,39],"filters":[504,39],"close":[585,39]}
const PAGE=Rect2(12,61,55,44)
const GRID=Rect2(99,94,336,204)
const TICK=0.034
var lab=Lab.new()
var clock=lab.clock
var metrics=JSON.parse_string(FileAccess.get_file_as_string(Lab.Clock.ROOT+"type.json"))
var images:Dictionary={}
var selected:Dictionary
var entries:Dictionary={}
var state:="closed"
var frame:=0
var elapsed:=0.0
var daily:=0
var detail:=-1
var filters:=false
var scroll:=0
var scroll_limit:=0
var running:=false
var speed:=1
var timer:=0.0
var hover:=0
var ops:Array=[]

func _ready():
    $BackToMenu.pressed.connect(_back_to_menu)
    selected=clock.current_date
    if not load_art():
        push_error("Missing calendar preview artwork. Restore the offline HTML in docs.")
        var message=Label.new()
        message.text="Missing calendar artwork. Restore "+REVIEW
        add_child(message)
        set_process(false)
        set_process_input(false)
        return
    clock.time_changed.connect(func(_m):queue_redraw())
    clock.date_changed.connect(_day)
    clock.schedule_refreshed.connect(rebuild)
    clock.clock_restored.connect(func(d):pick(d))
    rebuild()

# Read only the JSON block. The review does not evaluate HTML or JavaScript.
func load_art() -> bool:
    var page=FileAccess.get_file_as_string(REVIEW)
    var marker='<script id="calendar-pngs" type="application/json">'
    var start=page.find(marker)
    if start<0:return false
    start+=marker.length()
    var finish=page.find("</script>",start)
    if finish<0:return false
    var art=JSON.parse_string(page.substr(start,finish-start))
    if not art is Dictionary:return false
    const PREFIX="data:image/png;base64,"
    for key in art:
        if not art[key] is String or not art[key].begins_with(PREFIX):return false
        var image=Image.new()
        if image.load_png_from_buffer(Marshalls.base64_to_raw(art[key].trim_prefix(PREFIX)))!=OK:return false
        images[key]=ImageTexture.create_from_image(image)
    return images.has("book/letters") and images.has("icons/note")

# The three fixtures start with the portraits in the review. A renderer can supply a refreshed crop.
func set_portrait(id:String,image:Image):
    if not lab.people.has(id):return
    if image and not image.is_empty():images["sample/"+id]=ImageTexture.create_from_image(image)
    else:images.erase("sample/"+id)
    queue_redraw()

func _day(old:Dictionary,d:Dictionary):
    if state=="closed" and clock.settings.daily_turn: daily=1
    if selected==old or state=="closed": pick(d)
    else: rebuild()

func tex(key:String):
    return images.get(key,images.get("icons/note"))

func put(key:String,x:int,y:int,w:int=0,h:int=0):
    var t=tex(key)
    if not t:return
    ops.append([key,x,y,w if w else t.get_width(),h if h else t.get_height()])

func clean(s:String) -> String:
    return s.replace("’","'").replace("—","-").replace("•","-").replace("·","-").replace("–","-").replace("\n"," ")

func width(s:String) -> int:
    var n=0
    for ch in clean(s):n+=int(metrics.get(ch,5))+1
    return maxi(0,n-1)

func text(s:String,x:int,y:int,color:=0,scale_px:=1,center:=false):
    if center:x-=floori(width(s)*scale_px/2.0)
    for ch in clean(s):
        var w=int(metrics.get(ch,5))
        if ch!=" ":ops.append(["book/letters",x,y,w*scale_px,9*scale_px,(ch.unicode_at(0)-32)*6 if ch in metrics else 31*6,color*9,w,9])
        x+=(w+1)*scale_px

func lines_for(s:String,w:int) -> Array:
    var out=[]
    var part=""
    for word in clean(s).split(" ",false):
        if width(part+" "+word)>w and part!="":
            out.append(part)
            part=""
        if part!="":part+=" "
        for ch in word:
            if width(part+ch)>w:
                out.append(part)
                part=""
            part+=ch
    if part!="":out.append(part)
    return out

func label(t:int):return "%02d:%02d"%[t/60,t%60]
func draw_pad():
    var d=clock.today()
    var i=frame if daily==0 else mini(daily,8-daily)
    put("hud/back",8,46)
    put("hud/turn_00",8,33)
    for j in [0,1]:
        if j==1:
            if i==0:break
            put("hud/turn_%02d"%i,8,33)
        var tone=5 if i>0 and j==0 else 2
        if j==0 or i<=3:text(d.weekday.to_upper(),40,64,tone,1,true)
        if j==0 or i<=1:text(str(d.day),40,73,5 if i>0 and j==0 else 0,3,true)
        if j==0:text(R.MONTHS[d.month-1].to_upper(),40,96,tone,1,true)
    put("hud/header",8,46)
    text(str(d.year),40,50,1,1,true)
    put("hud/binding",8,42)
    put("hud/clock",8,112)
    text(label(clock.minute),40,118,4,1,true)

func group(e):
    return {"seasonal":1,"clan":1,"cultural":1,"birthday":2,"personal":3,"school":4,"work":5,"medical":6,"history":7}.get(e.category,0)
func rebuild():
    entries.clear()
    for day in range(1,D.days(selected.year,selected.month)+1):
        entries[day]=clock.events_on(D.make(selected.year,selected.month,day)).filter(func(e):return GROUPS[group(e)] not in clock.settings.filters)
    detail=-1
    scroll=0
    queue_redraw()
func pick(d:Dictionary):
    if d.is_empty():return
    selected=d.duplicate()
    filters=false
    rebuild()
func shift(n:int):pick(R.shift_month(selected,n))
func symbol(e,x:int,y:int,size:int=16):
    var k="sample/"+str(e.get("character_id",""))
    put(k if images.has(k) else "icons/"+e.icon,x,y,size,size)
func draw_month():
    put("book/frame",82,27)
    put("book/clips",82,20)
    for key in BUTTONS:
        put("book/"+key.trim_prefix("year_"),BUTTONS[key][0],39)
    text(R.MONTHS[selected.month-1],181,41,1,2,true)
    text(str(selected.year),351,41 if str(selected.year).length()<=6 else 45,1,2 if str(selected.year).length()<=6 else 1,true)
    text("Today",466,45,0,1,true)
    text("Filters",534,45,0,1,true)
    put("book/rule",98,74)
    for k in 7:text(R.DAYS[k].left(3).to_upper(),123+48*k,80,3 if k>=5 else 0,1,true)
    var start=R.weekday(D.make(selected.year,selected.month,1))
    for k in 42:
        var day=k-start+1
        var x=99+k%7*48
        var y=94+k/7*34
        if not entries.has(day):
            put("book/void",x,y)
            continue
        var now=selected.year==clock.current_date.year and selected.month==clock.current_date.month and day==clock.current_date.day
        put("book/"+("selected" if selected.day==day else ("hover" if hover==day else ("weekend" if k%7>=5 else "cell"))),x,y)
        if now:put("book/today",x+3,y+3)
        text(str(day),x+12,y+5,1 if now else (3 if k%7>=5 else 0),1,true)
        var events=entries[day]
        for a in mini(2,events.size()):symbol(events[a],x+27-a*20,y+14,18)
        if events.size()>2:text("+"+str(events.size()-2),x+34,y+5,3,1,true)
    put("book/today",99,303)
    text("Today",122,305)
    put("book/selected",171,303,17,11)
    text("Selected",193,305)
    text("+2 More events",288,305,5)
    draw_detail()
func draw_detail():
    put("book/detail",448,74)
    var list=entries[selected.day]
    var cap=R.DAYS[R.weekday(selected)].left(3)+", "+R.MONTHS[selected.month-1].left(3)+" "+str(selected.day)
    text("Show events" if filters else cap,531,83,1,1,true)
    scroll_limit=0
    if filters:
        for i in GROUPS.size():
            var y=110+i*20
            text("x" if GROUPS[i] not in clock.settings.filters else "-",465,y,3)
            text(GROUPS[i],480,y)
        text("Return to date",531,277,2,1,true)
    elif detail>=0 and detail<list.size():
        var e=list[detail]
        var lines=lines_for(e.name,117)
        symbol(e,457,108,20)
        for i in lines.size():text(lines[i],481,108+i*10,2)
        var top=113+maxi(2,lines.size())*10
        var info=lines_for(e.description,146)
        if e.id=="august_3":info.push_front("Official name pending")
        if e.get("provisional"):info.push_front("Provisional date")
        if e.get("start_minute")!=null:info.push_front(label(e.start_minute)+" "+e.get("location",""))
        elif e.get("location","")!="":info.push_front(e.location)
        if e.category=="birthday":info.push_front("Birthday - "+e.stage.capitalize())
        if e.get("source")=="personal":
            for id in e.participants:
                if lab.people.has(id):info.append(lab.people[id].name)
        for k in e.get("effects",{}):
            var v=e.effects[k]
            if v is Dictionary:
                for sub in v:
                    info.append_array(lines_for(sub.capitalize()+" school: "+str(v[sub]),146))
            else:
                info.append_array(lines_for(k.capitalize()+": "+("Yes" if v is bool and v else str(v)),146))
        var rows=(270-top)/11
        scroll_limit=maxi(0,info.size()-rows)
        scroll=clampi(scroll,0,scroll_limit)
        for i in mini(rows,info.size()-scroll):text(info[i+scroll],458,top+i*11)
        put("book/back",456,272)
        text("List",475,278,0,1,true)
        if scroll_limit:text(str(scroll+1)+"/"+str(scroll_limit+1),520,278,5,1,true)
    else:
        scroll_limit=maxi(0,list.size()-4)
        scroll=clampi(scroll,0,scroll_limit)
        for i in mini(4,list.size()-scroll):
            var e=list[i+scroll]
            var y=111+i*40
            symbol(e,456,y,22)
            var lines=lines_for(e.name,121)
            for j in mini(3,lines.size()):text(lines[j],483,y+j*10)
            if lines.size()<3:
                var s=GROUPS[group(e)]
                if e.category=="birthday":s="Turning "+str(e.turning)
                elif e.get("start_minute")!=null:s=label(e.start_minute)+" - Sample"
                text(s,483,y+lines.size()*11+1,3)
        if list.is_empty():text("No visible events",531,155,5,1,true)
        else:text("Choose an event",458,279,2)
    if scroll_limit:
        put("book/up",565,275)
        put("book/down",586,275)
    text("Test household",531,305,5,1,true)

func compose():
    ops.clear()
    if state=="open":ops.append(["veil"])
    draw_pad()
    if state=="open":draw_month()

func _draw():
    if not images.has("book/letters"):return
    draw_rect(Rect2(0,0,1280,720),Color("203b37"))
    compose()
    for op in ops:
        if op[0]=="veil":
            draw_rect(Rect2(0,0,1280,720),Color("211c278f"))
            continue
        var rect=Rect2(op[1]*2,op[2]*2,op[3]*2,op[4]*2)
        if op.size()==9:draw_texture_rect_region(tex(op[0]),rect,Rect2(op[5],op[6],op[7],op[8]))
        else:draw_texture_rect(tex(op[0]),rect,false)

func flip():
    if state=="closed":
        pick(clock.current_date)
        state="opening"
    elif state=="open":state="closing"
    else:return
    daily=0
    hover=0
    elapsed=0
    queue_redraw()

func tick(delta:float):
    if state in ["opening","closing"] or daily:
        elapsed+=delta
        while elapsed>=TICK:
            elapsed-=TICK
            if daily:
                daily=(daily+1)%8
                if daily==0:break
            elif state=="opening":
                frame+=1
                if frame==10:
                    state="open"
                    break
            elif state=="closing":
                frame-=1
                if frame==0:
                    state="closed"
                    break
            else:break
        queue_redraw()
    if running and (state=="closed" or not clock.settings.pause_on_open):
        timer+=delta*speed
        if timer>=1:
            clock.advance_minutes(floori(timer),lab.people)
            timer-=floori(timer)
func _process(delta):tick(delta)
func day_at(pos:Vector2) -> int:
    if not GRID.has_point(pos):return 0
    var n=floori((pos.y-94)/34)*7+floori((pos.x-99)/48)+1-R.weekday(D.make(selected.year,selected.month,1))
    return n if entries.has(n) else 0
func click(pos:Vector2):
    if state=="closed":
        if PAGE.has_point(pos):flip()
        return
    if state!="open":return
    for k in BUTTONS:
        var a=BUTTONS[k]
        if Rect2(a[0],a[1],tex("book/"+k.trim_prefix("year_")).get_width(),21).has_point(pos):
            match k:
                "prev":shift(-1)
                "next":shift(1)
                "year_prev":shift(-12)
                "year_next":shift(12)
                "now":pick(clock.current_date)
                "close":flip()
                "filters":
                    filters=not filters
                    detail=-1
                    scroll=0
            queue_redraw()
            return
    var d=day_at(pos)
    if d:
        pick(D.make(selected.year,selected.month,d))
    elif Rect2(449,102,164,195).has_point(pos):
        if filters:
            var i=floori((pos.y-104)/20)
            if i>=0 and i<GROUPS.size():
                var f=clock.settings.filters.duplicate()
                if GROUPS[i] in f:f.erase(GROUPS[i])
                else:f.append(GROUPS[i])
                clock.configure({"filters":f})
            else:filters=false
        elif pos.y>=271:
            if pos.x<501:
                detail=-1
                scroll=0
            elif pos.x>=560:scroll=clampi(scroll+(1 if pos.x>=584 else -1)*5,0,scroll_limit)
        elif detail<0:
            var i=floori((pos.y-104)/40)
            if i>=0 and i<4 and i+scroll<entries[selected.day].size():
                detail=i+scroll
                scroll=0
        queue_redraw()

func _back_to_menu() -> void:
    get_tree().change_scene_to_file("res://scenes/new_life.tscn")

func _input(event):
    # Let the demo navigation button receive normal GUI input even with the book open.
    if event is InputEventMouse and $BackToMenu.get_global_rect().has_point(event.position):
        return
    if event is InputEventMouseMotion:
        var d=day_at(event.position/2) if state=="open" else 0
        if hover!=d:
            hover=d
            queue_redraw()
        return
    if event is InputEventMouseButton and event.pressed:
        if event.button_index==MOUSE_BUTTON_LEFT:click(event.position/2)
        elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            scroll=clampi(scroll+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)*3,0,scroll_limit)
            queue_redraw()
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_ESCAPE:
                if state=="open":flip()
            KEY_SPACE:running=not running
            KEY_M:clock.advance_minutes(1,lab.people)
            KEY_D:clock.advance_minutes(1440,lab.people)
            KEY_P:clock.configure({"pause_on_open":not clock.settings.pause_on_open})
            KEY_B:clock.configure({"daily_turn":not clock.settings.daily_turn})
            KEY_T:speed=10 if speed==1 else 1
            KEY_LEFT,KEY_RIGHT,KEY_HOME:
                if state=="open":
                    if event.keycode==KEY_HOME:pick(clock.current_date)
                    else:shift((-1 if event.keycode==KEY_LEFT else 1)*(12 if event.shift_pressed else 1))
    if state!="closed":get_viewport().set_input_as_handled()
