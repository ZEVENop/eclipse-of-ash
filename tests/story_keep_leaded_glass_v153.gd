extends SceneTree
var g:Node3D
var castle:Node3D
var failures:=0
var gl:=false
const KEYS:=["glass_blue","glass_violet","glass_amber"]
const BASE_COLORS:=[Color(.13,.24,.43),Color(.26,.13,.36),Color(.59,.26,.09)]
const BASE_EMISSION:=[Color(.10,.19,.37),Color(.20,.10,.32),Color(.51,.21,.07)]
const BASE_ENERGY:=[.40,.41,.40]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("GLASS153_PASS " if ok else "GLASS153_FAIL ")+msg)
 if not ok:failures+=1
func capture_scene(name:String)->Vector2i:
 if not gl:return Vector2i.ZERO
 RenderingServer.render_loop_enabled=true
 for i in range(4):await process_frame;await RenderingServer.frame_post_draw
 var v:=Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+name+".png")
 print("GLASS153_RENDER ",name," ",v.x," ",v.y)
 RenderingServer.render_loop_enabled=false
 return v
func exact_prop(a:Variant,b:Variant)->bool:
 if a is Color:return a.is_equal_approx(b)
 if a is float:return is_equal_approx(a,b)
 return a==b
func expected(active:bool)->bool:
 if castle.mature_finish_active!=active:return false
 var records:Dictionary=castle.mature_finish if active else castle.original_finish
 for key in KEYS:
  for prop in records[key]:
   if not exact_prop(castle.mats[key].get(prop),records[key][prop]):return false
 return true
func apply_baseline()->void:
 for i in range(KEYS.size()):
  var m:StandardMaterial3D=castle.mats[KEYS[i]]
  m.albedo_texture=null;m.albedo_color=BASE_COLORS[i];m.emission=BASE_EMISSION[i];m.emission_energy_multiplier=BASE_ENERGY[i]
func restore_mature()->void:
 for key in KEYS:
  for prop in castle.mature_finish[key]:castle.mats[key].set(prop,castle.mature_finish[key][prop])
func freeze_view(side:float):
 var z:float=-8.0
 g.camera.global_position=castle._world(Vector3(side*3.7,4.8,z))
 g.camera.look_at(castle._world(Vector3(side*9.47,4.8,z)),Vector3.UP)
func run():
 root.size=Vector2i(960,540);gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8);castle=g.castle
 check(not castle.mature_finish_active and castle.original_finish.is_empty() and castle.mats.glass_blue.albedo_texture==null,"Original legacy glass has no new allocations")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(16)
 g.realm.set_quality("medium",true);g.realm.day_night.set_cycle_enabled(false);g.realm.day_night.set_hour(16.)
 var unique:Dictionary={}
 var all_mips:=true
 for key in KEYS:
  var m:StandardMaterial3D=castle.mats[key]
  if m.albedo_texture:
   unique[m.albedo_texture.get_instance_id()]=true
   var decoded:Image=m.albedo_texture.get_image()
   if decoded==null or decoded.get_width()!=256 or decoded.get_height()!=512 or not decoded.has_mipmaps():all_mips=false
 check(expected(true) and unique.size()==3 and all_mips,"Actual Simple medium three shared imported 256x512 mipmapped original textures")
 var meshes:Dictionary={};var shapes:Dictionary={};var lights:Dictionary={};var glass_nodes:=0
 for r in castle.glass_batches:
  meshes[r.node.get_instance_id()]=r.node.mesh
  for n in r.originals:meshes[n.get_instance_id()]=n.mesh;glass_nodes+=1
 for body in [castle.wall_body,castle.floor_body]:
  for n in body.get_children():
   if n is CollisionShape3D:shapes[n.get_instance_id()]=n.shape
 for l in castle.torches:lights[l.get_instance_id()]=[l.light_color,l.omni_range,l.shadow_enabled]
 check(glass_nodes>10 and castle.glass_batches.size()==3 and shapes.size()==70 and lights.size()==28,"Original three shared glass batches and original collision/light counts")
 g._teleport(castle._world(Vector3(2.0,castle.LOWER_Y,-8.0)),true);g.camera_yaw=-PI/2.;g.smooth_yaw=-PI/2.;g.pitch=.42;g.smooth_pitch=.42;await frames(20)
 check(g.grounded and castle.contains_point(g.player_body.position),"Actual legal lower hall fixture")
 g.set_physics_process(false);castle.set_process(false);g.process_mode=Node.PROCESS_MODE_DISABLED
 apply_baseline();var a:=await capture_scene("00_original_gameplay");restore_mature();var b:=await capture_scene("01_mature_gameplay")
 if gl:check(a==b,"Frozen actual game camera: no draw or triangle increase")
 freeze_view(1.);apply_baseline();var c:=await capture_scene("02_original_window");restore_mature();var d:=await capture_scene("03_leaded_window");apply_baseline();var e:=await capture_scene("04_restored_window");restore_mature()
 if gl:check(c==d and d==e,"Frozen same window close-up: identical geometry and draw count")
 check(expected(true),"Mature materials restored exactly after controlled comparison")
 var intact:=true
 for r in castle.glass_batches:
  if meshes.get(r.node.get_instance_id())!=r.node.mesh:intact=false
  for n in r.originals:
   if meshes.get(n.get_instance_id())!=n.mesh:intact=false
 for body in [castle.wall_body,castle.floor_body]:
  for n in body.get_children():
   if n is CollisionShape3D and shapes.get(n.get_instance_id())!=n.shape:intact=false
 for l in castle.torches:
  if lights.get(l.get_instance_id())!=[l.light_color,l.omni_range,l.shadow_enabled]:intact=false
 check(intact,"Original glass meshes and every collider/light retained")
 g.realm.set_quality("low",true);castle._update_mature_finish();check(expected(false) and castle.mats.glass_blue.albedo_texture==null,"Low restores exact original untextured glass")
 g.realm.set_quality("medium",true);castle._update_mature_finish();check(expected(true),"Medium restores cached original art")
 g.realm.perf_tier=3;castle._update_mature_finish();check(expected(false),"Mobile rendering pressure restores original materials")
 g.realm.set_quality("medium");castle._update_mature_finish();check(expected(true),"Medium recovery restores exact cached textures")
 castle.set_simple_mature_interior(false);check(expected(false),"Legacy mode restores identical original resource values")
 castle.set_simple_mature_interior(true);g.process_mode=Node.PROCESS_MODE_INHERIT;g.set_physics_process(true);castle.set_process(true);await frames(5)
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=.13;g.smooth_pitch=.13
 var p:Vector3=g.player_body.global_position;g.ui.joystick.axis=Vector2(0.,-.73);g.ui.joystick.active_pointer=-1;await frames(70);g.ui.joystick.reset();await frames(10)
 var moved:float=g.player_body.global_position.distance_to(p);print("GLASS153_WALK ",moved)
 check(moved>.5 and g.grounded and castle.contains_point(g.player_body.position),"Actual existing hallway remains continuously walkable")
 print("GLASS153_RESULT ",failures);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
