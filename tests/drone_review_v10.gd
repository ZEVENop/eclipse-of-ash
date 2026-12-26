extends SceneTree
## Records the actual Godot world, gameplay and actors. No composited reference art.
const FPS:=15
var game:Node3D
var drone:Camera3D
var title:Label
var layer:CanvasLayer
var overview_mesh:MeshInstance3D
var short_probe:=false
var encounter_mode:=""
var frame_count:=0
var segments:Array[String]=[]
var all_segments:Array[String]=["lamps","thornwick","atlas","overhead","embermere","moonwillow","gloamreach","ironhollow","palace","keep","ascent","lake","floating","mountain","sky","blackhole","clocks","flybys","duel","group","red_dragon","white_dragon","black_dragon","hero","gameplay"]
var durations:Dictionary={"atlas":12,"overhead":12,"thornwick":13,"lamps":12,"embermere":12,"moonwillow":12,"gloamreach":12,"ironhollow":12,"palace":14,"keep":14,"ascent":12,"lake":12,"floating":12,"mountain":12,"sky":12,"blackhole":12,"clocks":10,"flybys":12,"duel":24,"group":18,"red_dragon":12,"white_dragon":12,"black_dragon":12,"hero":15,"gameplay":25}
func _initialize():call_deferred("run")
func ground(p:Vector2)->Vector3:
 return Vector3(p.x,game.realm.height_at(p.x,p.y),p.y)
func frames(seconds:float)->void:
 for i in range(roundi(seconds*FPS)):await process_frame
func section(n:String,desc:String)->void:
 print("REVIEW START ",n," ",desc)
 title.text=desc
func set_drone(on:bool)->void:
 if on:
  drone.make_current()
  game.set_physics_process(false)
  game.ui.hide()
 else:
  game.camera.make_current()
  game.ui.show()
func drone_tick()->void:
 frame_count+=1
 var dt:=1.0/FPS
 var cam:=drone.global_position
 game.realm.update_realm(dt,cam)
 if is_instance_valid(game.lairs):game.lairs.update_visibility(cam)
 if is_instance_valid(game.cursed_colossi):game.cursed_colossi.update(dt,cam,game.realm.day_night)
 if encounter_mode in ["duel","group","dragon","flybys"]:
  game.battle.update(dt)
 elif frame_count%4==0 and is_instance_valid(game.settlement_life):
  game.settlement_life.update_life(dt*4.0)
 await process_frame
func camera_slide(name:String,start:Vector3,finish:Vector3,target:Vector3,desc:String)->void:
 section(name,desc)
 set_drone(true)
 for f in range(int(durations.get(name,12))*FPS):
  var t:=float(f)/maxf(1.0,float(int(durations.get(name,12))*FPS-1))
  drone.global_position=start.lerp(finish,smoothstep(0.0,1.0,t))
  drone.look_at(target)
  await drone_tick()
 print("REVIEW END ",name)
func sky_turn(name:String,dirs:Array,desc:String)->void:
 section(name,desc)
 set_drone(true)
 relocate(ground(Vector2(0,0)))
 game.realm.set_time_of_day(23.0)
 var num:=int(durations.get(name,12))*FPS
 for f in range(num):
  var at:float=clampf((float(f)/maxf(1.0,float(num-1))-.18)/.64,0.0,1.0)*float(dirs.size()-1)
  var a:int=mini(floori(at),dirs.size()-2)
  var d:Vector3=Vector3(dirs[a]).slerp(Vector3(dirs[a+1]),smoothstep(0,1,at-a))
  drone.global_position=ground(Vector2(0,0))+Vector3.UP*9
  drone.look_at(drone.global_position+d*100)
  await drone_tick()
 print("REVIEW END ",name)
func relocate(p:Vector3)->void:
 game._teleport(p)
 game.realm.ensure_world_at(p)
 game.camera.global_position=p+Vector3.UP*4
 for i in range(20):game.realm.stream_world_at(p)
func orbit(name:String,focus:Vector3,radius:float,alt:float,start:float,turn:float,desc:String,look_height:float=3.0)->void:
 section(name,desc)
 set_drone(true)
 for f in range(int(durations.get(name,12))*FPS):
  var t:=float(f)/maxf(1.0,float(int(durations.get(name,12))*FPS-1))
  var a:=start+turn*t
  var at:=focus+Vector3(cos(a)*radius,alt+2.0*sin(t*PI),sin(a)*radius)
  drone.global_position=at
  drone.look_at(focus+Vector3.UP*look_height)
  await drone_tick()
 print("REVIEW END ",name)
