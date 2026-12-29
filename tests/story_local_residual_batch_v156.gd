extends SceneTree
var g:Node3D
var r:Node3D
var b:Node3D
var fail:=0
var gl:=false
var draws:Dictionary={}
const LOD=preload("res://world/skinned_surface_batches_v103.gd")
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("RESIDUAL156_PASS " if ok else "RESIDUAL156_FAIL ")+msg)
 if not ok:fail+=1
func snap(label:String):
 if not gl:return
 RenderingServer.render_loop_enabled=true
 for i in 8:await process_frame;await RenderingServer.frame_post_draw
 var samples:Array[float]=[]
 for i in 12:
  var started:=Time.get_ticks_usec();await process_frame;await RenderingServer.frame_post_draw;samples.append((Time.get_ticks_usec()-started)/1000.)
 samples.sort();print("RESIDUAL156_HOST_MS ",label," median ",samples[6]," p90 ",samples[10]," samples ",samples)
 var v:=Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME));draws[label]=v
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+label+".png");print("RESIDUAL156_RENDER ",label," ",v.x," ",v.y)
 RenderingServer.render_loop_enabled=false
func evaluate(z:float,yaw:float,label:String):
 var p:=Vector3(r.path_x(z),r.road_y(z),z);g._teleport(p,true);g.camera_yaw=yaw;g.smooth_yaw=yaw;g.pitch=.12;g.smooth_pitch=.12;await frames(20)
 g.process_mode=Node.PROCESS_MODE_DISABLED;r.perf_tier=1;r._apply_perf_tier()
 b.enabled=false;b.sync();await snap(label+"_original")
 b.enabled=true;b.sync();await snap(label+"_batch")
 var active:int=b.active_count;var exact:=true;var saved:=0;var max_error:=0.;var max_normal_error:=0.;var max_tangent_error:=0.;var lod_exact:=true;var derived_vertices:=0;var derived_bytes:=0
 for rec in b.records:
  if rec.active:
   var mesh:Mesh=rec.node.mesh;var data:Array=mesh.surface_get_arrays(0);saved+=rec.parts.size()-1
   if gl:
    var ds:Dictionary=mesh.get("_surfaces")[0];var src:Mesh=rec.parts[0].mesh;var os:Dictionary=src.get("_surfaces")[0]
    var n:int=src.surface_get_array_len(0);var old_lods:Dictionary=LOD._lod_arrays(os,n);var merged_lods:Dictionary=LOD._lod_arrays(ds,data[Mesh.ARRAY_VERTEX].size());var full:=PackedInt32Array()
    derived_vertices+=data[Mesh.ARRAY_VERTEX].size()
    for key in ["vertex_data","attribute_data","index_data","skin_data"]:derived_bytes+=ds.get(key,PackedByteArray()).size()
    for k in range(1,ds.get("lods",[]).size(),2):derived_bytes+=ds.lods[k].size()
    for i in rec.parts.size():LOD._append_indices(full,src.surface_get_arrays(0)[Mesh.ARRAY_INDEX],i*n)
    lod_exact=lod_exact and data[Mesh.ARRAY_INDEX]==full and old_lods.size()==merged_lods.size()
    var ol:Array=old_lods.keys();var ml:Array=merged_lods.keys();ol.sort();ml.sort()
    if ol.size()==ml.size():
     for k in ol.size():
      var joined:=PackedInt32Array()
      for i in rec.parts.size():LOD._append_indices(joined,old_lods[ol[k]],i*n)
      lod_exact=lod_exact and joined==merged_lods[ml[k]]
   for i in rec.parts.size():
    var entry:Dictionary=rec.parts[i];var t:Transform3D=entry.instance_transform;var old:Array=entry.mesh.surface_get_arrays(0);var count:int=old[Mesh.ARRAY_VERTEX].size()
    var original:Transform3D=entry.node.global_transform;var pose:Transform3D=rec.node.global_transform*t
    max_error=maxf(max_error,pose.origin.distance_to(original.origin))
    for k in 3:max_error=maxf(max_error,pose.basis[k].distance_to(original.basis[k]))
    if entry.node.visible or not rec.node.visible or mesh.surface_get_material(0)!=entry.mat:exact=false
    if gl:
     for j in count:
      var actual:Vector3=rec.node.global_transform*data[Mesh.ARRAY_VERTEX][i*count+j];var expected:Vector3=original*old[Mesh.ARRAY_VERTEX][j]
      max_error=maxf(max_error,actual.distance_to(expected))
      for channel in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
       if old[channel]!=null and not old[channel].is_empty() and data[channel][i*count+j]!=old[channel][j]:exact=false
      var expected_normal:Vector3=(t.basis.inverse().transposed()*old[Mesh.ARRAY_NORMAL][j]).normalized();var an:Vector3=data[Mesh.ARRAY_NORMAL][i*count+j];max_normal_error=maxf(max_normal_error,expected_normal.distance_to(an))
      if old[Mesh.ARRAY_TANGENT]!=null and not old[Mesh.ARRAY_TANGENT].is_empty():
       var at:int=4*(i*count+j);var ot:int=4*j;var expected_tangent:Vector3=(t.basis*Vector3(old[Mesh.ARRAY_TANGENT][ot],old[Mesh.ARRAY_TANGENT][ot+1],old[Mesh.ARRAY_TANGENT][ot+2])).normalized();var actual_tangent:=Vector3(data[Mesh.ARRAY_TANGENT][at],data[Mesh.ARRAY_TANGENT][at+1],data[Mesh.ARRAY_TANGENT][at+2]);max_tangent_error=maxf(max_tangent_error,expected_tangent.distance_to(actual_tangent));if data[Mesh.ARRAY_TANGENT][at+3]!=old[Mesh.ARRAY_TANGENT][ot+3]:exact=false
    if max_error>.0001:exact=false
 check(exact and active>0,"Actual camera " +label+" retains all source transforms/materials exactly")
 if gl:
  # Native normals/tangents are octahedrally packed; a 0.001 chord distance
  # corresponds to <0.058 degrees, well below visible material precision.
  print("RESIDUAL156_ATTRIBUTES ",label," lod_exact ",lod_exact," normal_error ",max_normal_error," tangent_error ",max_tangent_error," derived_vertices ",derived_vertices," derived_bytes ",derived_bytes)
  check(lod_exact and max_normal_error<.001 and max_tangent_error<.001,"All source triangle/LOD indices and normal/tangent channels retained within compression precision at "+label)
 print("RESIDUAL156_COUNTS ",label," active ",active," saved ",saved," max_error ",max_error)
 if gl:check(draws[label+"_batch"].x<draws[label+"_original"].x,"Actual camera draw submissions reduced at "+label)
 b.enabled=false;b.sync();await snap(label+"_restored")
 if gl:check(draws[label+"_restored"]==draws[label+"_original"],"Exact original draw/triangle restoration at "+label)
 b.enabled=true;b.sync();g.process_mode=Node.PROCESS_MODE_INHERIT
