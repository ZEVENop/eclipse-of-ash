extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func check(value:bool,label:String)->void:
 print(("CREATOR16_PASS " if value else "CREATOR16_FAIL ")+label)
 if not value:fails+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(6)
 if not is_instance_valid(g.creator_editor):
  check(false,"Creator entrypoint");quit(1);return
 g.start_game(false,false)
 await frames(10)
 var ed:Node3D=g.creator_editor
 check(g.creator_build and ed.flight_button.is_visible_in_tree() and g.battle.creator_allowed,"Normal shows creator control and invulnerability")
 g.battle.hurt(999999)
 check(g.battle.health==g.battle.max_health,"Normal combat cannot kill creator")
 ed.flight_button.pressed.emit()
 var from:Vector3=g.player_body.position
 ed.up_button.button_down.emit()
 await frames(35)
 ed.up_button.button_up.emit()
 check(ed.flying and g.player_body.position.y>from.y+3.0,"Held mobile UP raises player while airborne")
 var altitude:float=g.player_body.position.y
 await frames(15)
 check(absf(g.player_body.position.y-altitude)<.1,"Releasing controls hovers without falling")
 ed.down_button.button_down.emit()
 await frames(15)
 ed.down_button.button_up.emit()
 check(g.player_body.position.y<altitude-1.0,"DOWN descends while flying")
 ed.toggle_edit()
 check(ed.editing and ed.editor_panel.is_visible_in_tree() and ed.current_paths.size()>100,"Editor panel and 100+ game model assets")
 check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(ed.editor_panel.get_global_rect()),"Editor fits 16:9 viewport")
 ed.chooser.select(0)
 ed.place_aimed()
 await frames(2)
 var item:Node3D=ed.selected
 check(is_instance_valid(item) and item.find_children("*","StaticBody3D",true,false).size()>0,"Rock placed with physical collision")
 if is_instance_valid(item):
  var pos:Vector3=item.global_position
  ed.move_selected(Vector3.RIGHT)
  check(item.global_position.distance_to(pos+Vector3.RIGHT)<.01,"Move object")
  ed.rotate_selected(30)
  ed.scale_selected(1.25)
  ed.delete_selected()
  check(not item.visible,"Delete hides placed asset and collision")
  ed.undo()
  check(item.visible,"Undo restores deleted asset")
  ed.save_edits()
  check(FileAccess.file_exists(ed.SAVE_PATH) and JSON.parse_string(FileAccess.get_file_as_string(ed.SAVE_PATH)).edits.size()>0,"Saved actual editable JSON")
  item.queue_free()
  await frames(2)
  ed.restore_edits()
  await frames(2)
  check(ed.placed_root.get_child_count()>0,"Reload recreates saved object")
 ed.toggle_edit()
 g.ui.set_waypoint(Vector3(g.realm.path_x(-40),0,-40))
 g.ui.action.emit("creator_warp")
 await frames(30)
 check(not g.creator_warp_pending and absf(g.hero.position.z+40)<45 and g.hero.position.is_finite(),"Creator map warp arrives finite near selected landmark")
 g.ui.set_waypoint(Vector3(3020,0,46))
 g.ui.action.emit("creator_warp")
 await frames(40)
 check(not g.creator_warp_pending and Vector2(g.hero.position.x,g.hero.position.z).distance_to(Vector2(3020,46))<45,"Distant streamed map teleport lands physically")
 var old:Vector3=g.hero.position
 g.ui.set_waypoint(Vector3(9000,0,9000))
 g.ui.action.emit("creator_warp")
 await frames(10)
 check(g.hero.position.distance_to(old)<5 and g.hero.position.is_finite(),"Out-of-bounds teleport leaves player safe")
 g._die_from_fall()
 check(g.battle.health==g.battle.max_health and g.fall_death_timer==0,"Normal lethal fall recovered alive")
 g.queue_free()
 await process_frame
 var z:Node3D=load("res://main.tscn").instantiate()
 root.add_child(z)
 await frames(5)
 z.action("survival_start")
 await frames(20)
 check(z.survival.active and z.creator_build and z.creator_editor.flight_button.is_visible_in_tree() and z.battle.creator_allowed,"Survival shows same creator mode")
 z.battle.hurt(999999)
 check(z.battle.health==z.battle.max_health,"Survival combat invulnerability")
 z._die_from_fall()
 check(z.battle.health==z.battle.max_health and z.fall_death_timer==0,"Survival fall never kills")
 z.creator_editor.toggle_flight()
 var h:float=z.player_body.position.y
 z.creator_editor.up_held=true
 await frames(25)
 z.creator_editor.up_held=false
 check(z.player_body.position.y>h+2.0,"Survival can fly")
 z.ui.set_waypoint(Vector3(z.realm.path_x(20),0,20))
 z.ui.action.emit("creator_warp")
 await frames(30)
 check(not z.creator_warp_pending and z.hero.position.is_finite() and absf(z.hero.position.z-20)<45,"Survival safe map warp")
 z.queue_free()
 await process_frame
 print("CREATOR16_RESULT ",fails)
 quit(fails)
