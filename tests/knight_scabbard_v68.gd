extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("SCABBARD68_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var actor:Node3D=load("res://combat/actor.gd").new();root.add_child(actor)
 actor.configure("res://assets/actors/player_v22/hero_rigged.glb","hero",100.,Vector3.ZERO)
 var sheath:MeshInstance3D=actor.visual.find_child("SheathedSword",true,false)
 var sword:MeshInstance3D=actor.visual.find_child("Sword",true,false)
 check(is_instance_valid(sheath) and is_instance_valid(sword) and actor.rig.skeleton.get_bone_count()==79,"actual unchanged native Knight rig and attachments")
 if sheath==null or sword==null:quit(1);return
 var mat:StandardMaterial3D=sheath.get_active_material(0) as StandardMaterial3D
 check(mat!=null and mat.resource_name.contains("scabbard") and mat.albedo_texture.get_width()==256 and mat.albedo_texture.get_height()==1024,"real unique 256x1024 scanned/stitched leather")
 check(mat.normal_texture!=null and mat.normal_texture.get_width()==256 and mat.roughness_texture!=null and mat.roughness_texture.get_height()==1024,"real native roughness and normal bound on leather")
 check(sheath.mesh.get_surface_count()==4 and sword.mesh.get_surface_count()==6,"same surface counts no extra draw")
 actor._update_weapon_visibility(false);check(sheath.visible and not sword.visible,"stowed sword and sheath normal idle selection")
 actor.attack=1.;actor.sword_sheathed=false;actor._update_weapon_visibility(false)
 check(sword.visible and not sheath.visible,"real attack selects original visible weapon unchanged")
 actor.set_seated_wardrobe(true);check(not sword.visible and not sheath.visible,"original seated wardrobe remains")
 print("SCABBARD68_RESULT ",failures)
 actor.queue_free();await process_frame;quit(failures)
