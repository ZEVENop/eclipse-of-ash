extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String):
 print(("FIRE86_PASS " if ok else "FIRE86_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func capture(label:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+label+".png")
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);g._select_class("swordsman");await frames(4)
 var fire:Node3D=g.bonfires[0]
 var seats:Array=fire.seats.duplicate()
 check(fire.living_flame_enabled and fire.flame_nodes.size()==7 and fire.flame_profiles.size()==7,"Actual native fire uses seven animated ribbon nodes, identical submission count")
 var faces:int=0
 for node:MeshInstance3D in fire.flame_nodes:
  var arrays:Array=node.mesh.surface_get_arrays(0)
  faces+=arrays[Mesh.ARRAY_VERTEX].size()/3
 check(faces==28,"Crossed ribbons use only 28 triangles total")
 check(is_instance_valid(fire.firelight) and is_instance_valid(fire.sparks) and fire.seats==seats,"Original lights, sparks and physical seats preserved")
 g._teleport(fire.position+Vector3(1.3,0,0));await frames(5)
 g.realm.day_night.set_hour(1.0);g.realm.update_realm(.25,g.hero.position)
 g.battle.health=20.;g.battle.mana=2.;g.battle.flasks=0
 g.action("talk");await frames(45)
 check(g.resting and g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb") and g.hero.rig.current_state=="rest","Actual guided knight rests at original bonfire")
 check(g.battle.health==g.battle.max_health and g.battle.mana==g.battle.max_mana and g.battle.flasks==3,"Original restoration unchanged")
 g.set_physics_process(false);fire.set_process(false)
 var cam:=Camera3D.new();root.add_child(cam);cam.fov=52.
 cam.position=fire.position+Vector3(3.0,1.9,3.2);cam.look_at(fire.position+Vector3.UP*.72);cam.make_current()
 g.realm.update_realm(.25,cam.global_position)
 fire.set_living_flame(false);await capture("Original_cones")
 fire.set_living_flame(true);await capture("Living_ribbons")
 check(fire.flame_nodes.size()==7 and fire.seats==seats,"Visual profile switch keeps all geometry interactions untouched")
 cam.queue_free();g.camera.make_current()
 g._end_rest();await process_frame
 check(not g.resting and g.hero.rig.current_state=="idle","Stand-up restores original animation")
 print("FIRE86_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
