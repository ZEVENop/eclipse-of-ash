extends SceneTree
const GroundDetail=preload("res://world/ground_detail_v24.gd")
func _initialize():call_deferred("run")
func snap(label:String)->void:
 for i in range(3):
  await process_frame
  await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v61/"+label+".png")
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540)
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://QA/v61"))
 RenderingServer.render_loop_enabled=false
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 r.set_quality("medium",true);r.day_night.set_cycle_enabled(false);r.set_time_of_day(15.5)
 var s:Node3D=r.expanse;var initial:=Vector3(-470.,r.height_at(-470.,-180.),-180.);s.ensure_at(initial)
 var choose:=Vector3.INF;var min_dist:=INF
 var batch:MultiMeshInstance3D
 for item in s.tiles.values():
  if not bool(item.near):continue
  var n:Node3D=item.node;var m:=n.get_node_or_null("WeatheredOutcropBatches") as MultiMeshInstance3D
  if m==null:continue
  for t in m.get_meta("source_instance_origins",[]):
   var v:Vector3=n.position+t;var dist:=Vector2(v.x-initial.x,v.z-initial.z).length_squared()
   if dist<min_dist:min_dist=dist;choose=v;batch=m
 if not choose.is_finite():print("BOULDER61_CAPTURE_FAIL no rock");quit(1);return
 var camera:=Camera3D.new();root.add_child(camera);camera.current=true;camera.far=620;camera.fov=66
 var p:=choose+Vector3(5.,0.,5.);p.y=r.height_at(p.x,p.z)+2.4
 camera.position=p;camera.look_at(choose+Vector3.UP*.55)
 r.update_realm(.25,p);s._update_tree_shadows(p)
 RenderingServer.render_loop_enabled=true
 var native_mesh:Mesh=batch.multimesh.mesh;var native_mat:Material=batch.material_override
 batch.multimesh.mesh=GroundDetail.weathered_rock();batch.material_override=s._make_prop_material("res://assets/pbr/rocks_ground_02_diff.jpg",Color(.69,.70,.74))
 await snap("native_boulder_before")
 batch.multimesh.mesh=native_mesh;batch.material_override=native_mat
 await snap("native_boulder_after")
 print("BOULDER61_CAPTURE_RESULT 0 actual_tris=",native_mesh.get_faces().size()/3," camera=",p," rock=",choose)
 quit()
