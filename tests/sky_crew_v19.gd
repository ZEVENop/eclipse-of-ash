extends SceneTree
const Crew=preload("res://world/sky_crew_v19.gd")
class MockRetro extends Node3D:
 var floaters:Array[Dictionary]=[]
func _initialize():
 call_deferred("run")
func run():
 var world:=MockRetro.new()
 root.add_child(world)
 for p in [Vector3(0,70,0),Vector3(65,70,0),Vector3(220,70,0)]:
  var castle:=Node3D.new()
  world.add_child(castle)
  castle.position=p
  world.floaters.append({"node":castle})
 var crew:=Crew.new()
 world.add_child(crew)
 crew.build(world)
 crew.set_process(false)
 var near_viewer:=Vector3(0,55,15)
 var near_player:=Vector3(0,0,22)
 for i in range(10): crew.update_crew(.31,near_viewer,near_player)
 assert(crew.get_child_count()==6,"two nearby castles, three authored actors each")
 var first:Dictionary=crew.crews[0]
 var witch:Node3D=first.actors[0]
 var wizard:Node3D=first.actors[1]
 var guard:Node3D=first.actors[2]
 assert(witch.visual and witch.rig.is_skeletal() and wizard.visual and wizard.rig.is_skeletal())
 assert(guard.rig.is_skeletal() and guard.get_meta("authored_sky_flight"),"winged guard authored flapping rig")
 assert(wizard.get_meta("authored_grimoire",false),"wizard retains authored animated book bone")
 var books:Array[Node]=wizard.visual.find_children("*Grimoire*","MeshInstance3D",true,false)
 assert(books.size()==1 and wizard.get_meta("book",null)==books[0],"only one real rigged grimoire")
 assert(wizard.find_child("FloatingAzureGrimoire",true,false)==null,"no duplicate camera-blocking prop")
 # Reset departures briefly to verify readable center aisle and grounded idle.
 for a in [witch,wizard]:
  a.set_meta("flight_time",0.0);a.set_meta("next_departure",crew.age+2.0)
 crew.update_crew(.1,near_viewer,near_player)
 for a in [witch,wizard]:
  assert(absf(first.castle.to_local(a.global_position).x)>2.5,"resident in side aisle")
  assert(not a.get_meta("broom").visible,"broom off inside nave")
  assert(a.get_meta("broom").get_child_count()==1,"batched broom instead of loose draw nodes")
  a.set_meta("next_departure",crew.age+.1)
 var min_y:=999.0
 var max_x:=0.0
 var seen_broom:=false
 var max_bank:=0.0
 var guard_change:=guard.position
 for i in range(220):
  crew.update_crew(.1,near_viewer,near_player)
  if witch.get_meta("broom").visible:
   seen_broom=true
   max_bank=maxf(max_bank,absf(witch.rotation.z))
   min_y=minf(min_y,witch.position.y)
   max_x=maxf(max_x,absf(witch.position.x))
 assert(seen_broom and min_y<25.0,"witch descended to nearby surface player")
 assert(max_x>1.5,"witch moves sideways through swoop")
 assert(max_bank>.025,"caster banks through actual turn")
 assert(guard.position.distance_to(guard_change)>3.0,"guard patrol moved")
 assert(not witch.get_meta("broom").visible and witch.position.y>69.0,"witch returned to hall")
 for i in range(12):crew.update_crew(.31,Vector3(220,70,0),Vector3(220,70,0))
 assert(crew.get_child_count()<=6 and crew.crews[2].actors.size()==3,"stream new castle and keep budget bounded")
 print("SKY_CREW_V19_PASS active residents <=6; witch and warlock authored rigs; winged guard flap; swoop y=",min_y," lateral=",max_x," bank=",max_bank,"; one grimoire, side aisles, return and stream")
 quit()
