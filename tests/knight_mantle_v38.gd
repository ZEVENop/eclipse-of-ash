extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await physics_frame
func check(ok:bool,label:String)->void:
 print(("MANTLE_PASS " if ok else "MANTLE_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var actor:Node3D=load("res://combat/actor.gd").new();root.add_child(actor)
 actor.configure("res://assets/actors/player_v22/hero_rigged.glb","hero",100.,Vector3.ZERO)
 var cape:MeshInstance3D=actor.visual.find_child("ThickTatteredCloak",true,false)
 check(actor.knight_mantle!=null,"Actual runtime player finds authored cape")
 check(cape.mesh.get_blend_shape_count()==3,"Three imported native mesh morphs")
 if actor.knight_mantle==null:quit(9);return
 var idx:=cape.find_blend_shape_by_name(&"WindTrail")
 var a:float=cape.get_blend_shape_value(idx)
 for i in 90:actor.anim(1./60.,true,1.,false,5.5)
 var b:float=cape.get_blend_shape_value(idx)
 check(a==0. and b>.40 and b<.6,"Sprinting raises cloth trail smoothly")
 var sl:=cape.find_blend_shape_by_name(&"WindLeft")
 var sr:=cape.find_blend_shape_by_name(&"WindRight")
 var signs:=[]
 for i in 180:
  actor.anim(1./60.,true,1.,true,9.)
  signs.append(cape.get_blend_shape_value(sr)-cape.get_blend_shape_value(sl))
 check(cape.get_blend_shape_value(idx)>.7 and signs.min()<-.1 and signs.max()>.1,"Mounted cape trails and changes lateral direction")
 for i in 90:actor.anim(1./60.,false,1.,false,0.)
 check(cape.get_blend_shape_value(idx)<.09,"Cloth returns gradually to idle")
 actor.set_seated_wardrobe(true)
 for i in 90:actor.anim(1./60.,false,1.,false,0.)
 check(not cape.visible and actor.visual.find_child("CampfireFoldedCloak",true,false).visible and cape.get_blend_shape_value(idx)<.01,"Seated wardrobe stays folded")
 check(actor.rig.player.get_animation_list().size()>=26 and actor.rig.skeleton.get_bone_count()>=79,"Original native rig and clips retained")
 print("MANTLE_RESULT ",errors);quit(errors)
