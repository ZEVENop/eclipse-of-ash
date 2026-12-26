extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,title:String):
 print(("PALACE_PASS " if ok else "PALACE_FAIL ")+title)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(5)
 g.start_game(false,false)
 await frames(22)
 g.ui.open_overlay("map")
 var b:Button=g.ui.destination_buttons.get("Royal Palace")
 check(is_instance_valid(b) and not b.disabled,"Royal Palace named destination enabled")
 g.ui.set_destination("Royal Palace")
 var point:Vector3=g.ui.get_waypoint()
 var gate:Vector3=g.palace.walk_route()[0]
 check(Vector2(point.x,point.z).distance_to(Vector2(gate.x,gate.z))<12.0,"Palace GPS leads to actual front gate approach, not roof")
 check(g.ui.mini_map.path_connected and g.ui.mini_map.route_distance>2500.0,"Actual kingdom road network returns palace route kilometres from Thornwick")
 g.ui.close_overlay()
 if g.creator_build:
  g.action("creator_warp")
  await frames(60)
  check(g.hero.position.distance_to(gate)<45.0,"Private inspection warp lands near Royal Palace gate")
 var valid:=true
 var models:Array=[]
 for actor in g.palace.npcs:
  valid=valid and actor.has_skeleton()
  if is_instance_valid(actor.visual):models.append(actor.visual.scene_file_path)
 check(valid and models.size()==5 and models[0]!=models[1] and models[1]!=models[2] and models[2]!=models[3] and models[3]!=models[4],"Actual distinct king and 4 different guard rigs")
 var bob:Node3D=g.palace.npcs[2]
 check(is_instance_valid(bob.visual.find_child("SerenLongbow",true,false)) and is_instance_valid(bob.visual.find_child("ArcherArrow",true,false)),"Palace archer holds bow and arrow")
 g.queue_free();await process_frame
 print("PALACE_RESULT ",failures);quit(failures)
