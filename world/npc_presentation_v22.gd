extends RefCounted
## Dedicated adult NPC visual variants, contextual depth-tested nameplate, and
## native skeletal conversation motion. No gameplay movement or quest logic.
const ROOT:String="res://assets/actors/story_npc_v22/"
const BASE:String="res://assets/actors/"
# Original C81 two-part voice joins. The long planned silence gets a real
# listening/breathing idle pose, rather than the same looping speech gesture.
# Second phrases are acted more restrainedly; the original sound/jaw is unchanged.
const RECALL_STAGING:Dictionary={
 "ivo_recalled_homecoming":[2.0,3.8,.63],
 "mara_recalled_homecoming":[5.68,7.33,.68],
 "king_recalled_bargain":[6.0,7.3,.66]
}
const HEIGHTS:Dictionary={"mara":1.76,"riel":1.73,"sera":1.73,"brann":1.76,"ivo":1.09,"aurelian":1.94}
const FALLBACK:Dictionary={"mara":"villager","riel":"riel","sera":"mage","brann":"villager","ivo":"gnome","aurelian":"royal_king"}
static func role_for(id:String)->String:
 return str({"tavernkeep":"mara","riel":"riel","alchemy_vendor":"sera","outdoor_alchemist":"sera","upgrade_forge":"brann","gnome":"ivo","king":"aurelian","potion":"sera","tavern":"mara","forge":"brann","skills":"riel","general":"mara"}.get(id,""))
static func model(role:String)->String:
 var path:String=ROOT+role+".glb"
 return path if ResourceLoader.exists(path) else BASE+str(FALLBACK.get(role,"villager"))+".glb"
static func configure(actor:Node3D,role:String,scale_:float=1.0)->void:
 actor.set_meta("npc_portrait_height",float(HEIGHTS.get(role,1.8))*scale_)
 actor.set_meta("npc_visual_role",role)
 var r=rig_for(actor)
 if r!=null and is_instance_valid(r.player):
  r.player.active=true
  r.play_state("idle",0.0,0.0,true)
  r.player.seek(0.0,true)
  r.player.active=false
static func rig_for(actor:Node3D):
 if not is_instance_valid(actor):return null
 if "rig" in actor:return actor.rig
 if actor.has_meta("npc_rig"):return actor.get_meta("npc_rig")
 return null
static func make_label(actor:Node3D,title:String,height:float,col:Color=Color(.92,.79,.56))->Label3D:
 var tag:=Label3D.new()
 tag.name="ContextNameplate"
 tag.text=title
 tag.font_size=28
 tag.pixel_size=.0019
 tag.outline_size=4
 tag.modulate=col
 tag.outline_modulate=Color(.015,.013,.012,.90)
 tag.position.y=height+.14
 tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 tag.no_depth_test=false
 tag.fixed_size=false
 tag.hide()
 actor.add_child(tag)
 actor.set_meta("npc_tag",tag)
 return tag
static func label_update(actor:Node3D,hero_position:Vector3,eligible:bool)->void:
 if not is_instance_valid(actor) or not actor.has_meta("npc_tag"):return
 var tag:Label3D=actor.get_meta("npc_tag")
 if not is_instance_valid(tag):return
 var distance:float=actor.global_position.distance_to(hero_position)
 tag.visible=eligible and actor.visible and not actor.get_meta("npc_conversation",false) and distance>=1.45 and distance<=4.6
 # Fade to avoid a sudden world-space word balloon in the player's face.
 var fade:float=smoothstep(1.45,2.15,distance)*(1.-smoothstep(3.8,4.6,distance))
 tag.modulate.a=fade
static func _talk_clip(r)->bool:
 return r!=null and r.has("talk") and str(r.animation_for("talk")).to_lower().contains("npc_talk")
