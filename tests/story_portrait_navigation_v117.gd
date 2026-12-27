extends SceneTree
const Debt=preload("res://story/debt_of_heaven_mission.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,detail:String):
 print(("NAVPORTRAIT117_PASS " if ok else "NAVPORTRAIT117_FAIL ")+detail)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(6)
 # Targeted setup at the actual Ivo mission state and walkable road.
 g.campaign.tavernkeeper=true;g.campaign.riel=true;g.campaign.story.debt_phase=Debt.FIND_IVO
 var at:Vector3=g.gnome.position;var z:float=at.z+2.55
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(18)
 check(g.hero.position.distance_to(at)>2.0 and g.hero.position.distance_to(at)<3.5 and g.navigation_marker.visible and g.navigation_marker.position.distance_to(at)<.02,"Actual world guide points to Ivo before interaction")
 var guide:Node3D=g.navigation_marker
 var original_mesh:Mesh=guide.get_child(0).mesh
 var original_material:Material=guide.get_child(0).material_override
 g.action("talk")
 check(g.npc_dialogue.is_open() and g.npc_focused_actor==g.gnome and not guide.visible,"Original guide immediately hidden before actual Ivo portrait opens")
 await frames(30);check(not guide.visible and root.get_camera_3d()==g.npc_camera,"No stale gold beam during frozen conversation")
 g.npc_dialogue.choices["debt_ivo"].pressed.emit();await frames(10)
 check(g.campaign.story.debt_phase==Debt.RECOVER_PATCH and not guide.visible,"Actual dialogue changes mission while guide remains hidden")
 g._close_npc_dialogue();await frames(3)
 check(guide.visible and guide.position.distance_to(g.debt_patch.position)<.02 and root.get_camera_3d()==g.camera,"World guide immediately refreshes to genuine next patch after closing")
 # Other modal UI also hides the guide and restores the actual GPS position.
 var goal:Vector3=Vector3(g.realm.path_x(-57.),g.realm.road_y(-57.),-57.)
 g.ui.set_waypoint(goal,"Test road waypoint");await frames(15)
 check(guide.visible and guide.position.distance_to(goal)<.02,"Actual custom road waypoint retained")
 g.ui.open_overlay("map");await frames(2)
 check(not guide.visible and g.ui.has_waypoint() and g.ui.get_waypoint().distance_to(goal)<.02,"Map modal hides stale world beam, preserves GPS route")
 g.ui.close_overlay();await frames(3)
 check(guide.visible and guide.position.distance_to(goal)<.02 and guide.get_child(0).mesh==original_mesh and guide.get_child(0).material_override==original_material,"Closing map restores exactly original gold guide mesh and material")
 print("NAVPORTRAIT117_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
