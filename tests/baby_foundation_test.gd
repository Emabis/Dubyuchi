extends SceneTree
const Data = preload("res://scripts/data/character_data.gd")
const Carry = preload("res://scripts/baby_carry.gd")
var errors := 0
var room
var b
var c
var samples := {}
var observed := {}
var count := 0

func _initialize():
    run.call_deferred()

func verify(condition: bool, detail: String):
    count += 1
    if not condition:
        errors += 1
        push_error(detail)

func frames(n: int):
    for i in n:
        await physics_frame
        if room != null and is_instance_valid(room):
            observed[b.pose] = true
            if c.clip != "":
                var key: String = c.manifest.clips[c.clip].frames[c.index]
                if not samples.has(key) and c.zoom == 1.0:
                    capture(key, c.sprites, 144, 152, Vector2i(72,140))
            elif not samples.has(b.pose):
                var layers: Array = b._sprites.values()
                layers.sort_custom(func(a,d): return a.z_index < d.z_index)
                capture(b.pose, layers, 64, 64, Vector2i(32,56))

func capture(key: String, layers: Array, w: int, h: int, offset: Vector2i):
    var img := Image.create(w,h,false,Image.FORMAT_RGBA8)
    for layer in layers:
        if layer.visible:
            verify(layer.texture != null, key+" texture")
            if layer.texture != null:
                var src: Image = layer.texture.get_image()
                src.convert(Image.FORMAT_RGBA8)
                img.blit_rect_mask(src,src,Rect2i(Vector2i.ZERO,src.get_size()),offset+Vector2i(layer.position))
    samples[key]=true
    if OS.has_environment("BABY_CAPTURE"):
        img.save_png(OS.get_environment("BABY_CAPTURE")+"/"+key+".png")

func run():
    change_scene_to_file("res://scenes/title_screen.tscn")
    await scene_changed
    current_scene._start_game()
    await scene_changed
    var registry = root.get_node("CharacterRegistry")
    var before = registry.get_current_player().to_dict()
    current_scene.get_node("BabyFoundationButton").pressed.emit()
    await scene_changed
    room = current_scene
    b = room.actor
    c = room.carry
    var original: int = b.get_instance_id()
    var ids := {}
    for person in room.records.people.values():
        verify(not ids.has(person.character_id), "unique ID")
        ids[person.character_id] = true
        verify(person.validate().is_empty(), "validation "+person.character_id)
        var encoded := JSON.stringify(person.to_dict())
        var loaded = Data.from_dict(JSON.parse_string(encoded))
        verify(loaded.validate().is_empty() and JSON.parse_string(JSON.stringify(loaded.to_dict())) == JSON.parse_string(encoded),"save round trip "+person.character_id)
    # JSON decodes all numbers as floats, so compare the canonical on-disk
    # representation and separately verify typed fields.
    var save_path := "user://foundation_roundtrip_test.json"
    var store := FileAccess.open(save_path, FileAccess.WRITE)
    var snapshot := {}
    for key in room.records.people:
        snapshot[key] = room.records.people[key].to_dict()
    store.store_string(JSON.stringify(snapshot))
    store.close()
    var restored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_path))
    for key in restored:
        var decoded := Data.from_dict(restored[key])
        verify(decoded.age == snapshot[key].age and decoded.life_stage == snapshot[key].life_stage and decoded.character_id == snapshot[key].character_id, "disk save "+key)
    DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
    verify(ids.size()==9 and b.character_data.life_stage=="infant","nine identities")
    for item in [[0,"newborn"],[1,"infant"],[2,"toddler"],[5,"child"],[12,"child"],[13,"teen"],[18,"teen"],[19,"teen"],[20,"adult"],[40,"middle_aged"],[50,"middle_aged"],[65,"elder"]]:
        verify(Data.life_stage_for_age(item[0]) == item[1],"age "+str(item[0]))
    var old: Dictionary = b.character_data.to_dict()
    old.erase("life_stage")
    verify(Data.from_dict(old).life_stage == "infant","schema default")
    var surface = load("res://scripts/characters/foundation/baby_surface.gd").new()
    verify(surface.origin_for(Vector2.ZERO,Vector2.ONE)==Vector2.ZERO,"surface")
    surface.free()
    await frames(2)
    room._recline()
    await frames(58)
    verify(b.pose=="supine" and not b.set_facing("back"),"on back")
    room._sleep()
    await frames(230)
    verify(b.rest_clip=="breathe" and observed.has("sleep_high"),"fall and breathe")
    room._sleep()
    await frames(61)
    verify(b.pose=="supine","wake")
    room._recline()
    await frames(60)
    verify(b.pose=="sit" and not b.floor_rest,"return from lying")
    room._toggle()
    await frames(44)
    for side in ["front","back"]:
        b.set_facing(side)
        room._recline()
        await frames(36)
        verify(b.pose=="prone" and b.facing==side,"prone "+side)
        room._recline()
        await frames(37)
        verify(b.pose=="idle" and not b.floor_rest,"resume crawl")
    room._reset()
    var other = Carry.new()
    room.add_child(other)
    other.setup(b)
    c.interact()
    other.interact()
    verify(other.clip=="" and b.interaction_owner.get_ref()==c,"exclusive claim")
    await frames(175)
    verify(b.supported_by==c and b.collision_layer==0,"lift supported")
    c.interrupt()
    verify(b.visible and b.collision_layer!=0 and not b.is_reserved(),"cancel recovery")
    other.queue_free()
    var n := 0
    for fit in c.manifest.fits:
        var menu = room.choices_ui.fit
        menu.select(n)
        menu.item_selected.emit(n)
        verify(c.character_data.metadata.body_fit==fit.id,fit.id)
        for key in ["adultTone","babyTone"]:
            var selector = room.choices_ui[key]
            var ix := 0 if ((n % 2 == 0) == (key=="adultTone")) else 18
            selector.select(ix)
            selector.item_selected.emit(ix)
        c.anchor_history.clear()
        c.interact()
        await frames(300)
        verify(c.held() and c.is_attached and b.supported_by==c,fit.id+" attached")
        var pos: Vector2 = b.position
        b.advance_motion(0.2,Vector2.RIGHT)
        verify(pos==b.position,"independent input suppressed")
        Input.action_press("ui_right")
        await frames(56)
        Input.action_release("ui_right")
        verify(c.clip=="walk" and b.position.x>pos.x,"walk "+fit.id)
        room._turn()
        await frames(5)
        verify(c.clip=="rest" and b.facing=="back","back hold")
        c.interact()
        await frames(300)
        verify(c.clip=="" and c.anchor_history==["support_sit","bend_sit8"],"support timing "+str(c.anchor_history))
        verify(not b.is_reserved() and b.visible and b.get_instance_id()==original,"release identity")
        var start: Vector2 = b.position
        Input.action_press("ui_left")
        await frames(60)
        Input.action_release("ui_left")
        verify(b.position.x<start.x,"restored movement")
        room._reset()
        n+=1
    for frame in b.rest_data.views.front:
        verify(observed.has(frame) or frame=="crawl", "rest frame "+frame)
    verify(registry.get_current_player().to_dict()==before,"real player preserved")
    print("Foundation checks ",count," failures ",errors," sampled ",samples.size())
    room._back()
    await scene_changed
    quit(1 if errors else 0)
