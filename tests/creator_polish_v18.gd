extends SceneTree
const Roster=preload("res://world/monster_roster_v13.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,description:String):
 print(("POLISH18_PASS " if ok else "POLISH18_FAIL ")+description)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func sword_points(actor:Node3D)->Array[float]:
 var sword:=actor.visual.find_child("SheathedSword",true,false) as MeshInstance3D
 if not is_instance_valid(sword) or sword.mesh.get_surface_count()<5:return []
 var sk:Skeleton3D=actor.rig.skeleton
 var out:Array[float]=[]
 for surface in [0,4]:
  var arrays:Array=sword.mesh.surface_get_arrays(surface)
  var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
  var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
  var total:=0.0
  for i in verts.size():
   var bind_index:int=bones[i*(bones.size()/verts.size())]
   var bone:int=sword.skin.get_bind_bone(bind_index)
   if bone<0:bone=sk.find_bone(sword.skin.get_bind_name(bind_index))
   var T:Transform3D=sk.global_transform*sk.get_bone_global_pose(bone)*sword.skin.get_bind_pose(bind_index)
   total+=(T*verts[i]).y
  out.append(total/float(verts.size()))
 return out
func run():
 root.size=Vector2i(960,540)
 var game:Node3D=load("res://main.tscn").instantiate();root.add_child(game)
 await frames(6)
 game.start_game(false,false);await frames(12)
 var ed:Node3D=game.creator_editor
 var values:=sword_points(game.hero)
 print("POLISH18_SWORD swordsman: ",values)
 check(values.size()==2 and values[1]>values[0]+.3,"Actual skinned swordsman pommel above blade while stowed")
 game._select_class("monster");await frames(5)
 values=sword_points(game.hero)
 print("POLISH18_SWORD monster: ",values)
 check(values.size()==2 and values[1]>values[0]+.3,"Actual skinned monster hero pommel above blade")
 game._select_class("swordsman");await frames(5)
 game.action("mount");await frames(12)
 if game.riding and is_instance_valid(game.mounted_rider.stowed):
  check(game.mounted_rider.stowed.global_basis.y.dot(Vector3.UP)<0,"Mounted stowed blade points down toward saddle rear")
 else:check(false,"Mounted sword generated")
 game.action("mount");await frames(5)
 ed.toggle_edit();await frames(12)
 check(ed.editor_panel.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(root.size)).encloses(ed.editor_panel.get_global_rect()),"Expanded Creator editor fits the 960x540 mobile view")
 check(ed.aim_marker.visible and ed.aim_marker.global_position.is_finite(),"Placement preview shows real point")
 ed.filter_button.pressed.emit()
 check(ed.current_paths.size()==50 and ed.filter_button.text=="LIVE ONLY","Live monster filter contains exact 50")
 ed.filter_button.pressed.emit()
 check(ed.current_paths.size()>0 and not ed.current_paths.has(Roster.get_record("shadow_dire_wolf").model),"Prop filter hides all live entries")
 ed.filter_button.pressed.emit()
 ed._refresh_catalog("platform");ed.chooser.select(0)
 ed.place_aimed();await frames(8)
 var platform:Node3D=ed.selected
 check(is_instance_valid(platform) and ed.selection_marker.visible,"New platform has visible selection ring")
 var original:Vector3=platform.global_position
 ed.step_button.pressed.emit()
 ed.move_selected(Vector3.RIGHT)
 check(absf(platform.global_position.x-original.x-5.0)<.05,"5m movement step applied precisely")
 ed.step_button.pressed.emit()
 var previous:Vector3=platform.global_position
 ed.move_selected(Vector3.UP)
 check(absf(platform.global_position.y-previous.y-.25)<.01,"0.25m precise movement")
 ed.ground_button.pressed.emit()
 check(not ed.placement_ground and ed.ground_button.text=="FREE AIR","Ground/free switch allows free aerial placement")
 ed.ground_button.pressed.emit()
 ed.move_selected(Vector3.UP*10)
 ed.snap_selected()
 var ground:float=ed._ground_at(platform.global_position,platform)
 check(absf(platform.global_position.y-ground-.20)<.05,"Snap places platform bottom on actual terrain, excluding its own collider")
 var before_count:int=ed.records.size()
 var oldkey:String=ed.selected_key
 ed.duplicate_selected();await frames(4)
 check(ed.records.size()==before_count+1 and ed.selected_key!=oldkey and ed.records[ed.selected_key].asset=="builtin:platform","Duplicate creates independent selected object")
 ed.undo();await frames(3)
 check(ed.records.size()==before_count,"Duplicate undo removes copied object")
 var target:Vector3=game.hero.global_position+Vector3(3,0,-4)
 var id:="Placed_Import_Test"
 var valid={"type":"placed","asset":"builtin:rock","realm":"surface","deleted":false,"transform":ed._encode(Transform3D(Basis.IDENTITY,target))}
 var edits={id:valid,oldkey:valid,"Placed_Bad_Path":{"type":"placed","asset":"res://core/game.gd","realm":"surface","deleted":false,"transform":valid.transform}}
 var payload=JSON.stringify({"format":"EclipseBladeCreatorWorld","version":1,"edits":edits})
 var r:Dictionary=ed.import_world_json(payload)
 check(r.added==1 and r.kept==1 and r.rejected==1 and ed.records.has(id),"Import merges valid edits, preserves existing IDs and rejects unsafe assets")
 ed.undo();await frames(3)
 check(not ed.records.has(id) and ed.records.has(oldkey),"One undo reverses whole imported batch without touching existing records")
 ed._refresh_catalog("goblin scout")
 ed.place_aimed();await frames(30)
 var goblin:Node3D=ed.selected
 check(is_instance_valid(goblin) and goblin.get_meta("creator_actor",false) and game.battle.is_active_enemy(goblin),"Polished placement still spawns active live monster")
 if is_instance_valid(goblin):
  game.battle.damage_enemy(goblin,100000.0)
  ed.revive_nearby()
  check(not goblin.dead and goblin.health==goblin.max_health,"Revive restores defeated placed monster without quest changes")
 game.queue_free();await process_frame
 print("POLISH18_RESULT ",failures);quit(failures)
