extends SceneTree
var g:Node3D
var errors:=0
var renders:Dictionary={}
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("WIND145_PASS " if ok else "WIND145_FAIL ")+msg)
 if not ok:errors+=1
func capture(tag:String)->Image:
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return null
 RenderingServer.render_loop_enabled=true
 for i in 3:
  await process_frame;await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 im.save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 var d:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
 var p:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
 renders[tag]=Vector2i(d,p)
 print("WIND145_RENDER ",tag," ",d," ",p)
 RenderingServer.render_loop_enabled=false
 return im
func run():
 root.size=Vector2i(960,540)
 var real_gl:=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(9)
 var r:Node3D=g.realm;var t:Node3D=r.terrain_fill;var s:Node3D=r.expanse
 check(t.canopy_wind_material==null and s.canopy_wind_material==null and not t.simple_canopy_requested,"Legacy startup uses only exact original forest materials")
 var original:StandardMaterial3D=t.tree_leaf_material
 var initial_obstacles:int=r.obstacles.size()
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(17)
 check(g.campaign.story.simple_knight and g.campaign.chill and t.simple_canopy_requested and s.simple_canopy_requested,"Actual Simple Chill enables both forest systems")
 check(t.canopy_wind_material.get_shader_parameter("twig_atlas")==original.albedo_texture and s.canopy_wind_material.get_shader_parameter("twig_atlas")==s.leaf.albedo_texture,"Original licensed atlas, UVs and alpha retained in both shaders")
 r.day_night.set_hour(13.5);r.day_night.set_cycle_enabled(false)
 var z:float=-98.;g._teleport(Vector3(r.path_x(z),r.road_y(z)+.1,z))
 g.camera_yaw=0.;g.smooth_yaw=0.
 await frames(90)
 var chosen:Dictionary={}
 var best:=INF
 var near_count:=0;var far_ok:=true
 for group in t.groups:
  if not group.get("canopy",false):continue
  var node:MultiMeshInstance3D=group.node
  if node.visible and node.multimesh.mesh==group.tree_near:
   if node.material_override==t.canopy_wind_material:near_count+=1
   var dist:float=group.center.distance_to(g.player_body.global_position)
   if dist<best:chosen=group;best=dist
  elif node.material_override!=original:far_ok=false
 check(not chosen.is_empty() and near_count>0 and far_ok,"Only real visible near central LOD batches use wind, far uses original")
 print("WIND145_CENTRAL ",near_count," chosen_distance ",best)
 var n:MultiMeshInstance3D=chosen.node
 var mm:MultiMesh=n.multimesh
 var old_mesh:Mesh=mm.mesh
 var count:int=mm.instance_count
 var initial_clock:float=t.canopy_wind_material.get_shader_parameter("wind_clock")
 await frames(12)
 check(float(t.canopy_wind_material.get_shader_parameter("wind_clock"))>initial_clock+.10,"Actual continuous gameplay advances the wind uniform")
 var cam:Camera3D=g.camera
 var at:Vector3=chosen.center
 if real_gl and count>0:
  var tr:Transform3D=mm.get_instance_transform(0)
  at=n.to_global(tr.origin)
 var saved_cam:Transform3D=cam.global_transform
 g.process_mode=Node.PROCESS_MODE_DISABLED
 cam.global_position=at+Vector3(5.8,3.1,5.5)
 cam.look_at(at+Vector3.UP*5.4)
 t.set_simple_canopy(false);t.update_visibility(cam.global_position)
 await capture("00_original_canopy")
 t.set_simple_canopy(true);t.update_visibility(cam.global_position)
 t.update_canopy_wind_time(.25)
 var first:=await capture("01_wind_a")
 t.update_canopy_wind_time(1.45)
 var second:=await capture("02_wind_b")
 var changed:=0
 if real_gl:
  var a:=first.get_data();var b:=second.get_data()
  for i in range(0,mini(a.size(),b.size()),4):
   if absi(int(a[i])-int(b[i]))+absi(int(a[i+1])-int(b[i+1]))+absi(int(a[i+2])-int(b[i+2]))>18:changed+=1
  print("WIND145_PIXEL_DIFF ",changed)
  check(changed>45,"Actual rendered foliage silhouette changes across distinct wind clocks")
  check(renders["00_original_canopy"]==renders["01_wind_a"] and renders["01_wind_a"]==renders["02_wind_b"],"Actual frozen camera uses the same draw calls and triangle counts")
 cam.global_transform=saved_cam;g.process_mode=Node.PROCESS_MODE_INHERIT
 t.update_visibility(cam.global_position)
 check(n.multimesh==mm and mm.instance_count==count and mm.mesh==old_mesh and r.obstacles.size()==initial_obstacles,"Original near mesh, instance buffer, count and obstacles exact")
 var origin:Vector3=g.player_body.position
 g.ui.joystick.axis=Vector2(0.,-.54);g.ui.joystick.active_pointer=-1
 await frames(63);g.ui.joystick.reset();await frames(6)
 var walked:float=g.player_body.position.distance_to(origin)
 print("WIND145_WALK ",walked)
 check(walked>.4 and g.player_body.is_on_floor(),"Actual uninterrupted physical walking remains")
 # The original streaming forest is material-only, including loaded cells.
 var p:=Vector3(610.636,0.,134.0403);p.y=r.height_at(p.x,p.z)
 s.ensure_at(p);s._update_tree_lod(p)
 var tile:Dictionary=s.tiles[s._key(p)]
 var crown:MultiMeshInstance3D=tile.node.get_node_or_null("AncientWildernessCanopy")
 var wood:MultiMeshInstance3D=tile.node.get_node_or_null("AncientWildernessTrunks")
 check(crown!=null and wood!=null and crown.material_override==s.canopy_wind_material and crown.multimesh.mesh==s.leaf_mesh and wood.material_override==s.bark_near,"Actual current streamed physical cell only near crown receives wind")
 var stream_mm:MultiMesh=crown.multimesh;var stream_count:int=stream_mm.instance_count
 r.set_quality("low");t.update_visibility(chosen.center);s._update_tree_lod(p)
 check(n.material_override==original and crown.material_override==s.leaf and crown.multimesh.mesh==s.leaf_far and stream_mm.instance_count==stream_count,"Low restores exact original materials and original lower LOD")
 r.set_quality("medium",true);r.perf_tier=2;t.update_visibility(chosen.center);s._update_tree_lod(p)
 check(n.material_override==original and crown.material_override==s.leaf,"Mobile pressure restores exact original shaders")
 r.perf_tier=0;t.update_visibility(chosen.center);s._update_tree_lod(p)
 check(n.material_override==t.canopy_wind_material and crown.material_override==s.canopy_wind_material and stream_mm==crown.multimesh,"Medium recovery restores actual near wind without rebuilding instances")
 r.set_simple_canopy(false);t.update_visibility(chosen.center);s._update_tree_lod(p)
 check(n.material_override==original and crown.material_override==s.leaf,"Disabling Simple feature restores exact shared legacy resources")
 print("WIND145_RESULT ",errors)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(errors)
