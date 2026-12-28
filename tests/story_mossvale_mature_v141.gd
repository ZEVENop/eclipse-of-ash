extends SceneTree
## Real world fixture, same seven original giant placements and meshes
## swapped only through Simple mode's material/detail controller.
var g:Node3D
var errors:=0
func _initialize():call_deferred("run")
func frames(n:int):for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("MOSS141_PASS " if ok else "MOSS141_FAIL ")+msg)
 if not ok:errors+=1
func capture(name:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+name+".png")
 RenderingServer.render_loop_enabled=false
func verify_batches(r:Node3D,on:bool)->bool:
 var count:=0
 for rec in r.mossvale_giant_records:
  if rec.has("single"):
   count+=1
   if rec.single.mesh!=(r.mossvale_giant_detail.meshes[rec.kind] if on else rec.old_mesh):return false
  elif rec.small.is_empty():
   count+=rec.giant.size()
   if rec.node.multimesh.mesh!=(r.mossvale_giant_detail.meshes[rec.kind] if on else rec.old_mesh):return false
   if rec.node.multimesh.instance_count!=rec.all.size():return false
  else:
   count+=rec.giant.size()
   if rec.node.multimesh.mesh!=rec.old_mesh:return false
   if rec.node.multimesh.instance_count!=(rec.small.size() if on else rec.all.size()):return false
   if on:
    if not is_instance_valid(rec.get("detail")) or rec.detail.multimesh.instance_count!=rec.giant.size():return false
    if rec.detail.multimesh.mesh!=r.mossvale_giant_detail.meshes[rec.kind]:return false
    # On actual GL, prove all original world transforms are restored.
    if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():
     for j in rec.giant.size():
      if rec.giant[j].origin.distance_to(rec.detail.multimesh.get_instance_transform(j).origin)>.001:return false
     for j in rec.small.size():
      if rec.small[j].origin.distance_to(rec.node.multimesh.get_instance_transform(j).origin)>.001:return false
   elif is_instance_valid(rec.get("detail")) and rec.detail.visible:return false
 return count==14
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 var r:Node3D=g.realm
 var roots:Array[Node3D]=[]
 var initial:Array[Transform3D]=[]
 for n in r.scenery:
  if n.get_meta("mossvale_giant",false):roots.append(n);initial.append(n.transform)
 check(roots.size()==7 and r.mossvale_giant_detail==null,"Legacy menu retains exactly seven original placements and allocates no mature assets")
 var obstacle_count:int=r.obstacles.size()
 var before_batch:int=r.scenery_batches.size()
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(14)
 check(g.campaign.story.simple_knight and g.campaign.chill and r.mossvale_giant_detail!=null and r.mossvale_giant_detail.active,"Actual Simple Chill enables mature original model")
 if r.mossvale_giant_detail==null or not r.mossvale_giant_detail.active:quit(1);return
 var detail:RefCounted=r.mossvale_giant_detail
 var counts:Dictionary=detail.counts()
 print("MOSS141_COUNTS ",counts," base_draws ",before_batch," current_batches ",r.scenery_batches.size())
 check(counts.giant_surfaces==14 and counts.mixed_batch_count<=8 and verify_batches(r,true),"Exactly fourteen original giant surfaces replaced; small meshes and transforms retained")
 var same:=true
 for i in roots.size():
  if roots[i].transform!=initial[i]:same=false
 check(same and r.obstacles.size()==obstacle_count,"All original authored root transforms and obstacle layout exact")
 var tris:=0
 for mesh:Mesh in detail.meshes.values():tris+=mesh.surface_get_array_index_len(0)/3
 print("MOSS141_TRIANGLES ",tris)
 check(tris<=4800 and tris>3500 and detail.cap.albedo_texture!=null and detail.stem.albedo_texture!=null and detail.cap.normal_texture!=null,"Two original embossed surfaces with bounded triangle count and real color/normal maps")
 # Controlled legal original dry route position, then uninterrupted walk.
 var z:float=-100.
 var p:=Vector3(r.path_x(z),r.road_y(z)+.10,z)
 g._teleport(p);g.camera_yaw=PI*.48;g.smooth_yaw=g.camera_yaw;g.pitch=.18;g.smooth_pitch=.18
 r.day_night.set_hour(13.5);r.day_night.set_cycle_enabled(false)
 await frames(100)
 check(absf(detail.cap.emission_energy_multiplier-.10)<.005,"Subdued cap shade in actual sunlit world")
 await capture("01_mature_day")
 g.set_physics_process(false)
 r.set_simple_mossvale(false);r._cull_nearby(g.camera.global_position)
 check(verify_batches(r,false),"Disabling Simple detail restores exact original meshes and batch counts")
 await capture("00_original_day")
 r.set_simple_mossvale(true);r._cull_nearby(g.camera.global_position)
 g.set_physics_process(true)
 g.ui.joystick.axis=Vector2(0.,-.65);g.ui.joystick.active_pointer=-1
 var begin:Vector3=g.player_body.position
 await frames(64);g.ui.joystick.reset();await frames(8)
 var walked:float=g.player_body.position.distance_to(begin)
 print("MOSS141_WALK ",walked)
 check(walked>.55 and g.player_body.is_on_floor(),"Actual continuous joystick walking unchanged by appearance")
 r.day_night.set_hour(22.4);await frames(14);r._cull_nearby(g.camera.global_position)
 check(detail.cap.emission_energy_multiplier>.35,"Muted original purple fantasy glow retained at night")
 await capture("02_mature_night")
 # Closest legal under-cap fixture uses actual authored root, not a
 # separate scene or fabricated scenery. The recorded walking remains real.
 var target:Node3D=roots[0]
 for n in roots:
  if absf(n.position.z+100.)<absf(target.position.z+100.):target=n
 var toward:=Vector3(r.path_x(target.position.z)-target.position.x,0.,0.).normalized()
 var near:=target.position+toward*3.1
 near.y=r.height_at(near.x,near.z)
 if r.legal_position(near) and not is_finite(r.water_surface_at(near.x,near.z)):
  g._teleport(near);g.camera_yaw=atan2(toward.x,toward.z);g.smooth_yaw=g.camera_yaw
  g.pitch=.42;g.smooth_pitch=.42
  r.day_night.set_hour(13.5);await frames(75)
  await capture("02a_real_under_cap")

 r.set_quality("low");await frames(12);r._cull_nearby(g.camera.global_position)
 check(not detail.active and verify_batches(r,false),"Low quality restores original resource without extra giant draws")
 await capture("03_low_original")
 r.set_quality("medium");await frames(16);r._cull_nearby(g.camera.global_position)
 check(detail.active and verify_batches(r,true),"Returning to quality mode restores same mature assets")
 print("MOSS141_RESULT ",errors)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(errors)
