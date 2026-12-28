extends SceneTree
const Debt=preload("res://story/debt_of_heaven_mission.gd")
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("DUELNAV119_PASS " if ok else "DUELNAV119_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(6)
 g.campaign.tavernkeeper=true;g.campaign.riel=true;g.campaign.story.debt_phase=Debt.COMPLETE
 var target:Node3D=g.battle.objective_enemy()
 var z:float=target.position.z+4.
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(14)
 target=g.battle.objective_enemy()
 var guide:Node3D=g.navigation_marker
 var original:Mesh=guide.get_child(0).mesh
 var material:Material=guide.get_child(0).material_override
 var delta:Vector3=target.position-g.hero.position
 g.camera_yaw=atan2(-delta.x,-delta.z);g.smooth_yaw=g.camera_yaw
 print("DUELNAV119_METRIC target ",target.position," hero ",g.hero.position," distance ",delta.length()," marker ",guide.position)
 check(guide.visible and guide.position.distance_to(target.position)<.5 and delta.length()<4.6 and delta.length()>2.,"Actual unlocked scout auto guide visible on approach")
 g.action("lock");await frames(2)
 check(g.lock_target==target and not guide.visible and g.guided_duel_guide_hidden,"Actual close lock immediately hides obstructing guide")
 check(g.ui.nav_goal.distance_to(target.position)<.5 and not g.ui.mini_map.route.is_empty(),"Minimap auto navigation remains on actual scout")
 var waypoint:=Vector3(g.realm.path_x(-55.),g.realm.road_y(-55.),-55.)
 g.ui.set_waypoint(waypoint,"Manual road");await frames(3)
 check(guide.visible and guide.position.distance_to(waypoint)<.02 and g.ui.has_waypoint(),"Independent custom waypoint unharmed during lock")
 g.ui.clear_waypoint();await frames(3)
 check(not guide.visible and g.guided_duel_guide_hidden,"Clearing custom route hides only automatic locked-combat guide again")
 g.action("lock");await frames(3)
 check(not is_instance_valid(g.lock_target) and guide.visible and guide.position.distance_to(target.position)<.5,"Unlock immediately restores original auto guide")
 check(guide.get_child(0).mesh==original and guide.get_child(0).material_override==material,"Original guide mesh and material remain identical")
 check(g.campaign.quest_lore().contains("Dismount before the patrol"),"Guided journal explains tested approach on foot")
 g.campaign.story.guided_start=false
 g.action("lock");await frames(3)
 check(is_instance_valid(g.lock_target) and not g.guided_duel_guide_hidden and guide.visible,"Legacy unlocked/locked navigation remains visible")
 check(not g.campaign.quest_lore().contains("Dismount before the patrol"),"Legacy journal lore unchanged")
 print("DUELNAV119_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