func region(name:String,p:Vector2,desc:String)->void:
 var focus:=ground(p)
 relocate(focus)
 game.realm.set_time_of_day(19.5)
 await orbit(name,focus,40,31,-.6,1.15,desc,6.0)
func find_pin(key:String,fallback:Vector2)->Vector2:
 for d in game.realm.get_map_pins():
  if str(d.get("name","")).to_lower().contains(key):
   return Vector2(float(d.x),float(d.z))
 return fallback
func make_overview()->void:
 # Capture-only distant LOD uses the same actual terrain elevations and route
 # data. Near player collision and world streaming remain entirely unchanged.
 var exp=game.realm.expanse
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var n:=161
 var step:=9600.0/float(n-1)
 for j in range(n):
  for i in range(n):
   var x:float=-4800.0+i*step
   var z:float=-4800.0+j*step
   var h:float=game.realm.height_at(x,z)
   var r:float=clampf(smoothstep(35.0,76.0,h),0.0,1.0)
   var biome:float=.5+.5*sin(x*.0015+z*.0014)*cos(z*.0021-x*.0011)
   st.set_uv(Vector2(x,z)*.22)
   st.set_color(Color(r,biome,0,1))
   st.add_vertex(Vector3(x,h-1.5,z))
 for j in range(n-1):
  for i in range(n-1):
   var a:int=j*n+i
   for k in [a,a+1,a+n+1,a,a+n+1,a+n]:st.add_index(k)
 st.generate_normals()
 overview_mesh=MeshInstance3D.new()
 overview_mesh.name="ActualWorldTerrain_OverviewLOD"
 overview_mesh.mesh=st.commit()
 overview_mesh.material_override=exp.material
 overview_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root.add_child(overview_mesh)
 var route_mesh:=SurfaceTool.new();route_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
 for raw in game.realm.map_paths():
  var path:=PackedVector2Array(raw)
  for i in range(0,path.size()-1,3):
   var q:Vector2=path[i];var p:Vector2=path[mini(i+3,path.size()-1)]
   var d:Vector2=(p-q).normalized();var w:=Vector2(-d.y,d.x)*7.0
   for v in [q-w,p-w,p+w,q-w,p+w,q+w]:
    var h:float=game.realm.height_at(v.x,v.y)
    route_mesh.add_vertex(Vector3(v.x,h+2.0,v.y))
 route_mesh.generate_normals()
 var m:=MeshInstance3D.new();m.mesh=route_mesh.commit()
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.48,.40,.32)
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.material_override=mat;overview_mesh.add_child(m)
func dragon(name:String,kind:String,desc:String)->void:
 var boss:Node3D=null
 for e in game.battle.enemies:
  if str(e.kind)==kind:boss=e;break
 if not is_instance_valid(boss):
  print("REVIEW FAIL missing ",kind);return
 var pos:Vector3=boss.position
 var index:int={"dragon":0,"dragon_frost":2,"dragon_onyx":3}.get(kind,0)
 var edge:Vector3=game.lairs.entrances[index]
 var dir:Vector3=(edge-pos);dir.y=0;dir=dir.normalized()
 var side:=Vector3(-dir.z,0,dir.x)
 var hero_pos:Vector3=pos+dir*17
 hero_pos.y=game.realm.height_at(hero_pos.x,hero_pos.z)
 relocate(hero_pos)
 game.realm.set_time_of_day(22.0)
 game.campaign.chill=false
 game.battle.creator_one_hit=false
 game.battle.health=game.battle.max_health
 encounter_mode="dragon"
 set_drone(true)
 section(name,desc)
 var initial:Vector3=boss.position
 for f in range(int(durations.get(name,12))*FPS):
  var t:=float(f)/float(int(durations.get(name,12))*FPS-1)
  var at:Vector3=boss.position+dir*(34.0-4*t)+side*(6.5*cos(t*PI))+Vector3.UP*(9.0+1*t)
  drone.global_position=at
  drone.look_at(boss.position+Vector3.UP*8.0)
  await drone_tick()
 encounter_mode=""
 print("REVIEW END ",name," alive=",not boss.dead," visible=",boss.visible," shots=",game.battle.shots.size()," pos=",initial)
