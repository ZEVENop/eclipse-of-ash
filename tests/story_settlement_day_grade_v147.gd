extends SceneTree
var g:Node3D
var failures:=0
var draws:Dictionary={}
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("HOUSE147_PASS " if ok else "HOUSE147_FAIL ")+msg)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 for i in 3:await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 var d:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
 var p:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
 draws[tag]=Vector2i(d,p)
 print("HOUSE147_RENDER ",tag," ",d," ",p)
 RenderingServer.render_loop_enabled=false
func exact_restore(h:RefCounted)->bool:
 for d in h.central:
  if d.material.albedo_color!=d.original:return false
 for d in h.compact_ground:
  if d.material.albedo_color!=d.original:return false
 for d in h.compact:
  if d.node.material_override!=d.old:return false
 return true
func actual_grade(h:RefCounted)->bool:
 for d in h.central:
  if not d.material.albedo_color.is_equal_approx(d.grade):return false
 for d in h.compact_ground:
  if not d.material.albedo_color.is_equal_approx(d.grade):return false
 for d in h.compact:
  if d.node.material_override!=d.new:return false
 return true
func run():
 root.size=Vector2i(960,540)
 var real_gl:=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 var r:Node3D=g.realm
 check(r.settlement_day_grade==null,"Legacy startup has no new house material state")
 var original_sky:ShaderMaterial=r.day_night.sky_shader
 var collisions:int=r.obstacles.size()
 var original_house_count:int=g.villages.house_positions.size()
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(18)
 var h:RefCounted=r.settlement_day_grade
 check(g.campaign.story.simple_knight and g.campaign.chill and h!=null and h.requested,"Actual Simple Chill enables only settlement daylight grading")
 if h==null:quit(1);return
 print("HOUSE147_COUNTS central ",h.central.size()," compact ",h.compact.size()," shared ",h.compact_materials.size()," houses ",original_house_count," compact_ground ",h.compact_ground.size())
 check(h.central.size()>=4 and h.compact.size()>20 and h.compact_materials.size()<h.compact.size() and h.compact_ground.size()==2,"Existing shared central variants and actual compact house batches selected")
 var original_textures:Array[Texture2D]=[]
 var original_roughness:Array[Texture2D]=[]
 var material_set:Dictionary={}
 for d in h.central:
  original_textures.append(d.material.albedo_texture);original_roughness.append(d.material.roughness_texture);material_set[d.material]=true
 var batch_count:=0
 var old_meshes:Array[Mesh]=[]
 for record in r.scenery_batches:
  var mesh:Mesh=record.node.multimesh.mesh
  old_meshes.append(mesh)
  for i in mesh.get_surface_count():
   if material_set.has(mesh.surface_get_material(i)):batch_count+=1
 print("HOUSE147_BATCH_SURFACES ",batch_count)
 check(batch_count==8,"Actual central rendered batch material references use the grade, not only hidden source houses")
 var window_materials:Array[Dictionary]=[]
 for m in r.grounded_materials.values():
  if m.resource_name.to_lower().contains("glass") or m.emission_enabled:
   window_materials.append({"m":m,"color":m.albedo_color,"emission":m.emission,"energy":m.emission_energy_multiplier})
 r.day_night.set_hour(13.5);r.day_night.set_cycle_enabled(false)
 var z:=30.0;g._teleport(Vector3(r.path_x(z),r.road_y(z)+.1,z))
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=.10;g.smooth_pitch=.10
 await frames(55)
 var bright:bool=actual_grade(h)
 check(bright and h.amount==1.,"Full daylight uses exact muted variants, existing texture resources")
 var saved_camera:Transform3D=g.camera.global_transform
 g.process_mode=Node.PROCESS_MODE_DISABLED
 r.set_simple_settlement_grade(false,g.villages);await capture("00_original_hamlet")
 check(exact_restore(h),"Mode off restores all original color and override values")
 r.set_simple_settlement_grade(true,g.villages);await capture("01_graded_hamlet")
 if real_gl:check(draws["00_original_hamlet"]==draws["01_graded_hamlet"],"Frozen real gameplay camera preserves actual draw and triangle counts")
 g.process_mode=Node.PROCESS_MODE_INHERIT
 var untouched:bool=r.day_night.sky_shader==original_sky and collisions==r.obstacles.size() and original_house_count==g.villages.house_positions.size()
 for i in h.central.size():
  var d:Dictionary=h.central[i]
  if d.material.albedo_texture!=original_textures[i] or d.material.roughness_texture!=original_roughness[i]:untouched=false
 for d in window_materials:
  if d.m.albedo_color!=d.color or d.m.emission!=d.emission or d.m.emission_energy_multiplier!=d.energy:untouched=false
 for i in old_meshes.size():
  if r.scenery_batches[i].node.multimesh.mesh!=old_meshes[i]:untouched=false
 check(untouched,"All central actual mesh resources, collision, house count, textures, sky and window/lantern emission untouched")
 var origin:Vector3=g.player_body.global_position
 g.ui.joystick.axis=Vector2(0.,-.55);g.ui.joystick.active_pointer=-1
 await frames(65);g.ui.joystick.reset();await frames(8)
 var walked:float=g.player_body.global_position.distance_to(origin)
 print("HOUSE147_WALK ",walked)
 check(walked>.4 and g.player_body.is_on_floor(),"Actual uninterrupted safe hamlet walk")
 r.day_night.set_hour(22.4);await frames(20)
 check(h.amount==0. and exact_restore(h),"At true night every original house color and compact override exactly restored")
 await capture("02_original_night")
 # Existing remote town, actual terrain and cached house batches.
 r.day_night.set_hour(13.5)
 var p:=Vector3(46.,0.,3020.);p.y=r.height_at(p.x,p.z)
 g._teleport(p,true);g.camera_yaw=PI;g.smooth_yaw=PI;g.pitch=.08;g.smooth_pitch=.08
 await frames(55)
 var real_compact:=0;var unchanged:=true
 for d in h.compact:
  if d.node.is_visible_in_tree() and d.node.multimesh.instance_count>0:
   real_compact+=1
   if d.node.material_override!=d.new or d.new.albedo_texture!=d.original_material.albedo_texture:unchanged=false
 print("HOUSE147_VISIBLE_COMPACT ",real_compact," position ",g.player_body.global_position)
 check(real_compact>0 and unchanged,"Actual remote town visible uses same original textured house geometry and themed graded materials")
 g.process_mode=Node.PROCESS_MODE_DISABLED
 r.set_simple_settlement_grade(false,g.villages);await capture("03_original_town")
 r.set_simple_settlement_grade(true,g.villages);await capture("04_graded_town")
 if real_gl:check(draws["03_original_town"]==draws["04_graded_town"],"Frozen actual remote town draw and triangle counts unchanged")
 g.process_mode=Node.PROCESS_MODE_INHERIT
 r.set_simple_settlement_grade(false,g.villages)
 check(exact_restore(h),"Full original legacy house material state recoverable without rebuilding world")
 print("HOUSE147_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
