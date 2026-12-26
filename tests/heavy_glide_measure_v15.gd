extends SceneTree
func _initialize():call_deferred("run")
func run():
 for path in ["b05_30_ember_dragon_fire_dragon","b05_29_frost_wyvern_ice_dragon","b05_31_black_onyx_dragon"]:
  var a:Node3D=load("res://assets/actors/"+path+".glb").instantiate();root.add_child(a)
  var r:=RigDriver.new().bind(a,"dragon");r.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
  r.play_state("fly",0.,0.,true)
  var sk:=r.skeleton
  var wrist:="wing_hand.L" if sk.find_bone("wing_hand.L")>=0 else "leg_front_foot.L"
  for t in [0.,.55,1.18,2.2,2.4,2.6,3.35,3.98,5.,5.3]:
   r.player.seek(t,true)
   sk.force_update_all_bone_transforms()
   var shoulder:Vector3=a.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("wing_upper.L")).origin))
   var end:Vector3=a.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone(wrist)).origin))
   var d:=end-shoulder
   var tips:=[]
   for digit in [1,2]:
    var b:=sk.find_bone("wing_finger%d.L"%digit)
    var ray:=sk.get_bone_global_pose(b)
    var length_:float=([1.72,2.42] if "ember" in path else ([2.23,3.20] if "onyx" in path else [1.77,2.63]))[digit-1]
    var tip:=a.to_local(sk.to_global(ray*Vector3(0,length_,0)))-shoulder
    tips.append(["elevation",rad_to_deg(atan2(tip.y,Vector2(tip.x,tip.z).length())),"span",tip.x])
   print(path," t=",t," wrist elevation degrees ",rad_to_deg(atan2(d.y,Vector2(d.x,d.z).length()))," wing_tip ",tips)
  a.queue_free();await process_frame
 quit()
