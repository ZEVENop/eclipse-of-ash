extends SceneTree
var g:Node3D
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String):
 print(("PORTRAIT87_PASS " if ok else "PORTRAIT87_FAIL ")+msg)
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
func approach(room:String,id:String):
 if not g.interior_kind.is_empty():g._leave_interior()
 g._enter_interior(room)
 for p in g.interiors.interaction_pins(room):
  if p.id==id:
   g._teleport(p.position);await frames(6);g.action("talk");await frames(3);return
func compare(label:String):
 var subject:Node3D=g.npc_focused_actor
 check(g.npc_dialogue.is_open() and is_instance_valid(subject) and g.npc_portrait_rim.visible,label+" actual guided portrait rim")
 if not is_instance_valid(subject):return
 g.set_physics_process(false);subject.rig.player.pause()
 var height:float=float(subject.get_meta("npc_portrait_height"))
 var face_px:Vector2=g.npc_camera.unproject_position(subject.global_position+Vector3.UP*height*.93)
 check(face_px.x>100 and face_px.x<860 and face_px.y>15 and face_px.y<270 and g.npc_camera.fov<=50.,label+" tighter guided face stays above dialogue panel")
 var dist:float=g.npc_camera.global_position.distance_to(subject.global_position+Vector3.UP*height*.72)
 var old_camera:Vector3=g.npc_camera.global_position
 g._set_story_portrait_lighting(false,dist)
 await capture(label+"_original")
 g._set_story_portrait_lighting(true,dist)
 await capture(label+"_guided")
 check(g.npc_camera.global_position==old_camera and g.npc_portrait_key.light_energy<1.0 and not g.npc_portrait_rim.shadow_enabled,label+" same exact portrait camera and bounded shadowless light")
 g._close_npc_dialogue()
 check(not g.npc_portrait_rim.visible and not g.npc_portrait_key.visible,label+" portrait lights removed on modal close")
 g.set_physics_process(true)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 var sun:Node3D=g.realm.sun;var moon:Node3D=g.realm.moon
 await approach("tavern","tavernkeep");await compare("Mara")
 await approach("blacksmith","upgrade_forge");await compare("Brann")
 if not g.interior_kind.is_empty():g._leave_interior()
 var foot:Vector3=g.gnome.position
 g._teleport(Vector3(g.realm.path_x(foot.z)+1.0,g.realm.road_y(foot.z),foot.z));await frames(6);g.action("talk");await frames(4);await compare("Ivo")
 check(g.realm.sun==sun and g.realm.moon==moon,"Original celestial objects untouched")
 g.campaign.story.guided_start=false
 await approach("tavern","tavernkeep")
 print("PORTRAIT87_LEGACY rim ",g.npc_portrait_rim.visible," key ",g.npc_portrait_key.light_energy," color ",g.npc_portrait_key.light_color)
 check(not g.npc_portrait_rim.visible and absf(g.npc_portrait_key.light_energy-.48)<.001 and g.npc_portrait_key.light_color.is_equal_approx(Color(1.,.86,.74)),"Legacy portrait exact original lighting")
 g._close_npc_dialogue()
 print("PORTRAIT87_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
