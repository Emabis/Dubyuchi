extends SceneTree
const Art=preload("res://scripts/characters/body_variants/body_variant_art.gd")
const Base=preload("res://scripts/characters/foundation/base_art.gd")
const Data=preload("res://scripts/data/character_data.gd")
var failures:Array=[]
var cases:=0
func _initialize():call_deferred("run")
func check(condition:bool,message:String) -> void:
 if not condition:failures.append(message);push_error(message)
func run() -> void:
 for stage in Art.STAGES:
  var actor=load("res://scenes/characters/foundation/"+stage+"_base.tscn").instantiate();root.add_child(actor)
  var body=actor.get_node("BodyVariants");var base=Base.build(stage);var original=base.images.Torso
  var hashes=[];var hair=actor.get_node("AgeHair");var hair_id=hair.style_id()
  var saved_other={}
  for part in actor.parts:
   if part!="Torso":saved_other[part]=actor.parts[part].texture.get_image().get_data().hex_encode().sha256_text()
  check(not body.enabled,stage+" legacy default changed")
  for size in Art.SIZES:
   cases+=1
   check(body.set_body_size(size),stage+size+" select")
   var front=actor.parts.Torso.texture.get_image();var p=Art.load_profiles()[stage]
   check(front.get_size()==original.get_size(),stage+size+" canvas")
   check(actor.parts.Torso.position==base.origin,stage+size+" origin")
   check(actor.scale==Vector2.ONE,stage+size+" actor resized")
   check(body.bra.visible,stage+size+" missing bra")
   check(body.shorts.visible==(stage=="teen"),stage+size+" shorts")
   var outside_same=true
   for y in original.get_height():
    if y>=int(p.start) and y<int(p.end):continue
    for x in original.get_width():
     if front.get_pixel(x,y)!=original.get_pixel(x,y):outside_same=false
   check(outside_same,stage+size+" altered pixels outside chest rows")
   for part in saved_other:check(actor.parts[part].texture.get_image().get_data().hex_encode().sha256_text()==saved_other[part],stage+size+" changed "+part)
   hashes.append(front.get_data().hex_encode().sha256_text())
   for skin in actor.SKIN_TONES:
    actor.apply_skin_tone(skin);check(actor.parts.Torso.self_modulate==skin,stage+size+" tint")
    check(body.bra.self_modulate==Color.WHITE,stage+size+" bra tinted")
   check(hair.style_id()==hair_id,stage+size+" changed hair")
   var fit=body.get_fit_profile()
   for title in fit.anchors:check(body.fit_anchors.get_node(title).position==fit.anchors[title],stage+size+" anchor "+title)
   hair.set_back_view(true);check(body.back_view and body.bra.visible,stage+size+" hair/body direction sync")
   check(actor.parts.Torso.texture==base.textures.Torso,stage+size+" invalid rear torso")
   hair.set_back_view(false)
   var traits=body.export_body_traits();var data=Data.new();data.metadata={"untouched":"kept"}
   check(actor.bind_character(data),"bind")
   check(body.import_body_traits(traits),"import")
   var reloaded=Data.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
   check(actor.bind_character(reloaded),"reload bind")
   check(body.export_body_traits()==traits,"body metadata round trip "+stage+size)
   check(reloaded.metadata.untouched=="kept","metadata erased")
  var distinct={}
  for hash in hashes:distinct[hash]=true
  check(distinct.size()==7,stage+" body variations are not distinct")
  var before=body.export_body_traits();check(not body.set_body_size("INVALID"),"invalid accepted");check(body.export_body_traits()==before,"invalid changed current")
  body.set_enabled(false);check(actor.parts.Torso.texture==base.textures.Torso,"original not restored");check(not body.bra.visible and not body.shorts.visible,"coverage left on original")
  actor.free()
 for stage in Art.STAGES:
  var room=load("res://scenes/test_rooms/character_bases/"+stage+"_test_room.tscn").instantiate();root.add_child(room)
  var controls=room.get_node("TesterUI/Root/BodyVariantControls").get_meta("controller")
  controls.body.set_body_size("DD");check(controls.label.text.ends_with("DD"),stage+" UI status")
  room.free()
 print("BODY_VARIANTS: ",cases," size-age cases; ",failures.size()," failures")
 quit(0 if failures.is_empty() else 1)
