extends SceneTree
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("NPCPORTRAIT22_PASS " if ok else "NPCPORTRAIT22_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await process_frame
func capture(name_:String)->void:
 await RenderingServer.frame_post_draw
 var dir:String=OS.get_environment("NPC_CAPTURE_DIR")
 if not dir.is_empty():root.get_texture().get_image().save_png(dir+"/"+name_+".png")
func open(g:Node3D,room:String,id:String)->bool:
 if not g.interior_kind.is_empty():g._leave_interior()
 g._enter_interior(room)
 for p in g.interiors.interaction_pins(room):
  if p.id==id:
   g._teleport(p.position)
   g.action("talk")
   return g.npc_dialogue.is_open()
 return false
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5)
 g.start_game(false,false)
 await frames(4)
 for spec in [["tavern","tavernkeep","Mara"],["tavern","riel","Riel"],["alchemist","alchemy_vendor","Sera"],["blacksmith","upgrade_forge","Brann"]]:
  check(open(g,spec[0],spec[1]),"Actual conversation opens "+spec[2])
  await frames(5)
  var subject:Node3D=g.npc_focused_actor
  if is_instance_valid(subject):
   print("NPCPORTRAIT22_INFO ",spec[2]," pos=",subject.global_position," skeletal=",subject.has_skeleton()," state=",subject.rig.current_state if subject.rig else "none")
   check(subject.has_skeleton() and is_instance_valid(subject.visual.find_child("StoryNPC_AdultPortrait",true,false)),"Adult authored head and native rig "+spec[2])
   check(root.get_camera_3d()==g.npc_camera and not g.hero.visual.visible and not g.ui.play.visible,"Portrait camera isolates NPC, suppresses player occlusion "+spec[2])
   check(subject.rig.current_state=="talk" and str(subject.rig.player.current_animation).to_lower().contains("npc_talk") and subject.rig.player.is_playing(),"Actual native skeletal talking clip "+spec[2])
   var face:Vector2=g.npc_camera.unproject_position(subject.global_position+Vector3.UP*float(subject.get_meta("npc_portrait_height",1.75))*.93)
   print("NPCPORTRAIT22_FACE ",spec[2]," ",face)
   check(face.x>110 and face.x<850 and face.y>15 and face.y<270,"Head framed above dialogue panel "+spec[2])
   var t:float=subject.rig.player.current_animation_position
   await frames(4)
   check(absf(subject.rig.player.current_animation_position-t)>.001,"Speaking animation advances "+spec[2])
   var head_id:int=subject.rig.skeleton.find_bone("Head")
   if head_id>=0:
    var anim:Animation=subject.rig.player.get_animation(subject.rig.player.current_animation)
    var restore_t:float=subject.rig.player.current_animation_position
    subject.rig.player.seek(0.0,true)
    var q0:Quaternion=subject.rig.skeleton.get_bone_pose_rotation(head_id)
    subject.rig.player.seek(anim.length*.27,true)
    var q1:Quaternion=subject.rig.skeleton.get_bone_pose_rotation(head_id)
    check(q0.angle_to(q1)>.005,"Real head-bone speaking movement "+spec[2])
    subject.rig.player.seek(restore_t,true)
  await capture(spec[2])
  g._close_npc_dialogue()
  check(root.get_camera_3d()==g.camera and g.hero.visual.visible and g.ui.play.visible,"Restore player and HUD after "+spec[2])
 if not g.interior_kind.is_empty():g._leave_interior()
 g._teleport(g.gnome.position)
 g._open_npc_dialogue("gnome",g.gnome.position)
 await frames(8)
 await capture("Ivo")
 g._close_npc_dialogue()
 print("NPCPORTRAIT22_RESULT ",failures)
 g.queue_free()
 await process_frame
 quit(failures)
