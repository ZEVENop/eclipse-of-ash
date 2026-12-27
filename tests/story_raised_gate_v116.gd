extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,detail:String):
 print(("GATE116_PASS " if ok else "GATE116_FAIL ")+detail)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func shapes(gate:Node3D)->Array:
 var result=[]
 for s in gate.find_children("*","CollisionShape3D",true,false):
  result.append([s.global_transform,s.shape.get_instance_id(),s.shape.get_class()])
 return result
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var r:Node3D=g.realm;var gate:Node3D=r.gate_nodes[0];var ascent:Node3D=r.gate_nodes[1]
 var original:=shapes(gate);var upper:=shapes(ascent)
 var paths:Array=r.map_paths();var obstacles:int=r.obstacles.size();var sky:String=r.day_night.sky_shader.shader.code
 check(not is_instance_valid(r.story_gate_detail) and gate.position.z==-35.,"Legacy exact first gate has no extra decorative mesh")
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var detail:Node3D=r.story_gate_detail;check(is_instance_valid(detail) and detail.visible and detail.get_parent()==gate,"Actual guided New Game builds original raised iron gate detail on first gate only")
 var m:MeshInstance3D=detail.get_child(0);var aabb:AABB=m.mesh.get_aabb();var tris:=0
 for q in m.mesh.get("_surfaces"):tris+=int(q["vertex_count"])/3
 check(detail.get_child_count()==1 and m.mesh.get_surface_count()==1 and tris<=650 and tris>100,"One custom iron render surface, bounded triangle cost")
 check(aabb.position.y>=5.68 and detail.find_children("*","CollisionObject3D",true,false).is_empty(),"All ornament more than 5.68 metres above road; no collision or obstruction")
 check(shapes(gate)==original and shapes(ascent)==upper and r.obstacles.size()==obstacles and r.map_paths()==paths and r.day_night.sky_shader.shader.code==sky,"Original gate and ascent collision shapes, routes, obstacles, sky exact")
 # Physical input across this gate; initial setup only, no movement teleport.
 var z:float=-27.
 g._teleport(Vector3(r.path_x(z),r.road_y(z),z));await frames(20)
 var reached:=false;var max_step:=0.;var prior:Vector3=g.player_body.position
 for i in range(1200):
  var pos:Vector3=g.player_body.position
  if pos.z<=-43.0:reached=true;break
  var target_z:float=maxf(-43.2,pos.z-2.5);var target:=Vector3(r.path_x(target_z),r.road_y(target_z),target_z)
  var d:Vector3=target-pos;d.y=0.
  g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
  g.ui.joystick.axis=Vector2(0.,-.78);g.ui.joystick.active_pointer=-1
  await physics_frame
  var step:float=Vector2(g.player_body.position.x-prior.x,g.player_body.position.z-prior.z).length()
  max_step=maxf(max_step,step);prior=g.player_body.position
  if step>.8 or g.fall_death_timer>0.:break
 g.ui.joystick.reset();check(reached and max_step<.8,"Actual movement crosses open gate, no large displacement");print("GATE116_PHYSICAL ",g.player_body.position," max step ",max_step)
 r.set_story_gate_detail(false);check(not detail.visible,"Legacy mode hides decorative node")
 r.set_story_gate_detail(true);check(detail.visible and r.story_gate_detail==detail and shapes(gate)==original,"Guided restores exact same single mesh without duplicates")
 print("GATE116_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
