extends SceneTree
## Camera-only controlled regression using original real imported King and city.
## Separate actual saved-game movement/combat proof is required.
var g:Node3D
var boss:Node3D
var failures:=0
var real_gl:=false
var expected_height:=0.
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("KINGCAM162_PASS " if ok else "KINGCAM162_FAIL ")+msg)
 if not ok:failures+=1
func capture(n:String):
 if not real_gl:return
 RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+n+".png")
 RenderingServer.render_loop_enabled=false
func settle(n:int=100):
 for i in n:g._update_camera(.016)
func measure(name:String)->bool:
 var upper:=boss.position+Vector3.UP*expected_height
 var foot:=boss.position+Vector3.UP*.2
 var player:Vector3=g.hero.position+Vector3.UP*1.2
 var a:Vector2=g.camera.unproject_position(upper);var b:Vector2=g.camera.unproject_position(foot);var c:Vector2=g.camera.unproject_position(player)
 var screen:=root.get_visible_rect().size
 var margin:=Vector2(24,24)
 var inner:=Rect2(margin,screen-margin*2.)
 var normal_pitch:=atan2((boss.position+Vector3.UP*1.2-g.hero.position-Vector3.UP*1.55).y,Vector2(boss.position.x-g.hero.position.x,boss.position.z-g.hero.position.z).length())
 # _clip_camera intentionally subtracts fixed clearance even for a
 # nonintersecting cast. Recasting with that helper shortens a clear boom
 # again; instead directly verify actual solid ray and full sphere motion.
 var space:PhysicsDirectSpaceState3D=g.get_world_3d().direct_space_state
 var origin:Vector3=g.camera_arm.global_position
 var dest:Vector3=g.camera.global_position
 var query:=PhysicsShapeQueryParameters3D.new();query.shape=g.camera_probe
 query.transform=Transform3D(Basis.IDENTITY,origin);query.motion=dest-origin;query.collision_mask=g.CAMERA_MASK
 var fractions:PackedFloat32Array=space.cast_motion(query)
 var ray:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,dest,g.CAMERA_MASK))
 var clear:bool=ray.is_empty() and fractions.size()>=2 and fractions[0]>.999
 print("KINGCAM162_CLEARANCE ",name," ray ",ray.size()," sphere ",fractions)
 print("KINGCAM162_METRIC ",name," height ",expected_height," head ",a," feet ",b," hero ",c," fov ",g.camera.fov," boom ",g.camera_safe_length," pitch ",g.pitch," safe ",clear)
 return inner.has_point(a) and inner.has_point(b) and inner.has_point(c) and not g.camera.is_position_behind(upper) and not g.camera.is_position_behind(player) and g.king_camera_blend>.98 and absf(g.pitch-normal_pitch)<.001 and absf(g.camera_yaw)<.001 and absf(g.hero.rotation.y)<.001 and clear and boss.health==boss.max_health
func pose(name:String,hz:float,bz:float):
 g._teleport(g.demon_realm._p(0,hz));boss.position=g.demon_realm._p(0,bz);boss.rotation.y=PI
 g.hero.rotation.y=0.;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=0.;g.smooth_pitch=0.
 g.lock_target=boss;g.battle._refresh_active_ai(false)
 await frames(2);settle()
 check(measure(name),"Real original "+name+" framed crown, feet, hero; unchanged input and physical clipping")
 await capture(name)
func run():
 root.size=Vector2i(960,540);real_gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5);g._activate_demon_realm();await frames(5);g.set_physics_process(false)
 boss=g.battle.spawn_roster("demon_king",g.demon_realm._p(0,-37.4))
 if not is_instance_valid(boss):quit(1);return
 boss.set_meta("story_objective",true);boss.show();await frames(2)
 for mesh:MeshInstance3D in boss.visual.find_children("*","MeshInstance3D",true,false):
  if not mesh.is_visible_in_tree() or mesh.mesh==null:continue
  var a:AABB=mesh.global_transform*mesh.get_aabb()
  expected_height=maxf(expected_height,a.end.y-boss.global_position.y)
 check(expected_height>10. and expected_height<11. and boss.health==1250. and boss.visual.scale==Vector3.ONE*2.05,"Actual original model height over 10m, scale and 1250 HP unchanged")
 await pose("gate",-31.398,-37.4)
 await pose("plaza",-36.4,-40.33)
 await pose("close",-43.,-46.)
 check(absf(g.king_camera_height-expected_height)<.001 and g.king_camera_actor_id==boss.get_instance_id(),"Measured actual original imported height cached per actor")
 # Place a camera-only wall behind hero to ensure no clip-through when
 # stretching the existing boom. Test fixture only, no authored geometry moves.
 var wall:=StaticBody3D.new();wall.collision_layer=2;wall.collision_mask=0
 var box:=BoxShape3D.new();box.size=Vector3(8.,10.,.20)
 var collider:=CollisionShape3D.new();collider.shape=box;wall.add_child(collider);g.add_child(wall)
 wall.position=g.hero.position+Vector3(0.,3.,2.)
 await frames(2);settle()
 check(g.camera.global_position.z<wall.position.z-.10 and g.camera_safe_length<2.1,"Actual physics wall still clips longer King camera boom")
 wall.queue_free();await frames(2);settle()
 g.first_person=true;g._update_camera(.016)
 check(g.king_camera_blend==0. and g.camera_arm.spring_length==0. and g.camera.fov==68. and not g.hero.visual.visible,"Original FPP mode instantly retains zero boom and FOV")
 g.first_person=false;settle()
 g.aiming=true;g._update_camera(.016)
 check(g.king_camera_blend==0. and absf(g.pitch-atan2(-.35,3.))<.001,"Aim preserves original lock pitch and disables presentation offset")
 g.aiming=false;settle()
 g.lock_target=null;settle(120)
 check(g.king_camera_blend<.01 and g.camera.fov<69.,"Unlock smoothly restores normal exploration camera")
 g.campaign.story.guided_start=false;g.lock_target=boss;settle()
 check(g.king_camera_blend<.01 and g.camera.fov==68. and g.camera_safe_length<3.2,"Legacy original King view untouched")
 print("KINGCAM162_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
