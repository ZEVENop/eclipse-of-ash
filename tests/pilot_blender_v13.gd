extends SceneTree
## Run after all six owner-requested pilot GLBs have been imported in Godot 4.3.
## --capture uses the actual Compatibility renderer for in-game screenshots.
var failures:=0
var capture:=false
var only:=""
var game:Node3D
var camera:Camera3D
var studio:SubViewport
var studio_stage:Node3D
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("PILOT_PASS " if ok else "PILOT_FAIL ")+msg)
 if not ok:failures+=1
func inspect_actor(a:Node3D,id:String)->void:
 check(is_instance_valid(a.visual) and a.has_skeleton(),id+" imported real skinned skeleton")
 if not a.has_skeleton():return
 for expected in ["idle","move","attack","hit","death"]:
  var found:=false
  for clip in a.rig.available:
   var n:String=str(clip).to_lower().get_file()
   if n.ends_with(expected) or (expected=="move" and (n.ends_with("walk") or n.ends_with("run"))):found=true
  check(found,id+" imported "+expected+" clip (walk/run may serve move alias)")
 for state in ["idle","walk","attack","hit","death"]:
  check(a.rig.has(state),id+" runtime "+state+" alias resolves")
  if a.rig.has(state):
   var played:bool=a.rig.play_state(state,1.0 if state=="walk" else 0.0,0.0,true)
   a.rig.player.advance(.15)
   check(played and a.rig.player.current_animation==a.rig.animation_for(state),id+" actual "+state+" playback")
func inspect_goblin_pose_and_bounds(a:Node3D,id:String)->void:
 if id not in ["goblin_scout","giant_goblin_chief"]:return
 var sk:Skeleton3D=a.rig.skeleton
 var scale_:float=a.visual.scale.y
 for state in ["idle","walk"]:
  a.rig.release_action()
  var selected:bool=a.rig.locomotion(0.0 if state=="idle" else 1.1)
  check(selected and a.rig.player.current_animation==a.rig.animation_for(state),id+" locomotion selects actual "+state+" clip")
  # Inspect the chosen clip without a previous-state crossfade.
  a.rig.play_state(state,1.1 if state=="walk" else 0.0,0.0,true)
  a.rig.player.seek(.24,true);sk.force_update_all_bone_transforms()
  var ok:=true
  for side in ["L","R"]:
   var upper:=sk.find_bone("UpperArm."+side);var lower:=sk.find_bone("LowerArm."+side)
   if upper<0:upper=sk.find_bone(("Left" if side=="L" else "Right")+"UpperArm")
   if lower<0:lower=sk.find_bone(("Left" if side=="L" else "Right")+"LowerArm")
   if upper<0 or lower<0:ok=false;continue
   var u:Vector3=a.to_local(sk.global_transform*sk.get_bone_global_pose(upper).origin)
   var l:Vector3=a.to_local(sk.global_transform*sk.get_bone_global_pose(lower).origin)
   print("PILOT_POSE ",id," ",state," ",side," elbow_drop=",u.y-l.y)
   if u.y-l.y<.06*scale_:ok=false
  check(ok,id+" actual gameplay "+state+" elbows lower than shoulders (not T-pose)")
 var expected:AABB=a.get_meta("pilot_cull_bounds",AABB())
 var bounded:=expected.size.length()>0.0
 for m in a.visual.find_children("*","MeshInstance3D",true,false):
  if not m.mesh:continue
  var relative:Transform3D=a.global_transform.affine_inverse()*m.global_transform
  var local_bound:AABB=relative*m.custom_aabb
  if not local_bound.encloses(expected.grow(-.005)):bounded=false
 check(bounded,id+" actual mesh cull bounds enclose measured padded animated envelope")

func get_bounds(a:Node3D)->AABB:
 var first:=true;var box:=AABB()
 for mesh in a.visual.find_children("*","MeshInstance3D",true,false):
  if not mesh.mesh:continue
  var local:AABB=mesh.mesh.get_aabb()
  var world:AABB=mesh.global_transform*local
  if first:box=world;first=false
  else:box=box.merge(world)
 return box if not first else AABB(a.position,Vector3.ONE*2)
func make_studio()->void:
 studio=SubViewport.new();root.add_child(studio)
 studio.size=Vector2i(960,540);studio.own_world_3d=true
 studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 studio_stage=Node3D.new();studio.add_child(studio_stage)
 var world:=WorldEnvironment.new();world.environment=Environment.new()
 world.environment.background_mode=Environment.BG_COLOR
 world.environment.background_color=Color("#252b38")
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 world.environment.ambient_light_color=Color("#e5e6ef");world.environment.ambient_light_energy=.65
 studio_stage.add_child(world)
 for i in range(3):
  var light:=DirectionalLight3D.new();studio_stage.add_child(light)
  light.rotation_degrees=Vector3(-36.0+float(i)*12.0,[-30.0,115.0,-145.0][i],0.0)
  light.light_energy=[1.6,.65,.85][i];light.light_color=[Color("#fff0da"),Color("#cadfff"),Color("#e3f2ff")][i]
 var plane:=MeshInstance3D.new();var mesh:=PlaneMesh.new();mesh.size=Vector2(40,40);plane.mesh=mesh
 var material:=StandardMaterial3D.new();material.albedo_color=Color("#404650");material.roughness=.88;plane.material_override=material
 studio_stage.add_child(plane);plane.position.y=-.025
 camera=Camera3D.new();studio_stage.add_child(camera);camera.fov=43;camera.far=90;camera.make_current()
 # Render only the actual game-spawned actor in this separate review viewport;
 # the large existing world cannot dominate software-render preview time.
 root.disable_3d=true
