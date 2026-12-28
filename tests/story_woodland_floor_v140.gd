extends SceneTree
## Actual C88 physical forest route, native GL optional frame captures.
var g:Node3D
var fail:=0
func _initialize():call_deferred("run")
func waitf(n):for i in n:await physics_frame
func check(ok,label):
 print(("WOOD140_PASS " if ok else "WOOD140_FAIL ")+label)
 if not ok:fail+=1
func capture(tag):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await waitf(10)
 check(not is_instance_valid(g.woodland_floor),"Legacy menu allocates no extra floor")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await waitf(16)
 check(g.campaign.chill and g.campaign.story.simple_knight,"Actual single Knight Chill")
 var r:Node3D=g.realm
 # Controlled starting fixture on the real walkable Mossvale road,
 # followed by uninterrupted native player motion.
 var z:float=-101.;var x:float=r.path_x(z)
 var p:=Vector3(x,r.road_y(z)+.10,z)
 g.player_body.position=p;g.player_body.velocity=Vector3.ZERO;g.hero.position=p
 g.camera_yaw=0.;g.smooth_yaw=0.;r.day_night.set_hour(13.5);r.day_night.set_cycle_enabled(false)
 await waitf(120)
 var f:Node3D=g.woodland_floor
 if not is_instance_valid(f):
  check(false,"Actual forest floor was created");quit(1);return
 check(r.day_night.simple_day_grade and absf(r.atmosphere.ambient_light_energy-.66)<.001,"Simple daylight uses existing brighter sky fill, no new world lights")
 check(float(r.terrain_fill.ascent_road_material.get_shader_parameter("simple_day_mineral"))>.99,"Daylight tempers actual road veins only in Simple")
 var n:int=f.count
 print("WOOD140_METRIC count ",n," cells ",f.generated," max_generation_us ",f.max_generation_us)
 check(f.visible and f.batches.size()==4 and n>100 and n<=748,"Bounded real grass, fern, cap and stem batches")
 var bad:=0;var ground_error:=0.
 for i in range(3):
  var mm:MultiMesh=f.batches[i].multimesh
  for j in f.render_records[i].size():
   var t:Transform3D=f.render_records[i][j]
   if not f.legal_ground(t.origin.x,t.origin.z):bad+=1
   ground_error=maxf(ground_error,absf(t.origin.y-r.terrain_fill.mesh_height(t.origin.x,t.origin.z)))
 print("WOOD140_BAD ",bad," ground ",ground_error)
 check(bad==0 and ground_error<.025,"All original dry legal surfaces, no road intrusion")
 check(f.render_records[2].size()>0 and f.batches[2].multimesh.instance_count==f.batches[3].multimesh.instance_count,"Actual paired fungus stem/cap transforms")
 await capture("01_mossvale_day")
 g.set_physics_process(false)
 f.hide();r.day_night.set_simple_day_grade(false);await capture("00_existing_day")
 f.show();r.day_night.set_simple_day_grade(true);g.set_physics_process(true)
 g.ui.joystick.axis=Vector2(0.,-.65);g.ui.joystick.active_pointer=-1
 var start:Vector3=g.player_body.position
 await waitf(70);g.ui.joystick.reset();await waitf(8)
 var traveled:float=g.player_body.position.distance_to(start)
 print("WOOD140_WALK ",traveled," generation ",f.generated)
 check(traveled>.6 and g.player_body.is_on_floor(),"Continuous actual native walking not obstructed")
 # The same new foliage can be seen at a real dry side of the forest.
 var side:Vector3=Vector3.ZERO
 for tr:Transform3D in f.render_records[0]:
  var at:Vector3=tr.origin
  if absf(at.x-r.path_x(at.z))>7. and absf(at.z+101.)<11.:
   side=Vector3(at.x,r.height_at(at.x,at.z),at.z);break
 if side!=Vector3.ZERO:
  g._teleport(side);g.camera_yaw=PI*.5 if side.x>r.path_x(side.z) else -PI*.5;g.smooth_yaw=g.camera_yaw
  r.day_night.set_hour(13.5);await waitf(120)
  await capture("01a_forest_floor_day")
 r.day_night.set_hour(22.4);await waitf(8)
 check(absf(r.atmosphere.ambient_light_energy-.73)<.001 and float(r.terrain_fill.ascent_road_material.get_shader_parameter("simple_day_mineral"))==0.,"Original Chill night ambient and glowing road exact")
 await capture("02_mossvale_night")
 r.set_quality("low");await waitf(100)
 check(f.count<=311 and f.count<n,"Low retains bounded fewer actual clusters")
 await capture("03_mossvale_low")
 f.tick(.1,Vector3(150,0,150),true)
 check(not f.visible,"Distant region immediately culls")
 f.set_active(false)
 print("WOOD140_RESULT ",fail)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fail)