func run():
 root.size=Vector2i(960,540);gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8);r=g.realm
 check(not is_instance_valid(r.nearby_building_batches),"Legacy startup does not allocate residual batches")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(18)
 check(not is_instance_valid(r.nearby_building_batches),"Desktop Simple startup remains allocation-free")
 r.set_quality("medium",true);b=r.nearby_building_batches
 check(is_instance_valid(b) and b.sources>=12 and b.records.size()>=3,"Actual repeated original building parts batched")
 if not is_instance_valid(b) or b.records.is_empty():quit(1);return
 r.day_night.set_cycle_enabled(false);r.day_night.set_hour(13.5)
 await evaluate(12.,0.,"00_hamlet")
 await evaluate(-21.,PI,"01_south")
 var original_obstacles:int=r.obstacles.size();var orig:Vector3=g.player_body.global_position
 g.ui.joystick.axis=Vector2(0.,-.73);g.ui.joystick.active_pointer=-1;await frames(78);g.ui.joystick.reset();await frames(10)
 check(g.player_body.global_position.distance_to(orig)>.5 and g.player_body.is_on_floor() and r.obstacles.size()==original_obstacles,"Actual continuous walking and original obstacle index retained")
 var rec:Dictionary=b.records[0];var root_node:Node3D=rec.parts[0].root;var before:bool=root_node.visible;root_node.hide();b.sync();check(not rec.active and rec.parts[0].node.visible,"Mixed parent visibility falls back to exactly original source culling")
 root_node.visible=before;b.sync();r.set_quality("low",true);check(b.active_count==0,"Original Low restores every source")
 r.set_quality("high",true);check(b.active_count==0,"Original High restores every source")
 r.set_quality("medium",false);check(b.active_count==0,"Desktop remains original")
 r.set_quality("medium",true);r.set_simple_building_batch(false);check(b.active_count==0,"Legacy restored without touching originals")
 print("RESIDUAL156_RESULT ",fail);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fail)
