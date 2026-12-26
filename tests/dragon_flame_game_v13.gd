extends SceneTree
## Real in-engine battle, existing dragon flight and mouth bones. Captures
## actual exterior AI breath (not a standalone VFX mock).
var g:Node3D
var cam:Camera3D
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,s:String)->void:
 print(("FLAME_GAME_PASS " if ok else "FLAME_GAME_FAIL ")+s)
 if not ok:failures+=1
func get_boss(kind:String)->Node3D:
 for a in g.battle.enemies:
  if a.kind==kind:return a
 return null
func step_frames(n:int)->void:
 for i in range(n):await process_frame
func capture(path:String)->void:
 await step_frames(2);await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 check(not img.is_empty(),"Actual rendered frame available: "+path)
 img.save_png("res://QA/v13/"+path+".png")
func run()->void:
 g=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.day_night.set_cycle_enabled(false)
 g.battle.creator_allowed=false;g.battle.creator_one_hit=false
 g.battle.invulnerability=99999.0
 cam=Camera3D.new();root.add_child(cam);cam.fov=64;cam.far=650;cam.make_current()
 var kinds:=["dragon"] if "--hydra-only" in OS.get_cmdline_user_args() else ["dragon","dragon_frost","dragon_onyx"]
 for kind in kinds:
  var quality:="medium" if kind=="dragon" else "low"
  g.realm.set_quality(quality)
  g.realm.set_time_of_day(15.3 if kind=="dragon" else 21.2)
  var boss:=get_boss(kind)
  check(is_instance_valid(boss),kind+" actual boss present")
  if not is_instance_valid(boss):continue
  var f:RefCounted=boss.get_meta("flight")
  var scout:Vector3=f.entrance+f.outward*124.0;scout.y=g.realm.height_at(scout.x,scout.z)
  g._teleport(scout)
  for i in range(250):
   g.battle.update(.10)
   if f.state=="patrol" and f.front_distance(boss.position)>42.0:break
  var near:Vector3=f.entrance+f.outward*51.0;near.y=g.realm.height_at(near.x,near.z)
  g._teleport(near)
  var found:Array[Dictionary]=[]
  for i in range(420):
   g.battle.update(.05)
   found.clear()
   for entry in g.battle.dragon_breaths:
    if entry.actor==boss and is_instance_valid(entry.fx) and entry.fx.age>=.35 and entry.fx.age<.80:found.append(entry)
   if found.size()>=(3 if kind=="dragon" else 1):break
  var expected:=3 if kind=="dragon" else 1
  check(found.size()==expected,kind+" real exterior AI breath: "+str(found.size())+" jaw streams")
  if found.is_empty():continue
  var focus:=Vector3.ZERO
  var aim:=Vector3.ZERO
  var accurate:=true;var tier_valid:=true
  for rec in found:
   var fx:Node3D=rec.fx
   var mouth:Vector3=g.battle._dragon_bone(boss,str(rec.head),g.battle._dragon_mouth(boss))-boss.transform.basis.z*g.battle._dragon_mouth_offset(boss)
   var src:Vector3=fx.jet.to_global(Vector3(0,.5,0))
   var dst:Vector3=fx.jet.to_global(Vector3(0,-.5,0))
   var d:Vector3=rec.direction
   var delta:=src.distance_to(mouth)
   print("FLAME_MOUTH ",kind," ",rec.head," delta=",delta," reach=",src.distance_to(dst)," samples=",fx.sample_count," sparks=",fx.ember_count," terrain_fade=",fx.jet_mat.get_shader_parameter("terrain_fade"))
   accurate=accurate and delta<.035 and absf(src.distance_to(dst)-fx.extent)<.035 and (dst-src).normalized().dot(d)>.999 and fx.top_level and fx.jaw_index>=0
   tier_valid=tier_valid and fx.jet.mesh is CylinderMesh and fx.stream.multimesh.mesh is ArrayMesh and fx.jet_mat.get_shader_parameter("turbulence") is Texture3D and (fx.sample_count==5 and fx.ember_count==6 if quality=="low" else fx.sample_count>=7 and fx.ember_count<=10)
   focus+=mouth;aim+=d
  check(accurate,kind+" source plane matches animated jaw, correct vector and full world length")
  check(tier_valid,kind+" actual "+quality+" quality ray budget and tiny sparks")
  focus/=found.size();aim=aim.normalized()
  var flat:=Vector3(aim.x,0,aim.z).normalized()
  if flat.length()<.1:flat=f.outward
  var side:=flat.cross(Vector3.UP)
  # A side-biased actual game camera includes both the jaw and plume.
  cam.position=focus+side*28.0+flat*9.0+Vector3.UP*9.0
  cam.look_at(focus+aim*8.5)
  g.realm.ensure_world_at(boss.position);g.realm.update_realm(.3,cam.position)
  g.lairs.update_visibility(cam.position)
  print("FLAME_GAME_POSE ",kind," state=",f.state," boss_front=",f.front_distance(boss.position)," quality=",quality)
  await capture("dragon-flame-"+kind+"-"+quality)
  var render_attached:=true
  for rec in found:
   var fx:Node3D=rec.fx
   var mouth:Vector3=g.battle._dragon_bone(boss,str(rec.head),g.battle._dragon_mouth(boss))-boss.transform.basis.z*g.battle._dragon_mouth_offset(boss)
   var src:Vector3=fx.jet.to_global(Vector3(0,.5,0))
   print("FLAME_RENDER_MOUTH ",kind," ",rec.head," delta=",src.distance_to(mouth))
   render_attached=render_attached and src.distance_to(mouth)<.065
  check(render_attached,kind+" remained attached after rendered animation interpolation")
  if kind=="dragon" and not "--hydra-only" in OS.get_cmdline_user_args():
   g.realm.set_time_of_day(22.7);g.realm.moon_light.shadow_enabled=false
   await capture("dragon-flame-hydra-night")
   # Advance the same genuine attack. Compare screenshots for animated
   # coherent flow while the actual mouth stays attached.
   g.battle._update_dragon_breaths(.12)
   await capture("dragon-flame-hydra-night-motion")
  # Fade-out cleanup is verified before loading next actor.
  for rec in found:
   var fx:Node3D=rec.fx
   if is_instance_valid(fx):
    check(not fx.step(fx.duration+.01,fx.global_position,-fx.global_transform.basis.z) and not fx.active,kind+" stream expires safely")
    rec.fx=null
  await process_frame
  g.battle.dragon_breaths=g.battle.dragon_breaths.filter(func(r):return is_instance_valid(r.fx))
 print("FLAME_GAME_RESULT ",failures)
 g.queue_free();cam.queue_free();await process_frame;quit(failures)
