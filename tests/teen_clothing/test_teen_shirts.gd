extends SceneTree
const Data=preload("res://scripts/data/character_data.gd")
const Art=preload("res://scripts/characters/teen/teen_shirt_art.gd")
var failures:Array=[]
var cases:=0
func _initialize():call_deferred("run")
func check(ok:bool,message:String) -> void:
 if not ok:failures.append(message);push_error(message)
func digest(image:Image) -> String:return image.get_data().hex_encode().sha256_text()
func snapshot(actor:Node) -> Dictionary:
 var result={}
 for part in actor.parts:
  var s=actor.parts[part]
  result[part]=[digest(s.texture.get_image()),s.position,s.scale,s.rotation,s.self_modulate]
 return result
func run() -> void:
 var actor=load("res://scenes/characters/foundation/teen_base.tscn").instantiate();root.add_child(actor)
 var body=actor.get_node("BodyVariants");var clothes=actor.get_node("TeenClothing");var hair=actor.get_node("AgeHair")
 var data=Data.new();data.metadata={"unrelated":"kept"};actor.bind_character(data)
 check(clothes.shirt_id=="","Unexpected default shirt")
 for fit in Art.FITS:
  check(clothes.set_fit_preset(fit),"Fit "+fit)
  var traits=body.export_body_traits()
  for id in Art.IDS:
   cases+=1
   var before=snapshot(actor);var hairstyle=hair.style_id()
   check(clothes.equip_item(id),"Equip "+id)
   check(snapshot(actor)==before,"Shirt altered body "+id+fit)
   check(body.export_body_traits()==traits,"Shirt altered body selection")
   check(hair.style_id()==hairstyle,"Shirt altered hair")
   check(not body.bra.visible and body.shorts.visible,"Base coverage incorrect")
   for back in [false,true]:
    hair.set_back_view(back)
    var expected=Art.build(id,body.body_size,back)
    for part in clothes.layers:
     var layer:Sprite2D=clothes.layers[part];var original=actor.parts[part]
     check(layer.texture==expected.textures[part],"View mismatch")
     check(layer.position==original.position and layer.get_parent()==original.get_parent(),"Joint alignment "+part)
     check(layer.texture.get_size()==Vector2(56,106),"Native canvas changed")
     check(layer.scale==Vector2.ONE and layer.rotation==0,"Layer transformed")
     check(layer.self_modulate==Color.WHITE,"Skin tint leaked to shirt")
    # Body's opaque chest coverage must be covered by the shirt below its neckline.
    var bra:Image=body.bra.texture.get_image();var torso:Image=expected.images.Torso
    for y in range(54,66):
     for x in range(56):
      if bra.get_pixel(x,y).a>.5:check(torso.get_pixel(x,y).a==1,"Chest clothing gap "+id+fit)
   hair.set_back_view(false)
   for tone in actor.SKIN_TONES:
    actor.apply_skin_tone(tone)
    check(clothes.layers.Torso.self_modulate==Color.WHITE,"Clothing tinted")
    check(actor.parts.Torso.self_modulate==tone,"Body tint lost")
   var restored=Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
   actor.bind_character(restored);data=restored
   check(clothes.shirt_id==id,"Shirt save/load failed")
   check(body.export_body_traits()==traits,"Body save/load changed")
   check(data.metadata.unrelated=="kept","Metadata overwritten")
 # Legacy body options remain valid without forcing them into a five-label preset.
 for size in ["DD","F+"]:
  body.set_body_size(size);var before=snapshot(actor);clothes.equip_item(Art.IDS[0])
  check(snapshot(actor)==before and body.body_size==size,"Legacy body altered")
 var chosen=clothes.shirt_id
 check(not clothes.equip_item("invalid"),"Bad shirt accepted");check(clothes.shirt_id==chosen,"Invalid destroyed selection")
 check(not clothes.set_fit_preset("invalid"),"Bad fit accepted")
 hair.set_hair_gender("Boy");check(not clothes.equip_item(Art.IDS[0]),"Girl-only filter bypassed");check(not clothes.layers.Torso.visible,"Girl shirt visible in Boy filter")
 hair.set_hair_gender("Girl");check(clothes.layers.Torso.visible,"Shirt not restored")
 clothes.unequip_slot("shirt");check(body.bra.visible and body.shorts.visible,"Coverage not restored")
 # Same parent means sleeves inherit the existing joint motion, without reposing it.
 clothes.equip_item(Art.IDS[0]);var shoulder=actor.parts.UpperArmL.get_parent();shoulder.position+=Vector2(2,0)
 check(clothes.layers.UpperArmL.global_position==actor.parts.UpperArmL.global_position,"Sleeve disconnected on joint movement")
 actor.free()
 var room=load("res://scenes/test_rooms/character_bases/teen_test_room.tscn").instantiate();root.add_child(room)
 room.buttons["Medium"].pressed.emit();room.buttons["T-SHIRT 03"].pressed.emit()
 check(room.actors[0].get_node("TeenClothing").shirt_id==Art.IDS[2],"Room button failed")
 check(room.actors[0].get_node("BodyVariants").body_size=="C","Neutral fit control failed")
 room.free()
 print("TEEN_SHIRTS: ",cases," design/fit cases, front/back, six skin tones, metadata save/load; ",failures.size()," failures")
 quit(0 if failures.is_empty() else 1)
