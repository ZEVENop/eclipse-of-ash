extends SceneTree
var g:Node3D
var errors:=0
var renders:Dictionary={}
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("BARK144_PASS " if ok else "BARK144_FAIL ")+msg)
 if not ok:errors+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 for i in 3:
  await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 var d:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
 var t:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
 renders[tag]=Vector2i(d,t)
 print("BARK144_RENDER ",tag," ",d," ",t)
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 var r:Node3D=g.realm
 check(r.mature_face_bark==null,"Legacy startup has original unmodified materials")
 var tree_count:=0
 var tree:Node3D
 for n in r.landmarks:
  if str(n.get_meta("static_asset_path","")).get_file()=="face_tree.glb":
   tree_count+=1
   if not is_instance_valid(tree):tree=n
 var counts:int=r.face_tree_draw_batches.groups.size()
 var obstacles:int=r.obstacles.size()
 var old_meshes:Array[Mesh]=[]
 for b in r.face_tree_draw_batches.groups:old_meshes.append(b.batch.multimesh.mesh)
 var eye:Node3D=tree.find_child("TreeEyeLeft",true,false)
 var iris:MeshInstance3D=tree.find_child("TreeEyeLeft_Iris",true,false)
 var old_iris:Material=iris.get_active_material(0)
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 var b:RefCounted=r.mature_face_bark
 check(g.campaign.story.simple_knight and g.campaign.chill and b.active,"Actual Simple Chill activates the mature materials")
 print("BARK144_COUNTS ",tree_count," ",b.source_records.size()," ",b.batch_records.size()," ",b.replacements.size()," ",counts)
 check(tree_count==13 and b.source_records.size()==78 and b.batch_records.size()==12 and b.replacements.size()==2,"All original tree bark and lids refined; only two shared replacement materials")
 var mats_ok:=true
 for record in b.source_records:
  if record.n.get_active_material(record.surface)!=record.new:mats_ok=false
 for record in b.batch_records:
  if record.mesh.surface_get_material(record.surface)!=record.new:mats_ok=false
 check(mats_ok,"Actual original visible batch/source surfaces use replacements")
 check(iris.get_active_material(0)==old_iris and r.obstacles.size()==obstacles,"Original irises and obstacles remain identical")
 var z:float=tree.global_position.z
 var x:float=r.path_x(z)
 g._teleport(Vector3(x,r.road_y(z)+.10,z))
 var toward:Vector3=tree.global_position-g.player_body.global_position
 g.camera_yaw=atan2(-toward.x,-toward.z);g.smooth_yaw=g.camera_yaw
 r.day_night.set_hour(13.4);r.day_night.set_cycle_enabled(false)
 await frames(100)
 r._cull_nearby(g.camera.global_position)
 r.time=0.;r._update_living_faces(0.);r.face_tree_draw_batches.sync(true)
 check(tree.is_visible_in_tree() and eye.scale.y>.95,"Actual selected living tree visible and eye open")
 g.process_mode=Node.PROCESS_MODE_DISABLED
 b.set_requested(false);await capture("00_original_bark")
 b.set_requested(true);await capture("01_mature_bark")
 var old_cam:Transform3D=g.camera.global_transform
 var focus:Vector3=eye.global_position+tree.global_transform.basis.x*.32
 g.camera.global_position=focus+tree.global_transform.basis.z.normalized()*4.6+Vector3.UP*.13
 g.camera.look_at(focus)
 b.set_requested(false);await capture("02_original_face_close")
 b.set_requested(true);await capture("03_mature_face_close")
 g.camera.global_transform=old_cam
 g.process_mode=Node.PROCESS_MODE_INHERIT
 check(r.face_tree_draw_batches.groups.size()==counts,"No new source/batch draw groups")
 var same:=true
 for i in old_meshes.size():
  if r.face_tree_draw_batches.groups[i].batch.multimesh.mesh!=old_meshes[i]:same=false
 check(same,"All actual batch mesh resources preserved exactly")
 r.time=PI/2./.74;r._update_living_faces(0.);r.face_tree_draw_batches.sync(true)
 var closed:float=eye.scale.y
 r.time=0.;r._update_living_faces(0.);r.face_tree_draw_batches.sync(true)
 check(closed<.1 and eye.scale.y>.95,"Original real eyelid/eye blink remains active")
 r.set_quality("low");r._cull_nearby(g.camera.global_position)
 var restored:=true
 for record in b.source_records:
  if record.n.get_surface_override_material(record.surface)!=record.old:restored=false
 for record in b.batch_records:
  if record.mesh.surface_get_material(record.surface)!=record.old:restored=false
 check(not b.active and restored,"Low restores every exact original material and normal cost")
 r.set_quality("medium",true);r._cull_nearby(g.camera.global_position)
 check(b.active and not b.detail_normals,"Mobile medium enables color only, no additional normal sample")
 r.perf_tier=3;r._cull_nearby(g.camera.global_position)
 check(not b.active,"Mobile pressure restores original materials")
 r.set_quality("medium",false);r._cull_nearby(g.camera.global_position)
 r.day_night.set_hour(22.2);await frames(25);await capture("04_mature_night")
 print("BARK144_RESULT ",errors)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(errors)
