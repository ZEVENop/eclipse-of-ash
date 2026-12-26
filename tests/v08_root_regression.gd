extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func verify(ok:bool,title:String):
 print(("V08_PASS " if ok else "V08_FAIL ")+title)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(3)
 g.start_game(false,false)
 await frames(8)
 # Dedicated physical driver and traffic hulls on actual traveling carts.
 var drivers:=true
 for c in g.travelers.carts:
  drivers=drivers and is_instance_valid(c.driver) and c.driver_rig.has("mount") and c.horse.get_node_or_null("TrafficCollision")!=null and c.wagon.get_node_or_null("TrafficCollision")!=null
 verify(drivers and g.travelers.carts.size()>=5,"Every traveling cart has a seated skeletal merchant and physical two-part hull")
 var p:Vector3=Vector3(g.realm.path_x(6),g.realm.road_y(6),6)
 g._teleport(p)
 await frames(8)
 g.action("mount")
 await frames(8)
 verify(g.riding and g.hero.rig.has("mount") and g.horse.rig.has("jump"),"Real seated mount and horse jump clip resolved")
 var h:float=g.player_body.position.y
 g.action("jump")
 await frames(15)
 verify(g.riding and g.player_body.position.y>h+.75 and g.mounted_jump_active and g.horse.rig.current_state=="jump","Actual mounted jump lifts both body and horse, uses skeletal jump")
 await frames(85)
 verify(g.riding and g.grounded and absf(g.player_body.position.y-h)<.25 and not g.mounted_jump_active,"Mounted jump lands grounded without sky-launch")
 # Off-road live battle demonstrates draw visibility, not air-sword.
 g.action("mount")
 var e:Node3D=g.battle.enemies[4]
 var q:Vector3=e.position+Vector3(0,0,1.7)
 q.y=g.realm.height_at(q.x,q.z)
 g._teleport(q)
 await frames(8)
 g.action("mount")
 await frames(5)
 g.hero.rotation.y=0.0
 g.battle.cool=0.0
 g.battle.stamina=100.0
 g.action("strike")
 await frames(3)
 var back:Node3D=g.hero.pivots.get("SheathedSword")
 var draw:Node3D=g.hero.pivots.get("Sword")
 verify(g.hero.rig.current_state=="mounted_attack" and is_instance_valid(back) and is_instance_valid(draw) and not back.visible and draw.visible,"Mounted slash uses visible full-size wrist sword and seated animation, stowed sword hidden")
 await frames(70)
 verify(back.visible and not draw.visible and g.hero.rig.current_state=="mount","Sword returns to back and seated locomotion resumes")
 # Public code gate must refuse even manually emitted action.
 var start:Vector3=g.hero.position
 var target:=Vector3(3020,0,46)
 g.ui.set_waypoint(target)
 g.ui.action.emit("creator_warp")
 await frames(40)
 if g.creator_build:
  verify(Vector2(g.hero.position.x,g.hero.position.z).distance_to(Vector2(target.x,target.z))<45.0,"Private Creator warp streams actual destination and lands on safe ground")
 else:
  verify(g.hero.position.distance_to(start)<4.0,"Public Player cannot activate Creator warp even with forged UI signal")
 g.queue_free()
 await process_frame
 print("V08_RESULT ", "PASS" if failures==0 else "FAIL "+str(failures))
 quit(failures)
