extends RefCounted
## Original single Knight mesh, rig, collision and attack timing stay intact.
## Only two owner-supplied in-place locomotion clips are selected.
const PATHS: Dictionary = {
 "walk":"res://assets/actors/astra_knight_v164/Walk.res",
 "run":"res://assets/actors/astra_knight_v164/Run.res",
}
const LIBRARY: StringName = &"astra_knight_locomotion"
static func apply(actor:Node3D)->bool:
 if not is_instance_valid(actor) or not is_instance_valid(actor.visual) or actor.visual.scene_file_path!="res://assets/actors/player_v22/fallen_knight.glb" or not actor.rig:return false
 var player:AnimationPlayer=actor.rig.player
 var skeleton:Skeleton3D=actor.rig.skeleton
 if not is_instance_valid(player) or not is_instance_valid(skeleton) or skeleton.get_bone_count()!=79 or not is_instance_valid(actor.foot_plant):return false
 if player.has_animation_library(LIBRARY):return true
 var rr:Node=player.get_node_or_null(player.root_node)
 if rr==null:return false
 var library:=AnimationLibrary.new()
 for state in PATHS:
  var raw:=load(PATHS[state]) as Animation
  if raw==null or raw.length<=0. or not actor.rig.has(state):return false
  for i in raw.get_track_count():
   var t:NodePath=raw.track_get_path(i)
   if raw.track_get_type(i) not in [Animation.TYPE_ROTATION_3D,Animation.TYPE_POSITION_3D,Animation.TYPE_SCALE_3D] or t.get_subname_count()!=1 or skeleton.find_bone(str(t.get_subname(0)))<0 or rr.get_node_or_null(NodePath(t.get_concatenated_names()))!=skeleton:return false
  var animation:=raw.duplicate() as Animation
  animation.loop_mode=Animation.LOOP_LINEAR
  if library.add_animation(state,animation)!=OK:return false
 player.add_animation_library(LIBRARY,library)
 for state in PATHS:actor.rig.clips[state]=StringName(str(LIBRARY)+"/"+state)
 actor.foot_plant.masks.clear()
 actor.foot_plant.configure(actor)
 return true
