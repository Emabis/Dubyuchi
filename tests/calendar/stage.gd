extends SceneTree
const Stage=preload("res://scenes/test_rooms/world_calendar.tscn")
var v
var n:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok,name):
    n+=1
    if not ok:
        failed+=1
        push_error(name)
func snap(id):
    v.compose()
    if "--trace" in OS.get_cmdline_user_args():
        FileAccess.open("user://calendar_"+id+".json",FileAccess.WRITE).store_string(JSON.stringify(v.ops))
func run():
    v=Stage.instantiate()
    root.add_child(v)
    v=v.get_node("HUD/Preview")
    v.set_process(false)
    var clock=v.clock
    var date=clock.current_date
    var saved=clock.snapshot()
    check(v.state=="closed" and v.label(clock.minute)=="23:58","entry")
    snap("closed")
    var cam=Camera2D.new()
    root.add_child(cam)
    cam.position=Vector2(1200,-30)
    cam.zoom=Vector2(3,3)
    await process_frame
    var first=v.get_global_transform_with_canvas()
    for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
        root.size=size
        cam.position+=Vector2(50,80)
        await process_frame
        check(v.get_global_transform_with_canvas()==first and v.size==Vector2(1280,720),"HUD fixed")
    v.click(Vector2(42,50))
    v.click(Vector2(45,120))
    check(v.state=="closed","clock and header inert")
    for i in 5:
        v.click(Vector2(40,80))
        for j in 10:
            v.click(Vector2(40,80))
            check(v.state=="opening" and v.frame==j,"open")
            v.tick(v.TICK)
            if i==0:snap("turn"+str(j+1))
        check(v.state=="open" and v.frame==10,"open final")
        if i==4:break
        v.click(Vector2(592,46))
        for j in 10:
            v.click(Vector2(40,80))
            check(v.state=="closing" and v.frame==10-j,"close")
            v.tick(v.TICK)
        check(v.state=="closed" and v.frame==0,"closed")
    check(v.entries[31].size()==4,"four events")
    snap("open")
    for i in 4:
        v.click(Vector2(500,116+40*i))
        snap("event"+str(i))
        check(v.detail==i,"accessible")
        v.click(Vector2(463,279))
    for i in 4:v.click(Vector2(111,49))
    check(v.selected.month==6 and v.selected.day==30,"month clamp")
    v.click(Vector2(409,45))
    check(v.selected.year==2027 and clock.current_date==date,"year browse")
    v.click(Vector2(296,46))
    v.click(Vector2(451,45))
    check(v.selected==date and saved==clock.snapshot(),"today without mutation")
    v.click(Vector2(515,50))
    v.click(Vector2(473,154))
    snap("filters")
    check(v.entries[31].size()==3 and clock.events_on(date).size()==4,"filter isolated")
    v.click(Vector2(473,154))
    v.click(Vector2(516,46))
    v.running=true
    v.tick(10.0)
    check(clock.minute==1438,"pause")
    clock.configure({"pause_on_open":false})
    v.tick(2.0)
    check(clock.current_date.day==1 and clock.minute==0 and v.selected.month==11,"midnight")
    v.running=false
    snap("six")
    check(v.day_at(Vector2(106,282))==30,"sixth row")
    check(clock.restore(saved) and v.selected==date and v.entries[31].size()==4,"reload")
    check(v.images.size()==83 and not v.images.has("sample/bedroom"),"public art only")
    var saved_face=v.images["sample/liv"].get_image()
    v.set_portrait("liv",null)
    check(not v.images.has("sample/liv"),"clear portrait")
    v.set_portrait("liv",saved_face)
    check(v.images["sample/liv"].get_image().get_data()==saved_face.get_data(),"refresh portrait")
    for key in ["mira","liv","tao"]:check(v.images.has("sample/"+key),"portrait")
    # Traverse every resolved public occurrence. The example Easter date only lives in this test.
    clock.configure({"tables":{"easter":{"2026":[4,5]}}})
    var seen:={}
    for month in range(1,13):
        v.pick(v.D.make(2026,month,1))
        for day in v.entries:
            var list=v.entries[day]
            for i in list.size():
                var entry=list[i]
                if entry.get("source")!="annual":continue
                seen[entry.id]=true
                v.selected=v.D.make(2026,month,day)
                v.detail=i
                v.scroll=0
                v.compose()
                var fits=true
                for op in v.ops:
                    if op.size()==9 and op[1]>=448 and op[2]>=99 and op[2]<297:
                        if op[1]+op[3]>614 or op[2]+op[4]>298:fits=false
                check(fits and v.tex("icons/"+entry.icon).get_width()==16,"fit "+entry.id)
                if v.scroll_limit>0:
                    v.click(Vector2(596,282))
                    v.compose()
                    check(v.scroll>0,"scroll "+entry.id)
    check(seen.size()==38,"all 38 annual definitions drawn")
    clock.restore(saved)
    var esc=InputEventKey.new()
    esc.keycode=KEY_ESCAPE
    esc.pressed=true
    v._input(esc)
    v.tick(0.5)
    check(v.state=="closed" and v.frame==0,"escape")
    clock.configure({"daily_turn":true})
    clock.advance_minutes(2,v.lab.people)
    check(v.daily==1,"day turn")
    v.tick(.5)
    check(v.daily==0 and v.frame==0 and v.state=="closed","daily settles")
    print("STAGE ",n-failed,"/",n," passed")
    quit(0 if failed==0 else 1)
