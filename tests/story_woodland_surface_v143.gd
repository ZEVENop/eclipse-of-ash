extends SceneTree
var g:Node3D
var errors:=0
func _initialize():call_deferred("run")
func frames(n:int):for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("SOIL143_PASS " if ok else "SOIL143_FAIL ")+msg)
 if not ok:errors+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 print("SOIL143_RENDER ",tag," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 var r:Node3D=g.realm
 var mat:ShaderMaterial=r.terrain_fill.terrain_material
 check(float(mat.get_shader_parameter("simple_woodland_surface"))==0.,"Legacy startup retains old terrain shader mode")
 var original_mesh:Mesh=r.terrain_fill.terrain_mesh.mesh
 var initial_obstacles:int=r.obstacles.size()
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 check(g.campaign.story.simple_knight and g.campaign.chill and float(mat.get_shader_parameter("simple_woodland_surface"))==1.,"Actual Simple Chill enables original scan blend")
 var z:float=-101.;var x:float=r.path_x(z)
 g._teleport(Vector3(x,r.road_y(z)+.10,z));g.camera_yaw=0.;g.smooth_yaw=0.
 r.day_night.set_hour(13.5);r.day_night.set_cycle_enabled(false)
 await frames(110)
 var f:Node3D=g.woodland_floor
 var side:=Vector3.ZERO
 if is_instance_valid(f):
  for tr:Transform3D in f.render_records[0]:
   var at:Vector3=tr.origin
   if absf(at.x-r.path_x(at.z))>6. and absf(at.z+101.)<10. and f.legal_ground(at.x,at.z):
    side=Vector3(at.x,r.height_at(at.x,at.z),at.z);break
 check(side!=Vector3.ZERO,"Actual dry original Mossvale forest fixture located")
 if side!=Vector3.ZERO:
  g._teleport(side);g.camera_yaw=PI*.5 if side.x>r.path_x(side.z) else -PI*.5;g.smooth_yaw=g.camera_yaw;g.pitch=-.23;g.smooth_pitch=-.23
 await frames(100)
 var p:Vector3=g.player_body.position
 var actual_heights:Array[float]=[]
 for dx in range(-2,3):
  for dz in range(-2,3):actual_heights.append(r.terrain_fill.mesh_height(p.x+dx,p.z+dz))
 var scan:Texture2D=mat.get_shader_parameter("hamlet_grass")
 check(scan.resource_path.ends_with("leafy_grass_diff_1k.jpg") and (mat.get_shader_parameter("hamlet_normal") as Texture2D).resource_path.ends_with("leafy_grass_nor_gl_1k.jpg"),"Same original licensed scan resources, no new textures")
 g.set_physics_process(false)
 r.terrain_fill.set_simple_woodland_surface(false);await capture("00_original_floor")
 r.terrain_fill.set_simple_woodland_surface(true);await capture("01_scanned_floor")
 g.set_physics_process(true)
 var same:=true;var idx:=0
 for dx in range(-2,3):
  for dz in range(-2,3):
   if r.terrain_fill.mesh_height(p.x+dx,p.z+dz)!=actual_heights[idx]:same=false
   idx+=1
 check(same and r.terrain_fill.terrain_mesh.mesh==original_mesh and r.obstacles.size()==initial_obstacles,"Original actual terrain mesh, sampled heights and obstacles preserved exactly")
 g.ui.joystick.axis=Vector2(0.,-.55);g.ui.joystick.active_pointer=-1
 var start:Vector3=g.player_body.position
 await frames(65);g.ui.joystick.reset();await frames(8)
 var walked:float=g.player_body.position.distance_to(start)
 print("SOIL143_WALK ",walked)
 check(walked>.4 and g.player_body.is_on_floor(),"Actual uninterrupted physical forest walk unchanged")
 r.day_night.set_hour(22.4);await frames(16);await capture("02_night_floor")
 r.set_quality("low");await frames(32)
 r._cull_nearby(g.camera.global_position)
 check(absf(float(mat.get_shader_parameter("detail_gain"))-.4)<.001 and float(mat.get_shader_parameter("simple_woodland_surface"))==0.,"Low shader retains original sampling path")
 await capture("03_low_floor")
 r.set_quality("medium");await frames(20)
 r._cull_nearby(g.camera.global_position)
 check(absf(float(mat.get_shader_parameter("detail_gain"))-.72)<.001 and float(mat.get_shader_parameter("simple_woodland_surface"))==1.,"Medium restores local scan sampling")
 r.set_quality("medium",true);r.perf_tier=3;r._cull_nearby(g.camera.global_position)
 check(float(mat.get_shader_parameter("simple_woodland_surface"))==0.,"Mobile pressure disables extra local scan sampling")
 r.set_quality("medium",false);r._cull_nearby(g.camera.global_position)
 check(float(mat.get_shader_parameter("simple_woodland_surface"))==1.,"Normal medium restores same scan without a scene reload")
 print("SOIL143_RESULT ",errors)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(errors)
