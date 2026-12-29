extends SceneTree
# Exact original source image files, selected GPU codecs only; desktop GL is
# not a physical Android performance test.
const TEX_PATHS:Array[String]=[
 "res://assets/pbr/wilderness_v53/leafy_grass_diff_1k.jpg",
 "res://assets/world/forest_bark_v31.jpg",
 "res://assets/world/forest_bark_normal_v31.jpg",
 "res://assets/pbr/demon_v33/rocks_ground_01_rough.jpg",
 "res://assets/pbr/demon_v33/volcanic_herringbone_01_diff.jpg",
 "res://assets/pbr/demon_v33/volcanic_herringbone_01_rough.jpg",
 "res://assets/pbr/demon_v33/volcanic_herringbone_01_nor_gl.jpg",
 "res://assets/pbr/demon_v33/rock_surface_diff.jpg",
 "res://assets/pbr/demon_v33/rock_surface_rough.jpg",
 "res://assets/pbr/demon_v33/rock_surface_nor_gl.jpg",
]
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("TEX167_PASS " if ok else "TEX167_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func collect_texture(t:Variant,found:Dictionary)->void:
 if t is Texture2D and TEX_PATHS.has(t.resource_path):found[t.resource_path]=t
func collect_mat(m:Material,found:Dictionary,seen:Dictionary)->void:
 if m==null or seen.has(m.get_instance_id()):return
 seen[m.get_instance_id()]=true
 if m is ShaderMaterial and m.shader!=null:
  for u in m.shader.get_shader_uniform_list():
   if u.type==TYPE_OBJECT:collect_texture(m.get_shader_parameter(u.name),found)
 else:
  for prop in m.get_property_list():
   if prop.type==TYPE_OBJECT and String(prop.name).ends_with("_texture"):collect_texture(m.get(prop.name),found)
 collect_mat(m.next_pass,found,seen)
func collect(n:Node,found:Dictionary,seen:Dictionary)->void:
 if n is MeshInstance3D and n.mesh!=null:
  for i in n.mesh.get_surface_count():
   var m:Material=n.material_override
   if m==null and i<n.get_surface_override_material_count():m=n.get_surface_override_material(i)
   if m==null:m=n.mesh.surface_get_material(i)
   collect_mat(m,found,seen)
  collect_mat(n.material_overlay,found,seen)
 elif n is MultiMeshInstance3D and n.multimesh!=null and n.multimesh.mesh!=null:
  var mesh:Mesh=n.multimesh.mesh
  for i in mesh.get_surface_count():
   collect_mat(n.material_override if n.material_override!=null else mesh.surface_get_material(i),found,seen)
  collect_mat(n.material_overlay,found,seen)
 for c in n.get_children():collect(c,found,seen)
func run()->void:
 root.size=Vector2i(960,540)
 var gl:=DisplayServer.get_name()!="headless"
 if gl:
  await process_frame;await RenderingServer.frame_post_draw
 var before:float=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
 var retained:Dictionary={};var ok:=true
 for p in TEX_PATHS:
  var t:Texture2D=load(p)
  if t==null or t.get_width()!=1024 or t.get_height()!=1024 or t.resource_path!=p:ok=false
  else:retained[p]=t
 check(ok and retained.size()==10,"All ten original CC0 material textures import at original 1024px resolution")
 if gl:
  await process_frame;await RenderingServer.frame_post_draw
  await process_frame;await RenderingServer.frame_post_draw
 var after:float=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
 print("TEX167_GPU_SELECTED_BYTES ",before," ",after," ",after-before)
 check(not gl or (after>before and after-before<17.*1048576.),"Live desktop GL GPU storage bounded for ten retained compressed textures (not handset)")
 var import_ok:=true;var inspected:=0;var etc_bytes:=0
 for p in TEX_PATHS:
  var cfg:=ConfigFile.new()
  if cfg.load(p+".import")!=OK:import_ok=false;continue
  if cfg.has_section("params") and int(cfg.get_value("params","compress/mode",-1))!=2:import_ok=false
  var candidate:String=cfg.get_value("remap","path.etc2",cfg.get_value("remap","path",""))
  if not candidate.ends_with(".etc2.ctex"):import_ok=false;continue
  var b:PackedByteArray=FileAccess.get_file_as_bytes(candidate)
  if b.size()<53 or b.slice(0,4).get_string_from_ascii()!="GST2" or b.decode_u16(40)!=1024 or b.decode_u16(42)!=1024 or b.decode_u32(48) not in [28,30]:import_ok=false;continue
  inspected+=1;etc_bytes+=b.size()-52
 print("TEX167_ETC2_PAYLOAD ",inspected," ",etc_bytes)
 check(import_ok and inspected==10 and etc_bytes<13*1048576,"Actual Android ETC2 payload headers, sizes and formats verified")
 if gl:RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(12)
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 var found:Dictionary={};collect(g,found,{})
 var same:=found.size()==10
 for p in retained:
  if found.get(p)!=retained[p]:same=false
 check(same,"Actual live world and demon materials reference the same retained ten textures")
 var r:Node3D=g.realm;var z:=14.;var x:float=r.path_x(z)+2.1
 var h:float=r.height_at(x,z);var mesh:Mesh=r.terrain_fill.terrain_mesh.mesh
 for q in ["low","medium","high"]:r.set_quality(q,true)
 check(r.terrain_fill.terrain_mesh.mesh==mesh and r.height_at(x,z)==h,"Original physical world geometry unchanged across all quality tiers")
 g._teleport(Vector3(x,r.road_y(z)+.08,z));g.camera_yaw=0.;g.smooth_yaw=0.;await frames(20)
 var old:Vector3=g.player_body.position
 g.ui.joystick.active_pointer=-1;g.ui.joystick.axis=Vector2(0.,-.65);await frames(70);g.ui.joystick.reset()
 check(g.player_body.position.distance_to(old)>.8 and g.grounded,"Actual single-Knight physical movement on unchanged terrain")
 if gl:
  RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
  await process_frame;await RenderingServer.frame_post_draw
  var d:String=OS.get_environment("NPC_CAPTURE_DIR")
  if not d.is_empty():root.get_texture().get_image().save_png(d+"/live.png")
  print("TEX167_LIVE_GPU ",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
  RenderingServer.render_loop_enabled=false
 print("TEX167_RESULT ",failures)
 g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;quit(failures)
