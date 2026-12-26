extends SceneTree
func _initialize():call_deferred("run")
func snap(path:String)->void:
 for i in range(3):
  await process_frame
  await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(path)
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 var out:String=OS.get_environment("WOODLAND_CAPTURE_OUT")
 if out.is_empty():quit(1);return
 DirAccess.make_dir_recursive_absolute(out)
 root.size=Vector2i(960,540)
 RenderingServer.render_loop_enabled=false
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 r.set_quality("medium",true);r.day_night.set_cycle_enabled(false);r.set_time_of_day(14.3)
 var s:Node3D=r.expanse
 var at:=Vector3(610.636,0.,134.0403);at.y=r.height_at(at.x,at.z)
 var p:=at+Vector3(3.4,0.,1.5);p.y=r.height_at(p.x,p.z)+1.8
 s.ensure_at(p);r.update_realm(.25,p);s._update_tree_shadows(p)
 var tree:MultiMeshInstance3D=s.tiles[s._key(at)].node.get_node("AncientWildernessTrunks")
 if tree.material_override!=s.bark_near:print("BARK66_CAPTURE_FAIL detail not selected");quit(1);return
 var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.far=140.;cam.fov=55.;cam.position=p;cam.look_at(at+Vector3.UP*1.7)
 RenderingServer.render_loop_enabled=true
 tree.material_override=s.bark
 await snap(out+"/native_bark_off.png")
 var before_draw:float=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME);var before_tri:float=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
 tree.material_override=s.bark_near
 await snap(out+"/native_bark_on.png")
 print("BARK66_CAPTURE_RESULT 0 draw=",before_draw,"->",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",before_tri,"->",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 quit()
