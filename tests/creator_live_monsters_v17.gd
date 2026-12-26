extends SceneTree
const Roster=preload("res://world/monster_roster_v13.gd")
var errors:=0
func _initialize():call_deferred("run")
func check(value:bool,label:String)->void:
 print(("LIVE17_PASS " if value else "LIVE17_FAIL ")+label)
 if not value:errors+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func spawn_live(ed:Node3D,g:Node3D,id:String,key:String,p:Vector3)->Node3D:
 var asset:String=Roster.get_record(id).model
 var t:=Transform3D(Basis.IDENTITY,p)
 var a:Node3D=ed._spawn(asset,key,t)
 if is_instance_valid(a):
  ed.records[key]={"type":"placed","asset":asset,"transform":ed._encode(t),"realm":"surface","deleted":false}
 return a
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5)
 g.start_game(false,false)
 await frames(10)
 var ed:Node3D=g.creator_editor
 check(g.creator_build and ed.live_catalog.size()==50,"Exact 50 LIVE entries in private Creator catalog")
 check(ed.records.size()==14,"Original Graveland 14 edit records present on clean install")
 var original:Dictionary=ed.records.duplicate(true)
 var modelcount:=0
 var with_rig:=0
 var actual:=0
 var catalog_ui:=0
 for i in ed.chooser.item_count:
  if ed.chooser.get_item_text(i).begins_with("LIVE ·"):catalog_ui+=1
 check(catalog_ui==50,"50 visibly labelled LIVE entries")
 # Verify actual instantiation of every authored model with a proper Actor, not a Mesh-only scene.
 for rec in Roster.all_records():
  var asset:String=rec.model
  if ed.live_catalog.has(asset):modelcount+=1
  var pos:Vector3=g.hero.position+Vector3(7,0,0)
  var a:Node3D=ed._spawn(asset,"Roster_Test_"+str(rec.number),Transform3D(Basis.IDENTITY,pos))
  if is_instance_valid(a):
   if a.get_meta("creator_actor",false) and g.battle.enemies.has(a) and str(a.get_meta("roster_id",""))==str(rec.id):actual+=1
   if a.has_skeleton() and a.rig!=null and a.rig.is_skeletal():with_rig+=1
   g.battle.remove_creator_actor(a)
  await process_frame
 check(modelcount==50 and actual==50 and with_rig==50,"All 50 actual roster actors instantiate with native skeleton and combat registration")
 ed.toggle_flight()
 ed.editing=true
 ed._sync_ui()
 ed._refresh_catalog("Goblin Scout")
 var place:Button
 for button in ed.editor_panel.find_children("*","Button",true,false):
  if button.text=="PLACE":place=button;break
 if is_instance_valid(place):place.pressed.emit()
 check(is_instance_valid(ed.selected) and ed.selected.get_meta("creator_actor",false) and ed.selected.get_meta("roster_id","")=="goblin_scout","Actual searchable Creator PLACE button creates a live goblin")
 ed.undo()
 ed._refresh_catalog("")
 var base:Vector3=g.player_body.position
 # Choose a physically safe, legal patch of the Thornwick approach and assert sandbox enemies can engage.
 var point:=Vector3(g.realm.path_x(base.z-7),0,base.z-7);point.y=g.realm.height_at(point.x,point.z)+.05
 var goblin:=spawn_live(ed,g,"goblin_scout","Placed_test_goblin",point)
 check(is_instance_valid(goblin) and goblin.get_meta("creator_actor",false),"Placed goblin is a live Actor")
 var old:Vector3=goblin.position
 await frames(75)
 check(g.battle.is_active_enemy(goblin) and goblin.position.distance_to(old)>.2,"Goblin moves while Creator is airborne and Edit World open")
 # A close-range attack must actually execute without hurting the creator.
 goblin.position=g.hero.position+Vector3(0,0,-1.3);goblin.home=goblin.position;goblin.cooldown=0.0
 await frames(8)
 check(goblin.cooldown>.1 and g.battle.health==g.battle.max_health,"Goblin executes live attack while creator remains invulnerable")
 var old_quest:int=g.campaign.kills
 g.battle.damage_enemy(goblin,1e6)
 check(goblin.dead and g.campaign.kills==old_quest,"Placed test enemy kill does not advance story")
 ed.selected=goblin;ed.selected_key="Placed_test_goblin";ed._apply_record("Placed_test_goblin",ed.records["Placed_test_goblin"])
 check(not goblin.dead and goblin.health==goblin.max_health,"Saved spawn restores killed test enemy correctly")
 # Use actual Creator transform operations on a live actor.
 ed.selected=goblin;ed.selected_key="Placed_test_goblin"
 ed.move_selected(Vector3.RIGHT)
 var t:Transform3D=ed._decode(ed.records["Placed_test_goblin"].transform)
 check(t.origin.distance_to(goblin.home)<.01,"Move updates live actor patrol home and saved coordinate")
 ed.delete_selected()
 check(goblin.dead and goblin.get_meta("creator_hidden",false),"Delete suspends real actor")
 ed.undo()
 check(not goblin.dead and not goblin.get_meta("creator_hidden",false),"Undo reenables real actor")
 # Native dragon open-world flight and breath, no den dependency.
 var dragon_point:Vector3=g.hero.position+Vector3(0,1,-15)
 var dragon:=spawn_live(ed,g,"frost_wyvern_ice_dragon","Placed_test_dragon",dragon_point)
 check(is_instance_valid(dragon) and dragon.has_meta("flight"),"Placed Frost Wyvern has native flight controller")
 var start:Vector3=dragon.position
 var flight:RefCounted=dragon.get_meta("flight")
 var airborne_motion:=false
 var breathed:=false
 var max_move:=0.0
 for i in range(420):
  await physics_frame
  max_move=maxf(max_move,dragon.position.distance_to(start))
  if flight.airborne and dragon.rig.current_state!="idle" and dragon.position.distance_to(start)>1.0:airborne_motion=true
  for e in g.battle.dragon_breaths:
   if e.actor==dragon:breathed=true
  if i%90==0:print("LIVE17_DRAGON state=",flight.state," active=",g.battle.is_active_enemy(dragon)," position=",dragon.position," airborne=",flight.airborne," age=",flight.age," animation=",dragon.rig.current_state," patterns=",dragon.get_meta("pattern",0))
  if breathed and airborne_motion:break
 check(airborne_motion,"Frost Wyvern takes off, moves and animates")
 check(breathed and int(dragon.get_meta("pattern",0))>0,"Placed wyvern emits native breath attack")
 # Strict global 10-active-AI limit when many creatures are placed nearby.
 for i in 12:
  var p:Vector3=g.hero.position+Vector3(cos(i*TAU/12)*6,0,sin(i*TAU/12)*6)
  spawn_live(ed,g,"goblin_archer","Placed_budget_"+str(i),p)
 await frames(8)
 check(g.battle.active_ai.size()<=g.battle.ACTIVE_AI_LIMIT,"Stock and Creator monsters share max 10 active AI")
 # Restore only the user's original data and verify legacy saved asset conversion at actual coordinates.
 for a in g.battle.enemies.duplicate():
  if is_instance_valid(a) and a.get_meta("creator_actor",false):g.battle.remove_creator_actor(a)
 ed.records=original.duplicate(true)
 await frames(2)
 var wolf_id:="Placed_1798030190_1"
 var wolf_rec:Dictionary=original[wolf_id]
 var wolf_pos:Vector3=ed._decode(wolf_rec.transform).origin
 g.ui.set_waypoint(wolf_pos)
 g.ui.action.emit("creator_warp")
 await frames(55)
 ed._stream_live_actors()
 await frames(10)
 var wolf:Node3D=ed._node_for(wolf_id,wolf_rec)
 check(is_instance_valid(wolf) and wolf.get_meta("roster_id","")=="shadow_dire_wolf" and wolf.has_skeleton(),"Graveland original wolf migrates to live actor at its saved area")
 var wyvern_id:="Placed_1798030274_12"
 var wyvern_rec:Dictionary=original[wyvern_id]
 var wp:Vector3=ed._decode(wyvern_rec.transform).origin
 g.ui.set_waypoint(wp)
 g.ui.action.emit("creator_warp")
 await frames(65)
 ed._stream_live_actors()
 await frames(10)
 var ice:Node3D=ed._node_for(wyvern_id,wyvern_rec)
 check(is_instance_valid(ice) and ice.has_meta("flight") and absf(ice.scale.length()-ed._decode(wyvern_rec.transform).basis.get_scale().length())<.05,"Graveland far scaled wyvern restored as live flying actor; saved scale preserved")
 # Never replace user seed or actual persistent edits with test creations.
 ed.save_edits(false)
 var persisted:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(ed.SAVE_PATH))
 var same:bool=persisted.edits.size()==original.size()
 var max_diff:=0.0
 for key in original:
  if not persisted.edits.has(key):same=false;continue
  for field in original[key]:
   if field in ["transform","original"]:
    if persisted.edits[key][field].size()!=original[key][field].size():same=false;continue
    for index in original[key][field].size():max_diff=maxf(max_diff,absf(float(persisted.edits[key][field][index])-float(original[key][field][index])))
   elif persisted.edits[key].get(field)!=original[key][field]:same=false
 print("LIVE17_JSON maximum numeric round-trip error ",max_diff)
 check(same and max_diff<.000001,"Original user records and transforms preserved within sub-micrometre JSON precision")
 g.queue_free()
 await process_frame
 var z:Node3D=load("res://main.tscn").instantiate()
 root.add_child(z)
 await frames(5)
 z.action("survival_start");await frames(15)
 var ez:Node3D=z.creator_editor
 ez.toggle_flight()
 var spot:Vector3=z.hero.position+Vector3(0,0,-6)
 var a:=spawn_live(ez,z,"goblin_archer","Placed_survival_test",spot)
 var oldp:Vector3=a.position
 await frames(150)
 check(z.survival.active and z.battle.is_active_enemy(a) and a.has_skeleton() and a.cooldown>0.0 and z.battle.health==z.battle.max_health,"Zombie mode live placed archer AI and ranged attack with Creator flight")
 z.queue_free()
 await process_frame
 print("LIVE17_RESULT ",errors)
 quit(errors)
