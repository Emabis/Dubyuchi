extends SceneTree
const Boy=preload("res://scripts/characters/teen/teen_boy_shirt_art.gd")
var failures=[]
func _initialize():call_deferred("run")
func check(ok:bool,message:String):
 if not ok:failures.append(message);push_error(message)
func run():
 var a=load("res://scenes/characters/foundation/teen_base.tscn").instantiate();root.add_child(a)
 var h=a.get_node("AgeHair");var c=a.get_node("TeenClothing");h.set_hair_gender("Boy")
 var female=a.get_node("FemaleClothing")
 check(female.get_available_item_ids().is_empty(),"Boy filter offers female clothing")
 for id in Boy.IDS:
  check(c.equip_item(id),"Boy shirt equip failed")
  for back in [false,true]:
   h.set_back_view(back)
   var expected=Boy.build(id,back)
   for part in c.layers:
    check(c.layers[part].texture==expected.textures[part],"Boy artwork changed")
    check(c.layers[part].scale==expected.texture_scale,"Boy registration changed")
    check(c.layers[part].visible,"Boy shirt hidden")
 c.unequip_slot("shirt")
 a.free()
 print("LEGACY_BOY: ",Boy.IDS.size()*2," views; ",failures.size()," failures")
 quit(0 if failures.is_empty() else 1)
