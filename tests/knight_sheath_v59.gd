extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("SHEATH59_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var actor:Node3D=load("res://combat/actor.gd").new();root.add_child(actor)
 actor.configure("res://assets/actors/player_v22/hero_rigged.glb","hero",100.,Vector3.ZERO)
 var cape:MeshInstance3D=actor.visual.find_child("ThickTatteredCloak",true,false)
 var stowed:MeshInstance3D=actor.visual.find_child("SheathedSword",true,false)
 var drawn:MeshInstance3D=actor.visual.find_child("Sword",true,false)
 var mat:=cape.get_active_material(0) as StandardMaterial3D
 var color:=mat.albedo_texture.get_image();var col:=color.get_pixel(color.get_width()/2,color.get_height()/2)
 check(color.get_width()==512 and col.b>col.g*1.7 and col.b>col.r*2.5,"actual imported 512 scan deep cobalt cloak")
 check(mat.normal_texture.get_width()==512 and mat.roughness_texture.get_width()==512,"native 512 woven wool normal and roughness")
 check(stowed.mesh.get_surface_count()==4 and drawn.mesh.get_surface_count()==6 and actor.rig.skeleton.get_bone_count()==79,"same sheathed and drawn sword surfaces and original skeleton")
 actor._update_weapon_visibility(false)
 check(stowed.visible and not drawn.visible,"idle actual original sheath selection")
 for i in 90:actor.anim(1./60.,true,1.,false,5.5)
 check(cape.get_blend_shape_value(cape.find_blend_shape_by_name(&"WindTrail"))>.40,"sprint still has real wind trail state")
 actor.attack=1.;actor.sword_sheathed=false;actor._update_weapon_visibility(false)
 check(not stowed.visible and drawn.visible,"actual drawn weapon visible during attack selection")
 actor.set_seated_wardrobe(true)
 check(not stowed.visible and not drawn.visible and not cape.visible,"seated wardrobe hides both blades")
 print("SHEATH59_RESULT ",failures)
 actor.queue_free();await process_frame;quit(failures)
