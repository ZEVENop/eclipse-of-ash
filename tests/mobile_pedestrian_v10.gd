extends SceneTree
## Hero/crew synthesize mounted animations; lightweight pedestrian actor never
## deep-copies those unused tracks. Imported combat/locomotion is preserved.
func _initialize():call_deferred("run")
func run():
 var Actor=preload("res://combat/actor.gd")
 var failures:int=0
 for role:String in ["hero","companion","npc","guard","faction_blade","cursed_colossus"]:
  var a:Node3D=Actor.new();root.add_child(a)
  var start:=Time.get_ticks_usec()
  a.configure("res://assets/actors/hero_rigged.glb",role,100,Vector3.ZERO)
  var elapsed:=float(Time.get_ticks_usec()-start)/1000.
  var should_mount:bool=role in ["hero","companion"]
  var actual:bool=a.rig.player.has_animation_library("mounted_runtime")
  var ok:bool=actual==should_mount and a.rig.has("walk") and a.rig.has("attack")
  if should_mount:
   a.rig.mounted_pose(8.0)
   ok=ok and a.rig.current_state=="mount"
  else:
   a.rig.locomotion(2.5)
   ok=ok and a.rig.current_state=="walk"
  print("PED_RIG ","PASS" if ok else "FAIL"," ",role," mounted_runtime=",actual," configure_ms=",elapsed)
  if not ok:failures+=1
  a.queue_free();await process_frame
 print("PED_RIG_RESULT ",failures)
 quit(failures)
