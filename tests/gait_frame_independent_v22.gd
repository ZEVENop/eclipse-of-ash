extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_GAIT_PASS " if ok else "V22_GAIT_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var geometry=preload("res://combat/weapon_geometry_v22.gd")
 for cls in ["swordsman","dwarf","mage","elf"]:
  var path:String="res://assets/actors/player_v22/"+("hero_rigged" if cls=="swordsman" else cls)+".glb"
  var a:Node3D=load("res://combat/actor.gd").new();root.add_child(a);a.configure(path,"hero",100.,Vector3.ZERO,1.)
  a.foot_plant_enabled=true
  check(is_instance_valid(a.foot_plant) and a.foot_plant.masks.size()==4,cls+" actual post-animation stance masks installed")
  for speed:float in [1.85,5.5]:
   var ratios:=[]
   for cadence in [[1./60.],[1./30.],[1./80.,1./40.,1./50.,1./28.]]:
    a.position=Vector3.ZERO
    a.foot_plant.reset_locks();a.foot_plant.contact_count=0;a.foot_plant.before_error_sum=0.;a.foot_plant.after_error_sum=0.;a.foot_plant.correction_peak=0.
    a.rig.release_action();a.rig.locomotion(speed,1.85,5.5);a.rig.player.advance(.22)
    var t:=0.;var i:=0
    while t<3.-.0001:
     var dt:float=minf(float(cadence[i%cadence.size()]),3.-t)
     a.position.z-=speed*dt
     a.rig.frame_dt=dt
     a.rig.locomotion(speed,1.85,5.5)
     a.rig.player.advance(dt);a.rig.skeleton.force_update_all_bone_transforms()
     a.foot_plant._process_modification()
     t+=dt;i+=1
    var n:int=a.foot_plant.contact_count
    var ratio:float=a.foot_plant.after_error_sum/maxf(a.foot_plant.before_error_sum,.0001)
    ratios.append(ratio)
    print("V22_GAIT_METRIC ",cls," speed=",speed," cadence=",cadence," contacts=",n," raw_anchor_error=",a.foot_plant.before_error_sum/maxi(n,1)," planted_error=",a.foot_plant.after_error_sum/maxi(n,1)," ratio=",ratio," correction_peak=",a.foot_plant.correction_peak)
    check(n>20 and ratio<(.68 if speed<2. else .48) and absf(a.position.z+speed*3.)<.002 and a.foot_plant.correction_peak<.17,cls+" "+str(speed)+"m/s foot drift improves at "+str(cadence))
  a.queue_free();await process_frame
 print("V22_GAIT_RESULT ",failures)
 quit(failures)
