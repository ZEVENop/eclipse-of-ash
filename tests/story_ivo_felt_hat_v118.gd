extends SceneTree
const Debt=preload("res://story/debt_of_heaven_mission.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,detail:String):
 print(("IVO118_PASS " if ok else "IVO118_FAIL ")+detail)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func triangles(mesh:Mesh)->int:
 var t:=0
 for s in mesh.get("_surfaces"):t+=int(s["index_count"])/3
 return t
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.start_game(false,false);await frames(4)
 var ivo:Node3D=g.gnome;var foot:Vector3=ivo.position;var bones:int=ivo.rig.skeleton.get_bone_count()
 var old:MeshInstance3D=ivo.visual.find_child("BlueGnomeHat",true,false)
 var legacy_tris:int=triangles(old.mesh);var old_extent:Vector3=old.mesh.get_aabb().size
 check(ivo.visual.scene_file_path.ends_with("/ivo.glb") and legacy_tris==202,"Original legacy felt hat and its 202 triangles unchanged")
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var hat:MeshInstance3D=ivo.visual.find_child("BlueGnomeHat",true,false)
 var face:MeshInstance3D=ivo.visual.find_child("StoryNPC_AdultPortrait",true,false)
 check(ivo.visual.scene_file_path.ends_with("/ivo_story.glb") and triangles(hat.mesh)==808 and hat.mesh.get_surface_count()==3,"Guided actual original hat smoothly subdivided with same 3 surfaces")
 var ratio:Vector3=hat.mesh.get_aabb().size/old_extent
 check(ratio.x>.90 and ratio.y>.90 and ratio.z>.90 and ratio.x<1.1 and ratio.y<1.1 and ratio.z<1.1,"Original hat silhouette envelope preserved")
 var weights_exact:=true
 for i in range(hat.mesh.get_surface_count()):
  var a:Array=hat.mesh.surface_get_arrays(i);var bones_a:PackedInt32Array=a[Mesh.ARRAY_BONES];var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
  for k in range(0,w.size(),4):
   if absf(w[k]-1.)>.0001 or w[k+1]!=0. or w[k+2]!=0. or w[k+3]!=0.:weights_exact=false
 check(weights_exact and ivo.rig.skeleton.get_bone_count()==bones and ivo.position==foot and face.find_blend_shape_by_name("SpeechJaw")>=0,"Same head rig weights, actor location, body and imported speech morph")
 var textile:=0
 for n in ivo.visual.find_children("*","MeshInstance3D",true,false):
  for i in range(n.mesh.get_surface_count()):
   var m:StandardMaterial3D=n.get_active_material(i)
   if m.resource_name in ["ivo bell tower midnight-blue felt","ivo hat faded gold band","Ivo weathered midnight wool"]:
    if m.albedo_texture.get_width()==512 and m.albedo_texture.get_image().get_mipmap_count()==9:textile+=1
 check(textile>=4,"Existing felt/band/wool actual 512px mipmapped textile refinements")
 g.campaign.tavernkeeper=true;g.campaign.riel=true;g.campaign.story.debt_phase=Debt.FIND_IVO
 g._teleport(Vector3(g.realm.path_x(foot.z)+1.0,g.realm.road_y(foot.z),foot.z));await frames(8)
 g.action("talk");await frames(4)
 check(g.npc_dialogue.is_open() and g.npc_focused_actor==ivo and ivo.rig.current_state=="talk" and not g.navigation_marker.visible,"Actual guided portrait, native talking clip and clear face preserved")
 g.npc_dialogue.choices["debt_ivo"].pressed.emit();await frames(10)
 check(g.sound.dialogue_cue=="09_soldier","Original approved Ivo voice cue untouched")
 g._close_npc_dialogue();g._save_checkpoint(true);g._load_checkpoint();await frames(4)
 hat=ivo.visual.find_child("BlueGnomeHat",true,false)
 check(triangles(hat.mesh)==808 and ivo.get_child_count()==2,"Continue restores refined hat with no duplicate actor")
 g.start_game(true,false);await frames(4);hat=ivo.visual.find_child("BlueGnomeHat",true,false)
 check(triangles(hat.mesh)==legacy_tris and ivo.visual.scene_file_path.ends_with("/ivo.glb"),"Chill restores exact original legacy model")
 print("IVO118_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