static func begin_dialogue(actor:Node3D)->void:
 if not is_instance_valid(actor):return
 actor.set_meta("npc_conversation",true)
 var face:MeshInstance3D=actor.find_child("StoryNPC_AdultPortrait",true,false) as MeshInstance3D
 if is_instance_valid(face):
  var jaw:int=face.find_blend_shape_by_name("SpeechJaw")
  if jaw>=0:
   actor.set_meta("npc_voice_mesh",face)
   actor.set_meta("npc_voice_jaw",jaw)
   face.set_blend_shape_value(jaw,0.0)
 if actor.has_meta("npc_tag"):
  var tag:Label3D=actor.get_meta("npc_tag")
  if is_instance_valid(tag):tag.hide()
 var r=rig_for(actor)
 if r!=null and is_instance_valid(r.player):
  r.player.active=true
  r.release_action()
  if _talk_clip(r):r.play_state("talk",0.0,.22,true);r.player.speed_scale=.78
  else:r.play_state("idle",0.0,.2,true)
static func set_recalled_page(actor:Node3D,cue:String)->void:
 if not is_instance_valid(actor):return
 if RECALL_STAGING.has(cue):actor.set_meta("npc_recalled_page",cue)
 elif actor.has_meta("npc_recalled_page"):actor.remove_meta("npc_recalled_page")
static func tick_dialogue(actor:Node3D,mouth:float=0.0,dt:float=.016,speaking:bool=false,playback:float=-1.0)->void:
 if is_instance_valid(actor) and actor.has_meta("npc_voice_mesh"):
  var face:MeshInstance3D=actor.get_meta("npc_voice_mesh")
  var jaw:int=int(actor.get_meta("npc_voice_jaw",-1))
  if is_instance_valid(face) and jaw>=0:
   var amount:float=lerpf(face.get_blend_shape_value(jaw),clampf(mouth,0.0,1.0),1.-exp(-dt*26.)) if speaking else 0.0
   face.set_blend_shape_value(jaw,amount)
 var r=rig_for(actor)
 if r==null or not is_instance_valid(r.player):return
 if actor.has_meta("npc_recalled_page") and _talk_clip(r) and r.has("idle"):
  var stage:Array=RECALL_STAGING[str(actor.get_meta("npc_recalled_page"))]
  # Timing follows the actual audible voice clock, not physics frames.
  # An interrupted or finished recollection leaves the actor breathing
  # naturally while the player reads. Switching pages restores old behavior.
  var quiet:bool=not speaking or playback<0.0 or (playback>=float(stage[0]) and playback<float(stage[1]))
  var state:String="idle" if quiet else "talk"
  if not r.action_locked and r.current_state!=state:
   r.play_state(state,0.0,.27,true)
  if r.current_state==state:
   r.player.speed_scale=1.0 if quiet else (float(stage[2]) if playback>=float(stage[1]) else .78)
  return
 if not r.action_locked and r.current_state!="talk" and _talk_clip(r):
  r.play_state("talk",0.0,.2,true)
  r.player.speed_scale=.78
static func end_dialogue(actor:Node3D)->void:
 if not is_instance_valid(actor):return
 actor.remove_meta("npc_conversation")
 if actor.has_meta("npc_recalled_page"):actor.remove_meta("npc_recalled_page")
 if actor.has_meta("npc_voice_mesh"):
  var face:MeshInstance3D=actor.get_meta("npc_voice_mesh")
  var jaw:int=int(actor.get_meta("npc_voice_jaw",-1))
  if is_instance_valid(face) and jaw>=0:face.set_blend_shape_value(jaw,0.0)
  actor.remove_meta("npc_voice_mesh")
  actor.remove_meta("npc_voice_jaw")
 var r=rig_for(actor)
 if r!=null and is_instance_valid(r.player):
  r.release_action()
  r.play_state("idle",0.0,.22,true)
static func set_animation_active(actor:Node3D,active:bool)->void:
 var r=rig_for(actor)
 if r!=null and is_instance_valid(r.player):r.player.active=active or actor.get_meta("npc_conversation",false)
static func idle(actor:Node3D,dt:float)->void:
 if not is_instance_valid(actor) or actor.get_meta("npc_conversation",false):return
 set_animation_active(actor,true)
 if actor.has_method("anim"):actor.anim(dt,false)
 else:
  var r=rig_for(actor)
  if r!=null:r.locomotion(0.)
