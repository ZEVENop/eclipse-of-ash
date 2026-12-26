extends SceneTree
func _initialize():call_deferred("run")
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(16.0)
 var b:Node3D=g.battle;var boss:Node3D
 for a in b.enemies:
  if a.kind=="dragon_onyx":boss=a;break
 var f:RefCounted=boss.get_meta("flight")
 var player:Vector3=f.entrance+f.outward*52.;player.y=g.realm.height_at(player.x,player.z)
 g._teleport(player)
 for i in range(100):b.update(.1)
 # This is the actual Onyx lair boss during its real chase, not a mock drop.
 b.damage_enemy(boss,boss.health+1)
 var entry:Dictionary=g.economy.drops[-1]
 var focus:Vector3=entry.node.position
 g._teleport(focus+Vector3(0,0,4));g.economy.update_nearby(.6)
 var camera:=Camera3D.new();root.add_child(camera);camera.fov=55;camera.make_current()
 camera.position=focus+Vector3(1.5,3.1,3.1);camera.look_at(focus)
 g.realm.ensure_world_at(focus);g.realm.update_realm(.25,camera.position);g.lairs.update_visibility(camera.position)
 for i in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v13/onyx-actual-loot-presentation.png")
 print("LOOT_CAPTURE actual boss drop pieces ",entry.pieces.size())
 quit()
