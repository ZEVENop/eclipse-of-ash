extends SceneTree
## Real NPC modal, original authored audio, actual jaw and skeletal scene staging.
## Controlled quest placement/flags isolate audio; no claim of physical run.
const D=preload("res://story/debt_of_heaven_mission.gd")
const Presentation=preload("res://world/npc_presentation_v22.gd")
var g:Node3D
var failures:=0
var baseline_music:float
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String)->bool:
 print(("STAGE134_PASS " if ok else "STAGE134_FAIL ")+msg)
 if not ok:failures+=1
 return ok
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func touch(b:Control):
 var e:=InputEventScreenTouch.new();e.index=18;e.pressed=true;e.position=root.get_final_transform()*b.get_global_rect().get_center()
 root.push_input(e,false);await frames(2);e.pressed=false;root.push_input(e,false);await frames(4)
func approach(room:String,id:String)->bool:
 if not g.interior_kind.is_empty():g._leave_interior()
 if not room.is_empty():
  g._enter_interior(room)
  for p in g.interiors.interaction_pins(room):
   if p.id==id:g._teleport(p.position);break
 elif id=="gnome":g._teleport(g.gnome.position)
 elif id=="king":g._teleport(g.palace.king_point())
 await frames(8)
 await touch(g.ui.action_buttons["talk"])
 var matched:bool=g.npc_dialogue.is_open() and (g.npc_context.id==id or (id=="king" and g.npc_context.id=="merchant" and g.npc_context.merchant.get("type","")=="king"))
 if not matched:print("STAGE134_CONTEXT ",id," open ",g.npc_dialogue.is_open()," ctx ",g.npc_context," button ",g.ui.action_buttons["talk"].visible," hero ",g.hero.position)
 return matched
func measure(label:String,id:String,first:float,gap:float,duration:float,phrase_a:String,phrase_b:String):
 var actor:Node3D=g.npc_focused_actor
 check(g.sound.dialogue_cue==id and g.sound.has_active_dialogue() and absf(g.sound.dialogue_voice.stream.get_length()-duration)<.035,label+" actual approved two-part cue plays")
 check(g.npc_dialogue.text.text.contains(phrase_a) and g.npc_dialogue.text.text.contains(phrase_b) and g.npc_dialogue.text.get_visible_line_count()==g.npc_dialogue.text.get_line_count(),label+" exact recollection quotes readable")
 check(absf(g.sound.loops.volume_db-(baseline_music-8.))<.01,label+" original single-player music duck")
 if not is_instance_valid(actor):check(false,label+" actor");return
 var face:MeshInstance3D=actor.find_child("StoryNPC_AdultPortrait",true,false)
 if not is_instance_valid(face):check(false,label+" face");return
 var jaw:int=face.find_blend_shape_by_name("SpeechJaw")
 if jaw<0:check(false,label+" jaw");return
 var rig=Presentation.rig_for(actor)
 if rig==null or not is_instance_valid(rig.player):check(false,label+" actual animation rig");return
 check(Presentation._talk_clip(rig) and rig.has("idle"),label+" original skeletal speech and breathing clips")
 var peak_a:=0.0;var peak_b:=0.0;var gap_peak:=0.0;var gap_ticks:=0
 var talk_a:=0;var idle_gap:=0;var talk_b:=0
 var idle_min:=999.0;var idle_max:=0.0;var rate_b:=0.0
 var gap_clip:String=""
 var talk_clip:String=""
 var bone_ids:Array[int]=[]
 for bn in ["Head","Neck","Chest","LowerArm.L","LowerArm.R"]:
  var bi:int=rig.skeleton.find_bone(bn) if is_instance_valid(rig.skeleton) else -1
  if bi>=0:bone_ids.append(bi)
 var idle_bones:Array[Quaternion]=[]
 var idle_bone_motion:=0.0
 var snap_a:=false;var snap_gap:=false;var snap_b:=false
 var started:=Time.get_ticks_msec()
 var deadline:=started+int((duration+12.)*1000.)
 var max_position:=0.0
 while Time.get_ticks_msec()<deadline:
  await physics_frame
  var p:float=g.sound.dialogue_voice.get_playback_position()
  max_position=maxf(max_position,p)
  var weight:float=face.get_blend_shape_value(jaw)
  if not g.sound.has_active_dialogue():break
  if p<first-.12:
   if rig.current_state=="talk" and str(rig.player.current_animation).to_lower().contains("npc_talk") and absf(rig.player.speed_scale-.78)<.01:
    talk_a+=1;talk_clip=str(rig.player.current_animation)
   peak_a=maxf(peak_a,weight)
   if not snap_a and weight>.28:snap_a=true;await capture(label+"_first")
  elif p>first+.28 and p<first+gap-.30:
   gap_peak=maxf(gap_peak,weight);gap_ticks+=1
   if rig.current_state=="idle" and rig.player.is_playing() and absf(rig.player.speed_scale-1.)<.01:
    idle_gap+=1;gap_clip=str(rig.player.current_animation)
    idle_min=minf(idle_min,rig.player.current_animation_position);idle_max=maxf(idle_max,rig.player.current_animation_position)
    if idle_bones.is_empty():
     for bi in bone_ids:idle_bones.append(rig.skeleton.get_bone_pose_rotation(bi))
    else:
     for i in range(bone_ids.size()):
      idle_bone_motion=maxf(idle_bone_motion,idle_bones[i].angle_to(rig.skeleton.get_bone_pose_rotation(bone_ids[i])))
   if not snap_gap and weight<.02:snap_gap=true;await capture(label+"_silence")
  elif p>first+gap+.04:
   peak_b=maxf(peak_b,weight)
   if rig.current_state=="talk" and str(rig.player.current_animation).to_lower().contains("npc_talk"):
    talk_b+=1;rate_b=rig.player.speed_scale
   if not snap_b and weight>.20:snap_b=true;await capture(label+"_second")
 print("STAGE134_METRIC ",label," peakA ",peak_a," gap ",gap_peak," gapTicks ",gap_ticks," peakB ",peak_b," maxPosition ",max_position," realSeconds ",(Time.get_ticks_msec()-started)/1000.)
 check(peak_a>.25 and peak_b>.20 and gap_ticks>10 and gap_peak<.08,label+" both spoken phases move original jaw and pause stays closed")
 print("STAGE134_BODY ",label," firstTicks ",talk_a," idleTicks ",idle_gap," idleMotion ",idle_max-idle_min," secondTicks ",talk_b," secondRate ",rate_b," clips ",talk_clip," / ",gap_clip," idleBoneRadians ",idle_bone_motion)
 check(talk_a>5 and idle_gap>10 and idle_max-idle_min>.12 and idle_bone_motion>.001 and talk_b>4 and gap_clip!=talk_clip and rate_b<.73 and rate_b>.55,label+" actual breathing idle moves during intentional silence; second gesture restrained")
 await frames(6)
 check(rig.current_state=="idle" and rig.player.is_playing(),label+" after voice ends the NPC breathes while player reads")
 check(not g.sound.has_active_dialogue() and face.get_blend_shape_value(jaw)==0. and absf(g.sound.loops.volume_db-baseline_music)<.01,label+" natural cue end neutralizes jaw and restores BGM")
 if g.npc_dialogue.is_open() and g.npc_dialogue.choices.has("talk"):
  await touch(g.npc_dialogue.choices["talk"]);await frames(6)
  check(not actor.has_meta("npc_recalled_page") and rig.current_state=="talk" and absf(rig.player.speed_scale-.78)<.01,label+" next text-only page restores original speech gesture")
 if g.npc_dialogue.is_open() and g.npc_dialogue.choices.has("leave"):await touch(g.npc_dialogue.choices["leave"])
 check(not g.npc_dialogue.is_open() and not actor.has_meta("npc_voice_mesh") and not actor.has_meta("npc_recalled_page") and not g.sound.dialogue_voice.playing,label+" modal close releases original mouth")
