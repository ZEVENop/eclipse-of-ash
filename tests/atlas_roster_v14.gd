extends SceneTree
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("ATLAS14_PASS " if ok else "ATLAS14_FAIL ")+msg)
 if not ok:failed+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(20)
 var m=g.ui.full_map
 var dragons:Dictionary={}
 for a in g.battle.enemies:
  if g.battle._is_dragon(a):
   dragons[str(a.get_meta("roster_id",""))]=a
 var dragon_pins:Array=[]
 for p in g.realm.get_map_pins():
  if m._pin_kind(p) in ["dragon","frost"]:dragon_pins.append(p)
 check(dragons.size()==3 and dragon_pins.size()==3,"Three actual dragons = three real map markers")
 var seen:Dictionary={}
 for pin in dragon_pins:
  var id:String=pin.get("roster_id","")
  var name_:String=m._pin_label(pin)
  check(dragons.has(id) and not seen.has(id),"Unique live boss pin: "+name_)
  seen[id]=true
  check(name_ in ["Ember Dragon","Frost Wyvern","Black Onyx Dragon"],"Current authored roster naming: "+name_)
  if dragons.has(id):
   var f=dragons[id].get_meta("flight")
   check(Vector2(pin.x,pin.z).distance_to(Vector2(f.entrance.x,f.entrance.z))<.2,"Map pin corresponds to actual lair mouth")
  g.ui.open_overlay("map")
  m.select_pin(pin);await frames(3)
  check(g.ui.has_waypoint() and g.ui.mini_map.path_connected,"GPS road graph follows selected "+name_)
  check(g.ui.selected_destination==name_,"HUD selected canonical name")
  g.ui.close_overlay()
 var cave_found:=false
 for p in g.realm.get_map_pins():
  if str(p.name)=="Abandoned Hollow":cave_found=not m._is_encounter(p)
 check(cave_found,"Former unused fourth cave is exploration, never a phantom dragon")
 var approaches:Array=[]
 for pin in g.realm.get_map_pins():
  if m._pin_kind(pin)=="colossi":approaches.append(pin)
 check(approaches.size()==2,"Both original Cursed Colossi approaches shown on map")
 for pin in approaches:
  g.ui.open_overlay("map");m.select_pin(pin);await frames(3)
  check(g.ui.mini_map.path_connected,"GPS connected to "+m._pin_label(pin))
  check(Vector2(g.ui.get_waypoint().x,g.ui.get_waypoint().z).distance_to(Vector2(pin.x,pin.z))<1.0,"GPS terminates on actual viewing access road")
  g.ui.close_overlay()
 print("ATLAS14_RESULT ",failed)
 g.queue_free();await process_frame;quit(failed)
