extends SceneTree
# Native Godot viewport diagnostics. All three living moons render using actual
# game materials and active nighttime environment; camera-only inspection.
func _initialize():call_deferred("run")
func run():
 RenderingServer.render_loop_enabled=false
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build();r.set_quality("medium")
 r.day_night.set_cycle_enabled(false);r.set_time_of_day(23.)
 var p:=Vector3(145,r.height_at(145,120)+55.,120.)
 var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.far=720.;cam.fov=35.
 r.update_realm(.1,p)
 var output:=OS.get_environment("LUNAR_OUT")
 for i in range(3):
  # Choose a naturally open-eye instant in the original animation cycle.
  for j in range(25):
   var m:Dictionary=r.moon_constellation.moons[i];var e:Dictionary=m.pivots.EyeLeft
   if e.node.scale.y/e.scale.y>.91:break
   r.update_realm(.12,p)
  var m:Dictionary=r.moon_constellation.moons[i];cam.position=p;cam.look_at(m.root.global_position)
  RenderingServer.render_loop_enabled=true
  for j in range(2):await process_frame;await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image();img.save_png(output+"/living_moon_"+str(i)+".png")
  print("LUNAR50_VIS ",i," ",img.get_size()," phase=",r.moon_constellation.clock)
  RenderingServer.render_loop_enabled=false
 print("LUNAR50_VIS_RESULT 0");quit()