func capture_actor(a:Node3D,id:String)->void:
 if not capture:return
 var old_parent:=a.get_parent()
 var old_transform:=a.global_transform
 a.reparent(studio_stage)
 a.position=Vector3.ZERO;a.rotation=Vector3.ZERO
 a.rig.play_state("idle",0.,0.,true);a.rig.player.seek(.24,true)
 a.rig.skeleton.force_update_all_bone_transforms()
 a.rig.player.pause()
 var box:=get_bounds(a)
 var center:Vector3=box.get_center()
 var span:float=maxf(1.5,maxf(box.size.x,maxf(box.size.y,box.size.z)))
 if id in ["goblin_scout","giant_goblin_chief"]:
  # Their actual animated bones have metre-scale world coordinates, while
  # glTF's rest-pose unskinned AABB is hundreds of metres wide from the
  # inherited source armature scale. Frame the verified neutral body span
  # rather than use an unskinned/deceptive box.
  var h:float=(1.35 if id=="goblin_scout" else 2.9)*a.visual.scale.y
  center=a.position+Vector3(-.05 if id=="goblin_scout" else -.28,h*.52,0)
  span=maxf(1.2,h*1.15)
 print("PILOT_FRAME ",id," center=",center," span=",span)
 camera.global_position=center+Vector3(1.0,.4,-1.35).normalized()*span*2.2
 camera.look_at(center)
 for i in range(2):await process_frame
 await RenderingServer.frame_post_draw
 var path:String="res://QA/v13/pilot_integration/"+id+".png"
 var im:=studio.get_texture().get_image()
 var detail:Dictionary={}
 if im!=null:
  for y in range(im.get_height()/4,im.get_height()*3/4,8):
   for x in range(im.get_width()/4,im.get_width()*3/4,8):
    var px:=im.get_pixel(x,y)
    detail[Vector3i(roundi(px.r*24),roundi(px.g*24),roundi(px.b*24))]=true
 check(im!=null and im.save_png(path)==OK and detail.size()>12,id+" native screenshot has visible geometry/material detail")
 print("PILOT_IMAGE_DETAIL ",id," central_colors=",detail.size())
 a.reparent(old_parent);a.global_transform=old_transform

func run():
 capture="--capture" in OS.get_cmdline_user_args()
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
 var R=load("res://world/monster_roster_v13.gd")
 var pending:=false
 for id in R.PILOT_MODELS:
  if not ResourceLoader.exists(R.PILOT_MODELS[id]):print("PILOT_PENDING ",id," not imported");pending=true
 var demon_path:="res://assets/actors/pilot_abyssal_demon_grunt.glb"
 if not ResourceLoader.exists(demon_path):print("PILOT_PENDING abyssal_demon_grunt not imported");pending=true
 if pending:quit(2);return
 if capture:root.disable_3d=true
 game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
 game.start_game(false,false);game.set_physics_process(false)
 var b:Node3D=game.battle
 game.realm.set_quality("medium");game.realm.day_night.set_cycle_enabled(false);game.realm.set_time_of_day(15.5)
 var p:=Vector3(game.realm.path_x(100.)+6.,0,100.);p.y=game.realm.height_at(p.x,p.z)
 game._teleport(p+Vector3(0,0,5))
 if capture:
  DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://QA/v13/pilot_integration"))
  game.ui.hide();game.hero.hide()
  make_studio()
  # Do not display other unrelated provisional art in pilot-only capture.
  for old in b.enemies:old.hide()
 for id in R.PILOT_MODELS:
  if not only.is_empty() and only!=id:continue
  var r:Dictionary=R.get_record(id)
  check(r.get("pilot",false) and r.model==R.PILOT_MODELS[id],id+" roster selects authored Blender pilot GLB")
  var a:Node3D=b.spawn_roster(id,p)
  check(is_instance_valid(a),id+" actual battle spawn exists")
  if not is_instance_valid(a):continue
  check(a.get_meta("model_source","")==r.model and not a.has_meta("beast_root"),id+" does not replace model with procedural prototype")
  inspect_actor(a,id)
  inspect_goblin_pose_and_bounds(a,id)
  await capture_actor(a,id)
  b.enemies.erase(a);a.queue_free();await process_frame
 if not only.is_empty() and only!="abyssal_demon_grunt":
  print("PILOT_RESULT ",failures);game.queue_free();await process_frame;quit(failures);return
 check(not is_instance_valid(b.spawn_pilot_grunt(p)),"bonus grunt cannot spawn on human realm")
 game._activate_demon_realm()
 var dem:Node3D=game.demon_realm
 check(not is_instance_valid(b.spawn_pilot_grunt(dem.entry_point())),"bonus grunt cannot spawn within safe portal")
 var dp:Vector3=dem.spawn_points()[0]
 game._teleport(dp+Vector3(0,0,4))
 var bonus:Node3D=b.spawn_pilot_grunt(dp)
 check(is_instance_valid(bonus) and bonus.get_meta("pilot_bonus",false) and bonus.get_meta("demon_actor",false), "actual bonus enemy spawns only within Demon Realm")
 if is_instance_valid(bonus):
  check(not bonus.has_meta("roster_id") and bonus.get_meta("model_source","")==demon_path,"bonus remains separate from exact roster and uses actual pilot GLB")
  inspect_actor(bonus,"abyssal_demon_grunt")
  if capture:
   game.hero.hide()
   await capture_actor(bonus,"abyssal_demon_grunt")
  game._leave_demon_realm()
  check(not bonus in b.enemies,"return portal removes bonus preview enemy")
 check(R.all_records().size()==50,"demo grunt remains separate, exact roster still 50")
 print("PILOT_RESULT ",failures)
 game.queue_free();await process_frame;quit(failures)
