extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("LAIR44_PASS " if ok else "LAIR44_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false);g.set_physics_process(false)
 var expected:Dictionary={"ember_dragon_fire_dragon":"b05_30_ember_dragon_fire_dragon.glb","frost_wyvern_ice_dragon":"b05_29_frost_wyvern_ice_dragon.glb","black_onyx_dragon":"b05_31_black_onyx_dragon.glb"}
 var found:Dictionary={}
 for a:Node3D in g.battle.enemies:
  var id:String=a.get_meta("roster_id","")
  if not expected.has(id):continue
  found[id]=a
  check(a.get_meta("model_source","").ends_with(expected[id]) and a.has_skeleton() and a.has_meta("flight"),"Actual normal map spawns exact authored "+id+" with native flight")
 check(found.size()==3,"All three original map dragon lairs populated in standard release")
 print("LAIR44_RESULT ",errors);quit(errors)