func hero_review()->void:
 section("hero","HERO SELECT  /  Real 3D class preview")
 set_drone(false)
 game.mode="menu"
 game.ui.switch("menu")
 game.ui.request_start(false,true)
 for k in ["swordsman","monster","mage","elf","dwarf"]:
  game.ui.preview_selected_class(k)
  await frames(3)
 # Capture is a QA session; avoid skipping or altering public entrance flow.
 game.ui.close_overlay()
 game.start_game(false,false)
func route_review()->void:
 var gate:Vector3=game.lairs.entrances[0]
 var interior:Vector3=game.lairs.dragon_points[0]
 var outward:Vector3=(gate-interior);outward.y=0;outward=outward.normalized()
 var start:Vector3=gate+outward*20.0
 relocate(ground(Vector2(start.x,start.z)))
 section("route","GPS ROUTE  /  Actual gameplay from near Hydra Hollow entrance")
 set_drone(false);game.realm.set_time_of_day(19.8);game.set_physics_process(true)
 var target:Vector3=gate-outward*2.0
 var key:=InputEventKey.new();key.keycode=KEY_W;key.physical_keycode=KEY_W;key.pressed=true
 Input.parse_input_event(key)
 var sprint:=InputEventKey.new();sprint.keycode=KEY_CTRL;sprint.physical_keycode=KEY_CTRL;sprint.pressed=true
 Input.parse_input_event(sprint)
 var reached:=false
 for f in range(12*FPS):
  var delta:Vector3=target-game.player_body.position;delta.y=0
  if not reached and delta.length()<1.8:
   reached=true
   key.pressed=false;Input.parse_input_event(key)
   sprint.pressed=false;Input.parse_input_event(sprint)
  if not reached:
   game.camera_yaw=atan2(-delta.x,-delta.z);game.smooth_yaw=game.camera_yaw
  await process_frame
 key.pressed=false;Input.parse_input_event(key)
 sprint.pressed=false;Input.parse_input_event(sprint)
 print("ROUTE PROOF reached=",reached," gate distance=",game.player_body.position.distance_to(gate))
 game.set_physics_process(false)
