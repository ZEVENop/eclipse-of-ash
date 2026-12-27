extends SceneTree
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String):
 print(("IVO82_PASS " if ok else "IVO82_FAIL ")+msg)
 if not ok:fails+=1
func frames(n:int):
 for i in n:await physics_frame
func capture(label:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+label+".png")
 RenderingServer.render_loop_enabled=false
func talk(g:Node3D)->void:
 var foot:Vector3=g.gnome.position
 g._teleport(Vector3(g.realm.path_x(foot.z)+1.0,g.realm.road_y(foot.z),foot.z))
 await frames(8)
 g.action("talk")
 await frames(4)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4)
 var ivo:Node3D=g.gnome
 var original:String=ivo.visual.scene_file_path
 var bones:int=ivo.rig.skeleton.get_bone_count()
 var fn:Vector3=ivo.position
 var tag:Label3D=ivo.get_meta("npc_tag")
 check(original.ends_with("/ivo.glb"),"Original Ivo remains default in open world")
 await talk(g);check(g.npc_dialogue.is_open() and g.npc_focused_actor==ivo,"Legacy actual NPC portrait")
 await capture("Ivo_original")
 g._close_npc_dialogue()
 g.campaign.story.guided_start=true
 g.start_game(false,false);await frames(4)
 check(g.gnome==ivo and ivo.position==fn and ivo.visual.scene_file_path.ends_with("/ivo_story.glb"),"Same Ivo, real guided outfit, safe bridge location and actor retained")
 check(ivo.rig.skeleton.get_bone_count()==bones and ivo.has_skeleton() and ivo.visual.find_child("StoryNPC_AdultPortrait",true,false)!=null,"Existing authored head and exact skeleton preserved")
 check(ivo.visual.find_child("StoryNPC_Ivo_ReturnedSoldierCoat",true,false)!=null and ivo.visual.find_child("StoryNPC_Ivo_BellAndTravelBelt",true,false)!=null,"New physical layered coat and bell equipped")
 check(ivo.get_meta("npc_tag")==tag and ivo.get_child_count()==2,"One actor visual and original single nameplate")
 await talk(g)
 check(g.npc_dialogue.is_open() and g.npc_focused_actor==ivo and ivo.rig.current_state=="talk" and str(ivo.rig.player.current_animation).to_lower().contains("npc_talk"),"Actual guided dialogue remains skeletal and camera identity retained")
 var head_px:Vector2=g.npc_camera.unproject_position(ivo.position+Vector3.UP*float(ivo.get_meta("npc_portrait_height"))*.93)
 check(g.npc_camera.fov==50.0 and head_px.x>100 and head_px.x<860 and head_px.y>15 and head_px.y<270,"Guide portrait close-up keeps actual face above dialogue UI")
 await capture("Ivo_guided")
 g._close_npc_dialogue()
 g._save_checkpoint(true);g._load_checkpoint();await frames(4)
 check(ivo.visual.scene_file_path.ends_with("/ivo_story.glb") and ivo.get_child_count()==2,"Resume restores exact guided outfit without duplicate")
 g.start_game(true,false);await frames(4)
 check(ivo.visual.scene_file_path==original and ivo.get_child_count()==2,"Chill restores original outfit, no duplicate")
 print("IVO82_RESULT ",fails)
 g.queue_free();await process_frame;quit(fails)
