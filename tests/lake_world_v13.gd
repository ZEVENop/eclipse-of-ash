extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func check(ok:bool,label:String):
 print(("LAKE_PASS " if ok else "LAKE_FAIL ")+label)
 if not ok:failures+=1
func key(code:int,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.start_game(true,false);await frames(20)
 var r:Node3D=g.realm
 var lake:Node3D=r.retro_world.moon_lake
 print("LAKE_AREA ",lake.wet_area," slabs ",r.terrain_fill.ascent_tile_count)
 check(lake.wet_area>2600.,"Large connected lake real wet surface exceeds 2600 m2")
 var basins_ok:=true
 for b in r.MOON_LAKE_BASINS:
  var y:float=r.height_at(b.x,b.y)
  print("LAKE_BASIN ",b," floor=",y)
  basins_ok=basins_ok and r.lake_water_contains(b.x,b.y) and not r.legal_position(Vector3(b.x,y,b.y))
 check(basins_ok,"All five main/pool/connector basins deep enough and not walk-through water")
 var dry:=true
 for z in range(110,138):
  for x in [-20.,-19.,-18.]:
   dry=dry and not r.lake_water_contains(x,float(z))
 check(dry,"East approach and rest terrace remain dry")
 var rest:Node3D
 for fire in g.bonfires:
  if fire.position.distance_to(lake.rest_point())<1.0:rest=fire;break
 check(is_instance_valid(rest),"Actual new campfire in main game")
 if not is_instance_valid(rest):quit(1);return
 check(rest.seats.size()>=5,"Five or more real individually ground-sampled seats")
 check(g.battle._safe(lake.rest_point()),"Normal-mode lakeside rest is hostile-safe")
 var pin:Dictionary={}
 for row in r.map_pins:
  if str(row.get("poi",""))=="lake":pin=row;break
 check(not pin.is_empty(),"Moon Lake marker exists")
 g.ui.open_overlay("map");await frames(2)
 if not pin.is_empty():
  g.ui.full_map.select_pin(pin);await frames(2)
  check(g.ui.has_waypoint() and g.ui.get_waypoint().distance_to(lake.rest_point())<.2 and g.ui.mini_map.path_connected,"Map marker GPS reaches actual rest trail endpoint")
 g.ui.close_overlay()
 var start:=Vector3(-19.,r.height_at(-19.,129.),129.)
 g._teleport(start);await frames(8);g.companions.summon(4);await frames(12)
 var dir:Vector3=lake.rest_point()-g.hero.position
 g.camera_yaw=atan2(-dir.x,-dir.z);g.smooth_yaw=g.camera_yaw
 key(KEY_W,true)
 for i in range(180):
  if g.hero.position.distance_to(lake.rest_point())<2.:break
  await physics_frame
 key(KEY_W,false);await frames(5)
 print("LAKE_WALK ",g.hero.position," target ",lake.rest_point()," grounded ",g.grounded)
 check(g.grounded and g.hero.position.distance_to(lake.rest_point())<3.,"CharacterBody physical approach to tree from trail")
 g.action("talk");await frames(480)
 check(g.resting and g.hero.rig.current_state=="rest","Talk adopts seated rest animation")
 var seated:=0
 for m in g.companions.members:
  if m.seated and m.actor.rig.current_state=="rest":seated+=1
 check(seated==4 and rest.seat_claims.size()==5,"Four companions rest on unique seats alongside hero")
 g.action("talk");g.companions.dismiss();await frames(8)
 var w:Node3D=lake.wildlife
 var kinds:Dictionary={}
 for item in w.wildlife:kinds[item.kind]=true
 check(w.wildlife.size()==13 and kinds.size()==6,"13 ambient non-roster wildlife include six behavior kinds")
 check(w.visible_count<=10,"Nearby wildlife LOD bounded")
 var duck:Dictionary=w.wildlife[0]
 var before:Vector3=duck.node.position
 await frames(70)
 check(duck.active and duck.node.position.distance_to(before)>.2,"Actual nearby duck swims along its animated path")
 var fish:Dictionary=w.wildlife[3]
 # Deterministic start of its recurring jump cycle, actual process ticks.
 w.clock=9.5-float(fish.phase)+.2
 await frames(16)
 check(fish.active and fish.node.visible and fish.node.position.y>r.MOON_LAKE_LEVEL+.2,"Actual fish jumps out above water in its timed cycle")
 var actual:=true
 for item in w.wildlife:
  if item.kind in ["monkey","elephant","tiger"]:actual=actual and r.legal_position(item.base) and not r.lake_water_contains(item.base.x,item.base.z)
 check(actual,"Large wildlife dispersed on legal dry forest ground")
 check(r.terrain_fill.ascent_tile_count>200,"Castle paving actual batched beveled individual slabs")
 var z:float=-185.;var p:=Vector3(r.path_x(z),r.road_y(z),z)
 g._teleport(p);await frames(15)
 check(g.grounded and absf(g.hero.position.y-g._floor_y(g.hero.position))<.3,"Castle road retains physical player collision floor")
 print("LAKE_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
