extends SceneTree
var failures:=0
var g:Node3D
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("SHORE139_PASS " if ok else "SHORE139_FAIL ")+msg)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(15)
 var r=g.realm;var lake=r.retro_world.moon_lake;var flora=lake.shore_flora
 check(lake.wet_area>2600. and lake.water.mesh.get_surface_count()==1,"Existing connected lake area and single mesh preserved")
 check(flora.groups.size()==2 and not flora.visible,"Distant lake vegetation costs no visible draws")
 # Controlled dry bank camera fixture. Real geometry and all legal positions.
 var q=Vector3(-19.,r.height_at(-19.,132.),132.)
 g._teleport(q);g.camera_yaw=PI*.5;g.smooth_yaw=g.camera_yaw
 r.set_time_of_day(15.5);r.day_night.set_cycle_enabled(false)
 # The normal 0.14s realm process updates amortized cells; no test injection.
 await frames(210)
 print("SHORE139_METRICS count ",flora.count," cells ",flora.generated_cells," max_sampling_us ",flora.largest_generation_us," quality ",r.quality)
 check(flora.visible and flora.count>45 and flora.count<=635 and flora.groups.size()==2,"Actual instanced shoreline grass and flowers visible within budget")
 var legal:=true
 for inst in flora.groups:
  for i in inst.multimesh.instance_count:
   var p=inst.multimesh.get_instance_transform(i).origin
   if is_finite(r.water_surface_at(p.x,p.z)) or not r.legal_position(p):legal=false
 check(legal,"All actual placed foliage sits only on legal dry ground")
 var day_plant=float(r.retro_world.flower_mat.get_shader_parameter("blossom_daylight"))
 check(day_plant>.65,"Original star blossom geometry now uses natural daylight petals")
 await capture("01_shore_day")
 r.set_time_of_day(22.7);await frames(25)
 var night_plant=float(r.retro_world.flower_mat.get_shader_parameter("blossom_daylight"))
 check(night_plant<.25,"Original star blossoms keep restrained lunar glow at night")
 await capture("02_shore_night")
 r.set_quality("low");await frames(140)
 check(flora.count<=195 and flora.groups.size()==2,"Low mode lowers visible instanced budget")
 await capture("03_shore_low")
 g._teleport(Vector3(r.path_x(-18.),r.road_y(-18.),-18.));await frames(24)
 check(not flora.visible,"Leaving lake hides both vegetation draw batches")
 print("SHORE139_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