func walk_review()->void:
 section("gameplay","GAMEPLAY  /  Live player controls, mounted travel, attacks")
 set_drone(false)
 game.set_physics_process(true)
 game._select_class("monster")
 relocate(ground(Vector2(game.realm.path_x(-5),-5)))
 game.realm.set_time_of_day(22.0)
 var keys:=[KEY_W,KEY_CTRL]
 var send:=func(code:int,on:bool):
  var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=on;Input.parse_input_event(e)
 for k in keys:send.call(k,true)
 await frames(5)
 for k in keys:send.call(k,false)
 game.action("mount")
 for k in keys:send.call(k,true)
 await frames(5)
 game.action("jump")
 await frames(3)
 game.action("strike")
 await frames(4)
 for k in keys:send.call(k,false)
 game.action("mount")
 game.action("strike")
 await frames(8)
 print("REVIEW END gameplay ",game.hero.position)
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--segments="):segments.assign(a.trim_prefix("--segments=").split(","))
  if a=="--short-probe":short_probe=true
 if short_probe:
  for k in durations:durations[k]=1
 if segments.is_empty():segments.assign(all_segments)
 game=load("res://main.tscn").instantiate()
 root.add_child(game)
 await process_frame
 if not is_instance_valid(game.realm) or not is_instance_valid(game.ui):
  print("REVIEW FAIL game scene");quit(1);return
 game.start_game(false,false)
 game.set_physics_process(false)
 game.realm.set_quality("medium")
 root.scaling_3d_scale=.72
 game.realm.moon_light.shadow_enabled=false
 game.realm.day_night.set_cycle_enabled(false)
 game.realm.set_time_of_day(22.0)
 drone=Camera3D.new();root.add_child(drone);drone.fov=68;drone.near=.08;drone.far=1400
 layer=CanvasLayer.new();layer.layer=100;root.add_child(layer)
 title=Label.new();layer.add_child(title)
 title.position=Vector2(16,10)
 title.add_theme_font_size_override("font_size",20)
 title.add_theme_color_override("font_color",Color(.98,.88,.64))
 title.add_theme_color_override("font_outline_color",Color(.01,.01,.025))
 title.add_theme_constant_override("outline_size",7)
 for name in segments:
  match name:
   "atlas":
    section(name,"THE FORGOTTEN KINGDOM  /  Actual interactive atlas")
    set_drone(false)
    game.ui.set_navigation(game.hero.position,game.lairs.entrances[0],game.realm,game.hero.rotation.y)
    game.ui.open_overlay("map")
    await frames(3)
    for pin in game.ui.full_map.pins:
     if str(pin.get("poi",""))=="dragon" and Vector2(float(pin.x),float(pin.z)).distance_to(Vector2(game.lairs.entrances[0].x,game.lairs.entrances[0].z))<10.0:
      game.ui.full_map.select_pin(pin);break
    if game.ui.full_map.overview:game.ui.toggle_map_zoom()
    print("ATLAS PROOF ",game.ui.selected_destination," waypoint=",game.ui.get_waypoint()," route nodes=",game.ui.mini_map.active_route.size())
    if game.ui.selected_destination.is_empty() or game.ui.mini_map.active_route.size()<2:
     print("REVIEW FAIL atlas destination or route");quit(1);return
    await frames(9);game.ui.close_overlay();await route_review()
   "overhead":
    section(name,"9.6 × 9.6 KM  /  Whole-world terrain flyover · distant LOD")
    set_drone(true);make_overview();drone.far=24000;drone.fov=47
    game.realm.set_time_of_day(14.0)
    game.realm.atmosphere.fog_enabled=false
    for i in range(12*FPS):
     var t:=float(i)/float(12*FPS-1)
     drone.global_position=Vector3(-3700+7400*t,12500-750*t,2800)
     drone.look_at(Vector3(-600+1200*t,0,0),Vector3(0,0,-1));await drone_tick()
    overview_mesh.queue_free();drone.far=1400;drone.fov=68;game.realm.atmosphere.fog_enabled=true
   "thornwick":await region(name,Vector2(0,0),"THORNWICK  /  Hamlet · gemstone lights · living streets")
   "lamps":
    var lamp:Node3D=game.realm.street_props[0]
    var p:Vector3=lamp.position+Vector3(-signf(lamp.position.x)*.67,2.70,0)
    relocate(ground(Vector2(game.realm.path_x(lamp.position.z),lamp.position.z)));game.realm.set_time_of_day(23.0)
    await camera_slide(name,p+Vector3(1.6,.0,2.0),p+Vector3(1.9,.30,2.7),p,"GEMSTONE STREET LIGHTS  /  Animated multicolour crystal faces")
   "embermere":await region(name,Vector2(46,3020),"EMBERMERE  /  Village")
   "moonwillow":await region(name,Vector2(3020,46),"MOONWILLOW  /  City")
   "gloamreach":await region(name,Vector2(-62,-3020),"GLOAMREACH  /  City")
   "ironhollow":await region(name,Vector2(-3020,-62),"IRONHOLLOW  /  City")
   "palace":
    relocate(ground(Vector2(-2935,-60)));game.realm.set_time_of_day(21.0)
    await orbit(name,ground(Vector2(-2910,-60)),63,36,PI,1.0,"ROYAL PALACE  /  Royal fortress, towers & guard posts",14)
   "keep":
    relocate(ground(Vector2(game.realm.path_x(-204),-204)));game.realm.set_time_of_day(23.0)
    await orbit(name,ground(Vector2(9,-227)),55,32,1.1,-1.75,"OBSIDIAN KEEP  /  Main character’s cliff home",12)
   "ascent":
    relocate(ground(Vector2(game.realm.path_x(-175),-175)));game.realm.set_time_of_day(23.0)
    section(name,"STORM ASCENT  /  Animated cursed road, exposed abyss")
    set_drone(true)
    for f in range(12*FPS):
     var t:=float(f)/float(12*FPS-1)
     var z:float=lerpf(-153.0,-185.0,smoothstep(0.0,1.0,t))
     var next_z:float=z-7.5
     drone.global_position=Vector3(game.realm.path_x(z),game.realm.road_y(z)+4.6,z)
     drone.look_at(Vector3(game.realm.path_x(next_z),game.realm.road_y(next_z)+.5,next_z))
     await drone_tick()
    print("REVIEW END ascent")
   "lake":
    var p:=find_pin("lake",Vector2(-25,119));relocate(ground(p));game.realm.set_time_of_day(23.0)
    await orbit(name,Vector3(-49,0,113),29,8,.0,1.15,"STARFLOW LAKE  /  Animated water, luminous flowers",1)
   "floating":
    var p:=find_pin("floating",Vector2(-64,-59));relocate(ground(p));game.realm.set_time_of_day(23.0)
    await orbit(name,Vector3(-64,59,-59),42,14,-1.6,1.6,"FLOATING CASTLE  /  Celestial architecture",12)
   "mountain":
    var p:=find_pin("eye",Vector2(115,-105));relocate(ground(p));game.realm.set_time_of_day(23.0)
    await orbit(name,ground(Vector2(-74,-153)),45,31,1.02,.6,"CURSED MOUNTAIN  /  The living eye",23)
   "sky":
    await sky_turn(name,[Vector3(.29,.44,-.85),Vector3(-.42,.33,-.85),Vector3(-.64,.36,.68),Vector3(.88,.37,.29)],"CELESTIAL CURSE  /  Sculpted demon moons")
   "blackhole":
    await sky_turn(name,[Vector3(-.06,.85,-.52),Vector3(-.83,.55,.10)],"GALAXIES & BLACK HOLES  /  Animated spirals")
   "clocks":
    await sky_turn(name,[Vector3(.77,.43,-.46),Vector3(.78,.46,-.45)],"LIVING CLOCK  /  Rotating celestial faces")
   "flybys":
    var w=game.battle.faction_war
    var p:Vector3=w.flyby_center
    relocate(ground(Vector2(p.x,p.z)))
    game.realm.set_time_of_day(23.0)
    encounter_mode="flybys"
    section(name,"ASTRAL FLYBYS  /  Winged knight · live aerial pursuit")
    set_drone(true)
    drone.global_position=p+Vector3(18,7,10);drone.look_at(p+Vector3.UP*4)
    for i in range(6):await drone_tick()
    if w.flybys.is_empty():
     print("REVIEW FAIL flying knight missing");quit(1);return
    var flyer:Node3D=w.flybys[0].actor
    for f in range(12*FPS):
     var focus:Vector3=flyer.global_position+Vector3.UP*3.2
     var angle:float=flyer.rotation.y+.85
     drone.global_position=focus+Vector3(14*cos(angle),3.0,14*sin(angle))
     drone.look_at(focus)
     await drone_tick()
    print("REVIEW END flybys knight visible=",flyer.visible)
    encounter_mode=""
   "duel":
    var c:Node3D=game.cursed_colossi
    relocate(ground(Vector2(game.realm.path_x(-208),-208)))
    game.realm.set_time_of_day(23.0);c.active=false;c.force_event()
    encounter_mode="duel"
    await orbit(name,c.view_center,76,29,-1.48,.55,"NINETY-DAY CURSE  /  Real colossus duel",25)
    print("DUEL PROOF ",c.blade_clashes," ",c.punch_impacts," ",c.spell_impacts)
    encounter_mode=""
   "group":
    var w=game.battle.faction_war
    var p:Vector3=w.origin;relocate(p+Vector3(0,0,-15));game.realm.set_time_of_day(23.0)
    w.force_event();encounter_mode="group"
    await orbit(name,p,17,7,.45,1.0,"MONSTER WAR  /  Live group combat and spells",3)
    print("GROUP PROOF ",w.melee_events," ",w.punch_events," ",w.spell_events)
    w.force_show=false;encounter_mode=""
   "red_dragon":await dragon(name,"dragon","EMBER DRAGON  /  Red three-headed boss")
   "white_dragon":await dragon(name,"dragon_frost","FROST DRAGON  /  White dragon boss")
   "black_dragon":await dragon(name,"dragon_onyx","ONYX DRAGON  /  Black dragon boss")
   "hero":await hero_review()
   "gameplay":await walk_review()
 print("REVIEW RECORDING DONE")
 quit(0)