func finish():
 print("STAGE134_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.ui.request_start(false,false,false,true);g.ui.confirm_class();await frames(8);await touch(g.ui.action_buttons["talk"])
 baseline_music=g.sound.loops.volume_db
 var c=g.campaign
 # Exact controlled phase fixture for audio, not a new claimed physical run.
 c.tavernkeeper=true;c.riel=true;c.story.debt_phase=D.FIND_IVO
 if not check(await approach("","gnome") and g.npc_dialogue.choices.has("debt_ivo"),"Actual Ivo contextual modal in guided Story fixture"):await finish();return
 await capture("Ivo_neutral")
 await touch(g.npc_dialogue.choices["debt_ivo"])
 check(c.story.debt_phase==D.RECOVER_PATCH,"Normal Ivo quest transition unchanged")
 await measure("Ivo","ivo_recalled_homecoming",2.0,1.8,4.52,"Mother! I said I'd be home.","Mum...")
 g._teleport(g.debt_patch.position);await frames(6);await touch(g.ui.action_buttons["talk"])
 if not check(c.story.debt_phase==D.RETURN_MARA and await approach("tavern","tavernkeep") and g.npc_dialogue.choices.has("debt_return"),"Original keepsake interaction and real Mara modal"):await finish();return
 await touch(g.npc_dialogue.choices["debt_return"])
 check(c.story.debt_phase==D.VISIT_BRANN,"Normal Mara quest transition unchanged")
 await measure("Mara","mara_recalled_homecoming",5.68,1.65,9.81,"I remember making it.","Who did you say you were?")
 c.story.debt_phase=D.COMPLETE;c.beacon=true
 if not check(await approach("","king") and g.npc_dialogue.choices.has("story_witness"),"Actual king testimony modal with original witness eligibility"):await finish();return
 await touch(g.npc_dialogue.choices["story_witness"])
 check(c.story.witnesses.has("king") and c.story.witness_count()==1,"Normal king sworn testimony earned once")
 await measure("King","king_recalled_bargain",6.0,1.3,10.02,"I gave them my word.","Not mine. Take theirs.")
 g.sound.toggle_music()
 check(not g.sound.music_enabled and g.sound.play_dialogue("ivo_recalled_homecoming") and g.sound.has_active_dialogue(),"New cue remains independent of BGM on/off")
 g.sound.stop_dialogue();g.sound.toggle_music()
 check(g.sound.music_enabled and not g.sound.has_active_dialogue() and absf(g.sound.loops.volume_db-baseline_music)<.01,"Original audio controls remain correct")
 await finish()
