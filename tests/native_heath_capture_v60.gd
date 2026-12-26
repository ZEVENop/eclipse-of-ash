extends SceneTree
func _initialize():call_deferred("run")
func snap(label:String)->void:
 for i in range(2):
  await process_frame
  await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 img.save_png("res://QA/v60/"+label+".png")
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540)
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://QA/v60"))
 RenderingServer.render_loop_enabled=false
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 r.set_quality("medium",true);r.day_night.set_cycle_enabled(false);r.set_time_of_day(15.5)
 var s:Node3D=r.expanse;var initial:=Vector3(-470.,r.height_at(-470.,-180.),-180.);s.ensure_at(initial)
 var choose:=Vector3.INF;var min_dist:=INF
 for item in s.tiles.values():
  if not bool(item.near):continue
  var n:Node3D=item.node
  for t:Transform3D in n.get_meta("native_living_tree_roots",[]):
   var v:=n.position+t.origin;var dist:=Vector2(v.x-initial.x,v.z-initial.z).length_squared()
   if dist<min_dist:min_dist=dist;choose=v
 if not choose.is_finite():print("HEATH60_CAPTURE_FAIL no tree");quit(1);return
 var camera:=Camera3D.new();root.add_child(camera);camera.current=true;camera.far=620;camera.fov=72
 var p:=choose+Vector3(10.,0.,8.);p.y=r.height_at(p.x,p.z)+2.5
 camera.position=p;camera.look_at(choose+Vector3.UP*2.)
 r.update_realm(.25,p);s._update_tree_shadows(p)
 var count:int=s.shadow_tree_count
 var a:MultiMeshInstance3D=s.tree_shadow_wood;var b:MultiMeshInstance3D=s.tree_shadow_leaf
 if count==0:print("HEATH60_CAPTURE_FAIL no shadow roots");quit(1);return
 RenderingServer.render_loop_enabled=true
 s.material.set_shader_parameter("heath_variation",0.0)
 await snap("native_heath_before")
 s.material.set_shader_parameter("heath_variation",1.0)
 await snap("native_heath_after")
 print("HEATH60_CAPTURE_RESULT 0 count=",count," hero_cam=",p," target=",choose," shadows=",r.moon_light.shadow_enabled)
 quit()
