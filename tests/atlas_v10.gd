extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,title:String):
 print(("ATLAS_PASS " if ok else "ATLAS_FAIL ")+title)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func screenshot(path:String):
 if DisplayServer.get_name()=="headless":return
 await process_frame
 await RenderingServer.frame_post_draw
 var im:Image=root.get_texture().get_image()
 im.save_png(path)
func is_pin(pin:Dictionary,kind:String)->bool:
 return str(pin.get("poi",""))==kind
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(6)
 g.start_game(false,false)
 await frames(22)
 g.ui.open_overlay("map")
 await frames(3)
 var map:Control=g.ui.full_map
 var road_lengths:Dictionary=g.realm.world_road_lengths()
 var new_routes:Array[String]=["Moonbridge Inner Pass","Cinderfen Inner Pass","Hollowthorn Inner Pass","Nightfall Inner Pass","Azure Pilgrim Ridge","Ember Coast Traverse","Sentinel Ravine Traverse","Ironwood Hinterland"]
 for name_ in new_routes:
  check(road_lengths.has(name_) and float(road_lengths.get(name_,0))>500.0,"Physical authored alternate route "+name_)
  var idx:int=g.realm.expanse.path_names.find(name_)
  if idx>=0:
   var actual:PackedVector2Array=g.realm.expanse.paths[idx]
   var start:int=map._closest(actual[0]);var finish:int=map._closest(actual[-1])
   check(start>=0 and finish>=0 and not map.graph.get_point_path(start,finish).is_empty(),"Alternate is connected at both real endpoints "+name_)
   var complete:=true
   var max_grade:=0.0
   for j in range(0,actual.size(),4):
    var pt:Vector2=actual[j]
    var height:float=g.realm.height_at(pt.x,pt.y)
    var end:Vector2=actual[mini(j+1,actual.size()-1)]
    var grade:float=absf(g.realm.height_at(end.x,end.y)-height)/maxf(.01,pt.distance_to(end))
    max_grade=maxf(max_grade,grade)
    complete=complete and g.realm.legal_position(Vector3(pt.x,height,pt.y)) and g.realm.expanse._road_info(pt.x,pt.y).x<0.1
   check(complete,"Actual terrain and road-cell samples valid "+name_+" (max grade "+str(snappedf(max_grade,.01))+")")
 var names:Array[String]=[]
 var native_pins:Array=g.realm.get_map_pins()
 var dragon_pins:Array[Dictionary]=[]
 for p in map.pins:
  if map._pin_kind(p) in ["dragon","frost"]:
   dragon_pins.append(p)
   check(p in native_pins,"Dragon pin derives from a real realm pin "+p.name)
 check(dragon_pins.size()>=2,"Every actual dragon cave is indexed")
 var number_boss:int=0
 for p in map.pins:
  if map._pin_kind(p)=="boss":number_boss+=1
 check(number_boss>=5,"Real arena/boss sites indexed ("+str(number_boss)+")")
 check(map._encounter_pins().size()>=9,"Illustrated encounter index available")
 if DisplayServer.get_name()!="headless":
  await screenshot("res://QA/v10/atlas_realm.png")
  var has_palace_label:=false
  var seen_labels:Array[String]=[]
  for hit in map.pin_hit_regions:
   if bool(hit.get("label",false)):
    seen_labels.append(map._pin_label(hit.pin))
    if map._pin_kind(hit.pin)=="royal":has_palace_label=true
  check(has_palace_label,"Royal Palace has its own readable engraved callout label")
  for n in ["Thornwick","Embermere","Moonwillow","Ironhollow","Gloamreach"]:
   check(n in seen_labels,"Settlement visible name and pictogram "+n)
 map._switch_page(1)
 await frames(4)
 if DisplayServer.get_name()!="headless":
  await screenshot("res://QA/v10/atlas_heart.png")
 for pin in dragon_pins:
  var name_:String=map._pin_label(pin)
  # Test the exact exposed map control event where possible, not a fake GPS.
  if DisplayServer.get_name()!="headless":
   var found:=false
   for hit in map.pin_hit_regions:
    if hit.pin==pin:
     var ev:=InputEventMouseButton.new()
     ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=true;ev.position=Rect2(hit.rect).get_center()
     map._gui_input(ev)
     ev=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=false;ev.position=Rect2(hit.rect).get_center()
     map._gui_input(ev)
     found=true
     break
   check(found,"Dragon is actually visible/tappable on the atlas "+name_)
   if not found:map.select_pin(pin)
  else:
   map.select_pin(pin)
  await frames(3)
  var point:Vector3=g.ui.get_waypoint()
  var expected:=Vector2(float(pin.x),float(pin.z))
  check(Vector2(point.x,point.z).distance_to(expected)<14.0,"GPS leads to real dragon cave entry "+name_)
  check(g.ui.mini_map.path_connected,"Road graph connects to "+name_)
  check(g.ui.selected_destination==name_,"HUD displays selected name "+name_)
  if g.creator_build:
   g.ui.close_overlay()
   g.action("creator_warp")
   await frames(37)
   check(Vector2(g.hero.position.x,g.hero.position.z).distance_to(expected)<20.0,"Creator warp lands at physical cave entrance "+name_)
   g.ui.open_overlay("map")
   map._switch_page(1)
   await frames(4)
 g.ui.close_overlay()
 g.queue_free();await process_frame
 print("ATLAS_RESULT ",failures);quit(failures)
