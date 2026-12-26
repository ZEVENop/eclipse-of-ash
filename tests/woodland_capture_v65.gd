extends SceneTree
func _initialize():call_deferred("run")
func snap(path:String)->void:
 for i in range(3):
  await process_frame
  await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(path)
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(1280,720)
 var out:String=OS.get_environment("WOODLAND_CAPTURE_OUT")
 if out.is_empty():quit(1);return
 DirAccess.make_dir_recursive_absolute(out)
 RenderingServer.render_loop_enabled=false
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 r.set_quality("medium",true);r.day_night.set_cycle_enabled(false);r.set_time_of_day(15.5)
 var s:Node3D=r.expanse
 var target:=Vector3(610.636,0.,134.0403);target.y=r.height_at(target.x,target.z)
 var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.far=500.;cam.fov=70.
 RenderingServer.render_loop_enabled=true
 for shot in range(2):
  var p:=target+(Vector3(-22.,0.,20.) if shot==0 else Vector3(20.,0.,10.))
  p.y=r.height_at(p.x,p.z)+(3.5 if shot==0 else 2.3)
  s.ensure_at(p);r.update_realm(.25,p);s._update_tree_shadows(p)
  cam.position=p;cam.look_at(target+Vector3.UP*4.)
  await snap(out+"/forest_"+str(shot)+".png")
  print("WOOD65_CAPTURE ",shot," pos=",p," target=",target," native_shadows=",s.shadow_tree_count)
 print("WOOD65_CAPTURE_RESULT 0")
 quit()
