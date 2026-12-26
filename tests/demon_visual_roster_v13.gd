extends SceneTree
## Actual roster records + Actor.configure + visual factory. Headless checks
## and optional real GL portraits from the same assets for contact-sheet QA.
const Roster=preload("res://world/monster_roster_v13.gd")
const Actor=preload("res://combat/actor.gd")
const Visual=preload("res://world/monster_demon_visual_v13.gd")
var failures:=0
var scene:Node3D
var camera:Camera3D
var capture:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("DEMON_VIS_PASS " if ok else "DEMON_VIS_FAIL ")+msg)
 if not ok:failures+=1
func setup_stage()->void:
 scene=Node3D.new();root.add_child(scene)
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#222536")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#9dabc9");env.environment.ambient_light_energy=.52;scene.add_child(env)
 var l:=DirectionalLight3D.new();l.light_color=Color("#f5e2cc");l.light_energy=1.10;l.rotation_degrees=Vector3(-30,132,0);scene.add_child(l)
 var rim:=DirectionalLight3D.new();rim.light_color=Color("#a4bcff");rim.light_energy=.62;rim.rotation_degrees=Vector3(-42,-52,0);scene.add_child(rim)
 var floor_mesh:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(80,80);floor_mesh.mesh=plane
 var floor_mat:=StandardMaterial3D.new();floor_mat.albedo_color=Color("#262635");floor_mesh.material_override=floor_mat;scene.add_child(floor_mesh)
 camera=Camera3D.new();scene.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.make_current()
func next_frames(n:int)->void:
 for i in range(n):await process_frame
func run()->void:
 capture=DisplayServer.get_name()!="headless"
 setup_stage()
 var count:=0
 for record in Roster.all_records():
  if record.realm!="demon":continue
  count+=1
  var actor:=Actor.new();scene.add_child(actor)
  actor.configure(str(record.model),str(record.legacy_kind),float(record.hp),Vector3.ZERO,float(record.scale))
  Visual.apply(actor,record)
  check(actor.get_meta("demon_visual_id","")==record.id and is_instance_valid(actor.visual),str(record.id)+" distinct roster visual")
  var mesh_count:=0;var surfaces:=0;var attachments:=0
  for n in actor.find_children("*","MeshInstance3D",true,false):
   if n.is_visible_in_tree() and is_instance_valid(n.mesh):mesh_count+=1;surfaces+=n.mesh.get_surface_count()
  for n in actor.find_children("*","BoneAttachment3D",true,false):
   if str(n.name).begins_with("DemonAttach_"):attachments+=1
  var state:Dictionary=actor.get_meta("demon_visual_state",{})
  var procedural:bool=record.id in Visual.PROCEDURAL
  check(mesh_count>=3 and surfaces>=3,str(record.id)+" actual visible mesh geometry")
  if procedural:
   check(state.has("body") and (state.has("legs") or state.has("wings") or state.has("golem_arms")),str(record.id)+" articulated nonhumanoid anatomy")
  else:
   check(actor.has_skeleton() and attachments>=2,str(record.id)+" actual skeletal rig plus bone-bound costume/weapon")
  actor.anim(.08,true,1.0,false,1.5);Visual.animate(actor,.16,true,false)
  actor.attack=.5;actor.anim(.08,false);Visual.animate(actor,.08,false,true)
  print("DEMON_VIS_NODE ",record.id," visible_meshes=",mesh_count," surfaces=",surfaces," attachments=",attachments," height=",actor.get_meta("visual_height",0.0))
  if capture:
   await next_frames(2)
   var h:float=actor.get_meta("visual_height",2.0)
   var width_scale:float=1.60 if record.id in ["blood_bat_fiend","winged_dread_knight","fallen_falcon","demon_king"] else 1.40
   camera.size=maxf(2.4,h*width_scale)
   camera.position=Vector3(h*.62,h*.75,-h*2.3)
   camera.look_at(Vector3(0,h*.48,0))
   await next_frames(2);await RenderingServer.frame_post_draw
   var image:=root.get_texture().get_image()
   var path:="res://QA/v13/demon-portrait-"+str(record.number)+"-"+str(record.id)+".png"
   image.save_png(path)
   print("DEMON_VIS_CAPTURE ",path)
  actor.queue_free();await process_frame
 check(count==20,"exact 20 demon realm monsters")
 print("DEMON_VIS_RESULT ",failures)
 scene.queue_free();await process_frame;quit(failures)
